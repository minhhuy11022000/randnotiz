# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Randnotiz is a German journaling and practice app for iOS: one entry a day, AI corrections, trends of repeated mistakes, a Practice tab, and sentence writing with words from Anki. `README.md` has the setup, deploy steps and the rules behind each feature; `docs/plans/` has the specs. Read the matching section before changing a feature.

## Layout

- `ios/`: SwiftUI app, iOS 17+, Swift Testing. Plain Xcode project (no SPM package of our own, no XcodeGen); folders are synchronized groups, so new files inside `ios/Randnotiz/` are picked up without editing `project.pbxproj`.
- `web/`: Vite, React 19, TypeScript strict. Today a local-only page that sends Anki decks to the app through AnkiConnect and the `anki_syncs` table. Planned to grow into a web version with the same features as the app; screens and Stitch prompts are in `docs/web-screens.md`.
- `backend/supabase/`: migrations, Edge Functions (Deno), SQL tests. `backend/prompts/` and `backend/practice/` hold prompt and question sources; `backend/scripts/` builds migrations from them.
- `scripts/format-xcstrings.py`: normalises `Localizable.xcstrings`.

## Commands

```sh
# iOS: all tests, or one suite / one test. Keep -parallel-testing-enabled NO: parallel clones
# boot extra simulators and overload this Mac. Keep only one simulator booted.
xcodebuild test -project ios/Randnotiz.xcodeproj -scheme Randnotiz \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=27.2' -parallel-testing-enabled NO
#   add: -only-testing:RandnotizTests/AnkiImportTests
#   or:  -only-testing:RandnotizTests/AnkiImportTests/bothFormatsGiveTheSameNotes

# Web
cd web && npm run dev        # http://localhost:5173, fixed port (AnkiConnect + Supabase redirect list)
cd web && npm test           # vitest; one file: npx vitest run src/anki.test.ts
cd web && npm run build      # tsc type check + build

# Edge Functions (needs deno, not installed on this Mac yet)
cd backend/supabase/functions/correct-entry && deno test --allow-read . ../_shared
cd backend/supabase/functions/check-sentences && deno test --allow-read .

# Supabase, from backend/. The user pushes by hand after backend changes; run it only when asked.
supabase migration list --remote
supabase db push --remote --dry-run
supabase db push --remote --yes          # hosted pushes need --yes
supabase functions deploy <name>
```

SQL tests in `backend/supabase/tests/*.sql` run against the remote database in a transaction that rolls back (SQL Editor, or `psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f <file>`). Run `rls_test.sql` and the test for the touched feature after every new migration.

## Architecture

### iOS

- **Services boundary.** `App/AppServices.swift` is the one place that wires implementations. Features only see protocols (`EntryRepository`, `CorrectionService`, `SentenceCheckService`, `AnkiSyncService`, ...) from the `services` environment value. `AppServices.supabase(client:)` is used when `SUPABASE_URL`/`SUPABASE_ANON_KEY` are set in `ios/Config/<Config>.local.xcconfig`; otherwise `AppServices.mock()` runs everything in memory (`Data/Mock/`), with developer switches in Settings.
- **Folders by layer.** `Core/` holds models and pure logic (no SwiftUI, no Supabase); `Data/` holds protocols' implementations (`Data/Supabase/` with row types in `SupabaseRows.swift`, `Data/Mock/`, `Data/Anki/` for the `.apkg`/`.colpkg` reader, file stores like `SentenceStore`); `Features/<Feature>/` holds a `View` plus an `@MainActor @Observable final class ...Model`/`ViewModel`; `DesignSystem/` holds fonts, colours and shared components.
- **The server owns the rules that matter.** The daily correction and sentence-check limits, `error_events`, `ai_call_logs` and stored corrections are written only by Edge Functions and SQL functions. The app shows limits, it never enforces them.
- **On-device data.** The draft (`DraftStore`), pending practice answers (`PendingAnswerStore`), Anki words and sentence progress (`SentenceStore`) live in files on the device. `AuthModel` clears answers and words on sign-out, and the draft too when the account is deleted. Words synced from `web/` also live in `anki_syncs`.

### Backend

