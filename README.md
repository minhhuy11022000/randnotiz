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

## Mock data

The app currently runs entirely on an in-memory mock backend (`ios/Randnotiz/Data/Mock/`):

- About 45 seeded German entries over the last 8 weeks, with a 6-day streak ending yesterday.
- A small rule-based "corrector" that recognises a few common learner mistakes (Kasus, Genus, Wortstellung, Nebensatz, Perfekt, Rechtschreibung, comma before „dass“).
- Data resets on every launch.

Settings → Developer (mock data) has switches to simulate a failed save and an unavailable correction, so every screen state can be tried.

Features only talk to the `EntryRepository`, `ErrorEventRepository` and `CorrectionService` protocols (`AppServices`), so Supabase can replace the mock in Phase 1 without changing feature code.

## Configuration

`ios/Config/*.xcconfig` holds per-configuration settings (Debug, Staging, Release). Put real Supabase values in an untracked `ios/Config/<Configuration>.local.xcconfig`. Never put the service role key in the app or the repo.
