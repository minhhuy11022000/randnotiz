# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Randnotiz is a German journaling and practice app for iOS: one entry a day, AI corrections, trends of repeated mistakes, a Practice tab, and sentence writing with words from Anki. `README.md` has the setup, deploy steps and the rules behind each feature; `docs/plans/` has the specs. Read the matching section before changing a feature.

## Layout

- `ios/`: SwiftUI app, iOS 17+, Swift Testing. Plain Xcode project (no SPM package of our own, no XcodeGen); folders are synchronized groups, so new files inside `ios/Randnotiz/` are picked up without editing `project.pbxproj`.
- `web/`: local-only page (Vite, React 19, TypeScript strict) that sends Anki decks to the app through AnkiConnect and the `anki_syncs` table.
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

- `anki.ts` is the only code that talks to AnkiConnect, `sync.ts` the only code that talks to Supabase, `supabase.ts` creates the client (PKCE magic link, no sign-up: accounts are made in the app). `Library` in `anki.ts` has the same JSON shape as `SentenceLibrary` in the app; change both together.
- The page only reads from Anki (`deckNames`, `findNotes`, `modelNamesAndIds`, `notesInfo`). Keep it that way.

## Conventions

### Swift
- Inject every dependency through `init` with a protocol type (`any XService`) and add a mock next to the protocol or in `Data/Mock/`. Features never import `Supabase`.
- Pure logic goes in `Core/` as value types or static functions so it is testable without UI. Tests use Swift Testing (`@Test`, `#expect`, `#require`), grouped in `struct ...Tests`, with parameterised cases via `arguments:`.
- Strict concurrency: types crossing actors are `Sendable`; view models are `@MainActor`; stores used from several tasks are `actor`s (`SentenceStore`, `PendingAnswerStore`).

### TypeScript / React (web)
- Components only render and forward events. State, effects and I/O go into custom hooks (`useAnkiDecks`, `useServerSync`, ...) in their own files; pure logic (like `deckTree.ts`, `plainText.ts`) goes into plain modules with vitest tests next to them.
- Pass I/O in rather than importing it inside logic (see `call: Call = callAnki` in `anki.ts`), so hooks and modules can be tested with fakes.
- A component or hook past ~150 lines is a sign it does more than one job; split it. `SyncPage.tsx` predates this rule and is due to be split.
- Keep the strict `tsconfig` flags (`noUncheckedIndexedAccess`, no unused locals/params). No `any`.

### Texts and languages
- App texts are in English, German and Vietnamese in `ios/Randnotiz/Resources/Localizable.xcstrings`. After editing it outside Xcode, run `python3 scripts/format-xcstrings.py`, and mark keys used only as plain `String` with `"extractionState" : "manual"` (see README, "Interface texts"). Otherwise the next Xcode build rewrites the file.
- The web page is in Vietnamese only.

### Writing style
- Code comments, docs and commit messages use plain, short sentences that say what the user sees or why, not how (see existing files). Comments explain reasons, not what the next line does.
- Commit subjects are one plain sentence in the imperative without a prefix ("Add a web page that syncs Anki decks from the computer to the app"). Work goes straight to `main`.
- When a feature changes, update its section in `README.md` and the spec in `docs/plans/`, including what is still unverified.