- **Migrations are append-only and numbered** (`0001_...` to `0018_...`). Never edit one that has run on the remote project; add a new one. Generated migrations (practice banks, translations) come from `backend/scripts/*.ts`; don't rebuild one that has already run.
- Every table with user data: `user_id ... references auth.users(id) on delete cascade` (account deletion depends on it), RLS enabled with `(select auth.uid()) = user_id` policies, explicit `revoke`/`grant`, and a test file in `backend/supabase/tests/`.
- Edge Functions share `functions/_shared/` (`model-adapter.ts` with `callModel(provider, model, messages)`, taxonomy, practice). The rule taxonomy exists in `backend/prompts/taxonomy-v1.json`, `_shared/taxonomy.ts`, the active prompt and the app; the Deno tests fail when they differ. Prompt changes go in a new prompt version and migration.
- The AI key lives only in function secrets (`GROQ_API_KEY`). Functions log tokens and latency, never entry text.

### Web

- `features/anki-sync/anki.ts` is the only code that talks to AnkiConnect. `data/ankiSync.ts` holds the `AnkiSyncRepository` for `anki_syncs`, with `FakeAnkiSync` in `data/fakeAnkiSync.ts` for tests. `lib/supabase.ts` creates the client (PKCE magic link, no sign-up: accounts are made in the app); `features/auth/useSession.ts` follows the session. `app/App.tsx` creates the repository for the signed-in person and passes it to the page.
- `Library` in `core/sentenceLibrary.ts` has the same JSON shape as `SentenceLibrary` in the app; change both together.
- Interface texts live in a `texts.ts` per feature (and `app/texts.ts`), not in components.
- The page only reads from Anki (`deckNames`, `findNotes`, `modelNamesAndIds`, `notesInfo`). Keep it that way.

#### Structure

New web code follows this structure. It mirrors the iOS folders, so a feature has the same place on both sides. Only the folders that have files exist so far.

```
web/src/
  app/          start, providers, routes, page frame (sidebar, tab bar)
  features/     auth, today, calendar, trends, practice, sentences, anki-sync, settings
    <feature>/  page component, its own components/, hooks and logic, tests next to them
  components/   UI used by two or more features (Button, Card, Dialog, CorrectedText)
  core/         models and pure logic, like ios Core/: streak, trends, word picking. No React, no Supabase
  data/         one file per repository (entries, corrections, practice, ankiSync), row mapping, fakes for tests
  lib/          supabase client, environment variables, dates, i18n
  styles/       tokens.css (colours, radii, fonts from Theme.swift), global.css
```

- **Imports go one way:** `app` → `features` → `components` → `core`. `features` also use `data` and `lib`; `data` uses `core` and `lib`. A feature never imports another feature: put what they share in `components/` or `core/`, or combine them in `app/`.
- **One folder per component with its own styles**, in `components/` and in `features/<feature>/components/`: `Button/Button.tsx`, `Button/Button.module.css`, `Button/Button.test.tsx`. Small parts and hooks only that component uses go in the same folder. A component without a style or test file stays a single file. The page component stays at the top of its feature with its styles.
- **No `index.ts` or `index.tsx`.** The main file has the component's name, and imports point at it: `import { Button } from '@/components/Button/Button'`. `@/` stands for `web/src`. Use `./` inside the same folder.
- **Still to do for these two rules:** `Button`, `Card`, `Notice` and `DeckList` have no folder yet, and `@/` is not set up in `tsconfig.json` and `vite.config.ts`. Delete this line when that is done.
- **Create a folder when its first file needs it.** No empty folders.
- **Only `data/` and `features/auth` call Supabase**, and only `features/anki-sync` calls AnkiConnect. Components and hooks get repositories passed in, as iOS features do through `AppServices`.
- **Server data is not copied into component state.** Loading, error and refresh are handled in one shared way, not again in every page. Filters, the selected day and the open entry belong in the URL.
- **Every page has its loading, empty, error and success state**, and never loses text the user typed.
- **Styles:** colours, radii and fonts come from `styles/tokens.css`, never as raw values in a component. Styles of one component are a CSS module in its folder.
- **Accessibility:** real `button`, `a`, `label` and `dialog` elements, visible focus, everything usable with the keyboard. German text gets `lang="de"`.
- **Same rules as iOS.** When `core/` repeats logic from `ios/Randnotiz/Core/`, port its tests too and name the Swift file in a comment. When a rule changes, change both.

