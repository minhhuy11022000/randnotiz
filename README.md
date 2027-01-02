# Randnotiz

A calm German journaling app for iOS. Write one entry a day, get gentle corrections, and see which mistakes repeat over time.

See `docs/plans/1-randnotiz-development-plan.md` for the plan and `docs/randnotiz-screens.md` for the screen spec.

## Layout

```
ios/        Xcode project (SwiftUI, iOS 17+)
web/        Page for the computer that sends Anki decks to the app (Vite, React)
backend/    Supabase migrations, Edge Functions, RLS tests, correction prompts
docs/       Requirements, screen spec, plan, designs
```

## Running the app

1. Open `ios/Randnotiz.xcodeproj` in Xcode.
2. Pick the `Randnotiz` scheme and an iPhone simulator, then Run.
3. Run the tests with ⌘U.

To run on a real iPhone, set your team under Signing & Capabilities.

## Backends

The app picks its backend at launch:

- **Supabase**, when `SUPABASE_URL` and `SUPABASE_ANON_KEY` are set (see Configuration). You sign in with an email magic link, and entries and error events live in Supabase. Corrections come from the `correct-entry` Edge Function (see AI corrections).
- **Mock data**, when those values are missing. No sign-in.

## Mock data

Without a Supabase configuration the app runs entirely on an in-memory mock backend (`ios/Randnotiz/Data/Mock/`):

- About 45 seeded German entries over the last 8 weeks, with a 6-day streak ending yesterday.
- A small rule-based "corrector" that recognises a few common learner mistakes (Kasus, Genus, Wortstellung, Nebensatz, Perfekt, Rechtschreibung, comma before „dass“).
- Data resets on every launch.

Settings → Developer (mock data) has switches to simulate a failed save and an unavailable correction, so every screen state can be tried.

Features only talk to the `EntryRepository`, `ErrorEventRepository` and `CorrectionService` protocols (`AppServices`). The Supabase implementation is in `ios/Randnotiz/Data/Supabase/`.

## Configuration

`ios/Config/*.xcconfig` holds per-configuration settings (Debug, Staging, Release). Put real Supabase values in an untracked `ios/Config/<Configuration>.local.xcconfig`, for example `ios/Config/Debug.local.xcconfig`:

```
SUPABASE_URL = https:/$()/your-project-ref.supabase.co
SUPABASE_ANON_KEY = your-anon-or-publishable-key
```

Write the URL with `$()` as shown: in xcconfig files `//` starts a comment. Never put the service role key in the app or the repo.

In the Supabase dashboard:

1. Run the migrations in `backend/supabase/migrations/` in order (SQL Editor, or `supabase db push`). `0002` creates a `profiles` row for every new user and backfills existing users.
2. Authentication → Sign In / Providers: enable Email.
3. Authentication → URL Configuration: add `randnotiz://auth-callback` to Redirect URLs.

After every new migration, run the RLS tests in `backend/supabase/tests/rls_test.sql` (paste into the SQL Editor, or `psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f backend/supabase/tests/rls_test.sql`), and `practice_test.sql`, `correction_limit_test.sql` and `delete_account_test.sql` the same way. They run in a transaction that rolls back, so nothing is saved. A failure stops with an error starting with "RLS test failed:".

To sign in on the simulator, open the magic link email on your Mac, copy the link, and run `xcrun simctl openurl booted "<link>"`.

## Interface texts

All three languages are in `ios/Randnotiz/Resources/Localizable.xcstrings`. Xcode rewrites that file on every build, so a version that isn't exactly as Xcode writes it shows up as a local change and conflicts with the next pull. After editing the file outside Xcode:

1. Run `python3 scripts/format-xcstrings.py`. It sets the spacing and order and adds the English value Xcode adds to texts with several placeholders.
2. Give a key `"extractionState" : "manual"` when the code only uses it as a plain `String` (`language.localized("…")`, `WritingPrompt`, `PracticeReminderText`, error messages) or doesn't use it yet. Xcode can't find such keys in the code and would mark them as `stale`.

