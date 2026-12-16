# Randnotiz

A calm German journaling app for iOS. Write one entry a day, get gentle corrections, and see which mistakes repeat over time.

See `docs/plans/1-randnotiz-development-plan.md` for the plan and `docs/randnotiz-screens.md` for the screen spec.

## Layout

```
ios/        Xcode project (SwiftUI, iOS 17+)
backend/    Supabase migrations (Edge Functions, RLS tests and prompts come in Phases 1–2)
docs/       Requirements, screen spec, plan, designs
```

## Running the app

1. Open `ios/Randnotiz.xcodeproj` in Xcode.
2. Pick the `Randnotiz` scheme and an iPhone simulator, then Run.
3. Run the tests with ⌘U.

To run on a real iPhone, set your team under Signing & Capabilities.

## Backends

The app picks its backend at launch:

- **Supabase**, when `SUPABASE_URL` and `SUPABASE_ANON_KEY` are set (see Configuration). You sign in with an email magic link, and entries and error events live in Supabase. Corrections still come from the mock corrector until the `correct-entry` Edge Function exists, so they are kept in memory only.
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

After every new migration, run the RLS tests in `backend/supabase/tests/rls_test.sql` (paste into the SQL Editor, or `psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f backend/supabase/tests/rls_test.sql`). They run in a transaction that rolls back, so nothing is saved. A failure stops with an error starting with "RLS test failed:".

To sign in on the simulator, open the magic link email on your Mac, copy the link, and run `xcrun simctl openurl booted "<link>"`.