#### Before the web version can work

- Browsers can't call `correct-entry` and `check-sentences` yet: both answer only `POST` and send no CORS headers. Add that once in `functions/_shared/`, with a list of allowed origins.
- `EntryRepository.save` replaces the entry of the same day without checking. With a phone and a browser open, one can overwrite the other. Compare `updated_at` before saving.
- Sentence progress and chosen decks are only on the phone. Sharing them needs a table with RLS.

### Sign-in

Now: email link only, on both the app and the page. Planned, not built: email with password, and Apple. The email link stays, because existing accounts have no password. No usernames.

- Keep every sign-in method inside `features/auth` (web), and `AuthModel` and `Features/Auth` (iOS). Everything else only knows the signed-in user's id, so a new method needs no change in tables, RLS or `data/`.
- Supabase Auth stores and checks passwords. Never add a password column or log a password.
- Build a method for the app and the web together. Otherwise someone who signs up on one can't get into the other.
- Messages never reveal whether an email has an account.
- Apple can hide someone's email. They then get a second, empty account if they already had one, so Settings needs "Connect" for a signed-in account (`linkIdentity`, which has to be turned on in Supabase).
- Apple on the web needs a Services ID and a key from the team's Apple Developer account, and a new client secret every 6 months, or sign-in stops working. The app alone needs only the App ID with the capability.
- Passwords need a custom email service in Supabase first, for confirming accounts and resetting passwords. The built-in one only sends to the project's team.

## Conventions

### Swift
- Inject every dependency through `init` with a protocol type (`any XService`) and add a mock next to the protocol or in `Data/Mock/`. Features never import `Supabase`.
- Pure logic goes in `Core/` as value types or static functions so it is testable without UI. Tests use Swift Testing (`@Test`, `#expect`, `#require`), grouped in `struct ...Tests`, with parameterised cases via `arguments:`.
- Strict concurrency: types crossing actors are `Sendable`; view models are `@MainActor`; stores used from several tasks are `actor`s (`SentenceStore`, `PendingAnswerStore`).

### TypeScript / React (web)
- Components only render and forward events. State, effects and I/O go into custom hooks (`useAnkiDecks`, `useDeckSync`, ...) in their own files; pure logic (like `deckTree.ts`, `plainText.ts`) goes into plain modules with vitest tests next to them.
- Pass I/O in rather than importing it inside logic (see `call: Call = callAnki` in `anki.ts`, and the repository passed to `SyncPage`), so hooks and modules can be tested with fakes.
- A component or hook past ~150 lines is a sign it does more than one job; split it.
- Keep the strict `tsconfig` flags (`noUncheckedIndexedAccess`, no unused locals/params). No `any`.

### Refactoring
- A refactor changes structure, never behaviour or texts. Keep it in its own commits, apart from features and design changes.
- Go one feature at a time. If the code has no test for what it does, write one first. Tests, type check and build pass after every commit.
- Move files with `git mv` in one commit and change their content in the next, so the history stays readable.
- Remove what the move leaves unused. Don't add a layer, option or library until something needs it, and ask before adding a dependency.
- Update the Architecture section here in the same commit when folders or boundaries change.

### Texts and languages
- App texts are in English, German and Vietnamese in `ios/Randnotiz/Resources/Localizable.xcstrings`. After editing it outside Xcode, run `python3 scripts/format-xcstrings.py`, and mark keys used only as plain `String` with `"extractionState" : "manual"` (see README, "Interface texts"). Otherwise the next Xcode build rewrites the file.
- The web page is in Vietnamese only for now. The web version will have the same three languages: generate its texts from `Localizable.xcstrings` with a script, so there is one source, and never write interface text directly in a component.

### Writing style
- Code comments, docs and commit messages use plain, short sentences that say what the user sees or why, not how (see existing files). Comments explain reasons, not what the next line does.
- Commit subjects are one plain sentence in the imperative without a prefix ("Add a web page that syncs Anki decks from the computer to the app"). Work goes straight to `main`.
- When a feature changes, update its section in `README.md` and the spec in `docs/plans/`, including what is still unverified.