## Streak and daily reminders

The streak counts days in a row with a saved entry, in the phone's time zone (`StreakCalculator`). It stays until the end of the next day; missing a whole day resets it to zero.

There are two reminders, each with its own switch and time in Settings: to write (20:00) and to practise (12:30). Both use local notifications, so they need no push server or certificate (`ios/Randnotiz/Reminders/`). Every day gets its own notification, because a repeating one can't skip a day on which the user already wrote or practised. The app renews the next 30 days of each whenever it opens and after an entry or a round (iOS keeps at most 64), so the reminders stop 30 days after the last visit. The writing reminder asks another question each day (`WritingPrompt`), which is also the placeholder in Today. A new question needs its invitation in all three languages in `Localizable.xcstrings`. The writing time is also kept in `profiles.reminder_time` (`null` when off) and comes back after signing in again.

The practice reminder asks for the most missed words of the last 30 days, without giving the answer (`PracticeReminderText`), with a general line every third day. Its switch and time are only on the phone, so they are gone after signing out.

## Deleting an account

Settings → Delete account calls `delete_account()` (migration `0014`). It deletes the caller's row in `auth.users`, and the foreign keys delete the rest: entries, error events, profile, practice answers, reports and correction turns. AI call logs stay without the user id; they never contain entry text. Until the migration has run, the app shows an error and deletes nothing.

Every new table with user data needs `references auth.users(id) on delete cascade`.

## AI corrections

`backend/supabase/functions/correct-entry/` is the Edge Function behind the correction screen. The app sends the entry id; the function:

1. checks the caller's access token and that the entry is theirs,
2. loads the active prompt from `prompt_versions` (canonical text in `backend/prompts/`),
3. takes one of the user's two corrections for the day (`claim_correction_turn()`), or stops with `{"status":"unavailable","reason":"daily_limit"}`,
4. calls the model through `callModel(provider, model, messages)` in `functions/_shared/model-adapter.ts`,
5. validates the JSON against schema version 1 and retries once, then drops copies of a correction beyond the number of times its fragment occurs in the entry,
6. returns `{"status":"unavailable"}` if both attempts fail, stores nothing and gives the turn back,
7. otherwise stores `corrected_text` and `corrections` on the entry, replaces its `error_events` and uses up the turn, in one transaction (`save_correction()`),
8. writes one `ai_call_logs` row per model call: model, tokens, latency, validation result. Never entry text.

Every correction names a rule from the taxonomy in `backend/prompts/taxonomy-v1.json`, so the same mistake gets the same `rule_id` in every entry. The function turns a made-up rule into its category's catch-all (`….sonstiges`). The rule ids are also in the active prompt (v3) and `functions/_shared/taxonomy.ts`, and the app has a copy of the file for the rule names. The Deno tests fail when they differ. To change the rules, add a new prompt version in a new migration.

Only the function writes `error_events`, `ai_call_logs` and corrections. The app cannot.

### Two corrections a day

Each person gets two corrections a day. The server enforces it with `correction_turns` (migrations `0011` and `0015`, where `c_daily_limit` sets the number); the app only shows it. The day is the entry's date, so it follows the user's own time zone. A failed AI call doesn't count, but after 10 failed requests the server stops trying for that day. Saving the same text again costs nothing. Editing an entry keeps its correction until the new one is stored, together with the text it was made for (`entries.corrected_source`).

To test again on the same day, give yourself new turns in the SQL Editor, then save the entry in the app:

```sql
delete from public.correction_turns
where user_id = (select id from auth.users where email = '<your email>');
```

### Deploy

Needs the [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started) and a Groq API key from console.groq.com. Run from `backend/`:

```sh
cd backend
supabase login
supabase link --project-ref <your-project-ref>
supabase db push                                   # runs the new migrations
supabase secrets set GROQ_API_KEY=<your-groq-key>
supabase functions deploy correct-entry
```

Run migration 0003 before installing an app build from this version: the app now clears the `corrections` column on every save, and that column only exists after 0003.

Run migration 0011 before deploying its `correct-entry` and before installing its app build: both use what it creates.

Optional secrets: `AI_MODEL` (default `openai/gpt-oss-120b`), `AI_PROVIDER` (default `groq`), and `GROQ_JSON_MODE=json_object` for a Groq model without strict structured outputs. The Groq key lives only in the function's secrets, never in the app or the repo.

### Trends

The Trends tab reads the last 8 calendar weeks of `error_events` (`TrendService`). A week with a corrected entry but no error of a category counts as 0; a week without corrected entries has no point. A rule is recurring when it appears in at least 3 entries in the last 30 days (`recurringEntryThreshold`, `recurringWindowDays`). Catch-all rules never count as recurring, because they collect unrelated mistakes.

Below the journal cards, a Practice section shows the share of right answers per week, the most missed pairs, and Practice next to the journal (`PracticeTrends`, `PracticeTrendsSection`). The rules are in section 4.5 of the [Practice spec](docs/plans/2-practice-tab-spec.md).

### Tests

```sh
cd backend/supabase/functions/correct-entry
deno test --allow-read . ../_shared
```

The tests use a fake store and a scripted model, so they need no network or keys.

## Sentences with Anki words

"Write sentences" in the Practice tab takes words from an Anki export and has the learner's sentences checked by AI. How it works and why: [docs/plans/3-sentence-practice.md](docs/plans/3-sentence-practice.md).

To deploy, from `backend/`, in this order. It uses the same `GROQ_API_KEY` secret as `correct-entry`:

```sh
supabase db push --remote                          # migration 0017
supabase functions deploy check-sentences
```

Each person gets 3 checks a day. To test again on the same day:

```sql
delete from public.sentence_check_turns
where user_id = (select id from auth.users where email = '<your email>');
```

Tests: `cd backend/supabase/functions/check-sentences && deno test --allow-read .`, and `backend/supabase/tests/sentence_check_test.sql`, which runs like `rls_test.sql`.

### Syncing from Anki on the computer

The page in `web/` reads the chosen decks from Anki through the [AnkiConnect](https://ankiweb.net/shared/info/2055492159) add-on and stores them in `anki_syncs` (migration `0018`). The app downloads them when "Write sentences" opens. It runs on the computer that has Anki, and needs Node 22.12 or newer.

Once:

1. From `backend/`: `supabase db push --remote` (migration `0018`).
2. In the Supabase dashboard, under Authentication → URL Configuration, add `http://localhost:5173` to Redirect URLs.
3. Copy `web/.env.example` to `web/.env` and fill in the same URL and anon key as in `ios/Config/Debug.local.xcconfig`. Write the URL normally, without `$()`.
4. `cd web && npm install`

Then, with Anki open: `cd web && npm run dev`. Sign in with the email from the app, choose decks, and sync.

Tests: `cd web && npm test`, and `backend/supabase/tests/anki_sync_test.sql`, which runs like `rls_test.sql`.

## Practice questions

The Practice tab (see `docs/plans/2-practice-tab-spec.md`) takes its questions from `public.practice_questions`. They are written in `backend/practice/questions-v1.txt` (400, migration `0007`), `questions-v2.txt` (230 for more verbs, migration `0008`) and `questions-v3.txt` (52 for nouns, migration `0010`). This checks the newest file and rebuilds its migration:

```
deno run --allow-read --allow-write backend/scripts/build_practice_bank.ts
```

Once a migration has run on a shared environment, do not rebuild it: add a new file and migration to `BANKS` in that script, or change single questions with a new migration.

Every question also has its whole sentence in English and Vietnamese, in `backend/practice/translations-v1.txt` (migration `0016`, built by `backend/scripts/build_practice_translations.ts`). A new question needs a line there too, in a new file and migration once `0016` has run.
