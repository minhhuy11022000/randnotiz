# Randnotiz: Development Plan (iOS MVP)

Status: Draft v0.1
Last updated: 2026-11-08
Companion to: randnotiz-requirements.md, randnotiz-screens.md

## 0. Decisions made in this plan

These were open in the requirements. This plan assumes them so work can start. Change any of them before Phase 1 begins.

| Open question | Decision for this plan | Reason |
|---|---|---|
| Mobile framework | Native SwiftUI, iOS 17 or later | Runs directly in Xcode, no cross-platform layer for an iOS-first MVP. Android later may use a different stack. |
| Sign-in methods | Email magic link only for MVP | Fewest moving parts. Sign in with Apple can be added in Phase 4 without a rewrite. |
| Offline behaviour | Read-only cache of recent entries, writes require network | Simplest correct option. Full offline queue is Phase 5. |
| Transcription engine | Apple Speech on device for MVP | No per-use cost, audio stays on device. Groq Whisper stays as an option for comparison. |
| AI provider | Groq, behind an adapter, called from a Supabase Edge Function | Keeps the API key off the device. |

If you choose React Native or Flutter instead, Phases 1 to 3 still apply. Only the client code changes.

## 1. Repository and project layout

Create one repository with two parts:

```
randnotiz/
├── ios/                     # Xcode project (Randnotiz.xcodeproj)
│   └── Randnotiz/
│       ├── App/             # app entry, root navigation, environment config
│       ├── Core/            # models, error types, date helpers
│       ├── Data/            # Supabase client, repositories, local cache
│       ├── Correction/      # client side of the correction call, schema validation
│       ├── Voice/           # speech recognition wrapper, transcript edit ratio
│       ├── Features/
│       │   ├── Today/
│       │   ├── Dictation/
│       │   ├── Correction/
│       │   ├── Calendar/
│       │   ├── Trends/
│       │   ├── Flashcards/
│       │   ├── Settings/
│       │   └── Onboarding/
│       ├── DesignSystem/    # colours, typography, button styles (from Stitch output)
│       └── Resources/       # Localizable.strings (en first, vi later)
├── backend/
│   ├── supabase/
│   │   ├── migrations/      # SQL, versioned
│   │   ├── functions/       # Edge Functions: correct-entry, transcribe-entry
│   │   ├── tests/           # pgTAP or SQL checks for RLS
│   │   └── seed.sql
│   └── prompts/             # versioned correction prompts (v1, v2, ...)
├── evals/
│   ├── test-set.jsonl       # German sentences, correct version, error labels
│   └── run_eval.ts          # runs the test set against the adapter
├── docs/
│   ├── randnotiz-requirements.md
│   ├── randnotiz-screens.md
│   └── randnotiz-development-plan.md
└── README.md
```

Setup steps:
1. Create the Git repository. Add a `.gitignore` for Xcode (DerivedData, xcuserdata) and Supabase (`.env`, `.temp`).
2. In Xcode, create an iOS App project named Randnotiz, interface SwiftUI, language Swift, storage None. Save it in `ios/`.
3. Set the minimum deployment target to iOS 17.
4. Add Swift Package dependency: `supabase-swift`, from its GitHub repository, using Xcode's package manager.
5. Create three build configurations (Debug, Staging, Release) with separate Supabase URLs. Never put the service role key in any of them.
6. Commit the empty project before any feature work.

## 2. Phases overview

| Phase | Goal | Exit criteria |
|---|---|---|
| 0. Setup | Repo, Xcode project, Supabase project, CI basics | App builds and runs on simulator and on a real iPhone |
| 1. Data and auth | Sign in, schema, RLS tests | A user can sign in and cannot read another user's rows |
| 2. Core writing loop | Write, save, correct, show result | Entry saved, correction shown, original preserved |
| 3. Error tracking | Error events, trend data, recurring errors | Trend and recurring views show real data from test entries |
| 4. Retention features | Reminders, streak, calendar, Quizlet export | Streak correct across days, CSV imports into Quizlet |
| 5. Voice input | Dictation, review step, transcript ratio | Dictation to saved entry works on device |
| 6. Subscription and limits | Paywall, free quota, trial | Sandbox purchase works, quota enforced server side |
| 7. Internal test | One month with testers | Success criteria in requirements section 16 measured |

The Practice tab (preposition exercises) was added on 2026-12-24 and has its own plan: [2-practice-tab-spec.md](2-practice-tab-spec.md).

Phase 1 should start only after Phase 0 is finished. Phases 4 and 5 can overlap once Phase 3 is stable.

## 3. Phase 0: Setup

Tasks:
- [ ] Create Supabase project (EU region, for GDPR reasons).
- [ ] Enable MFA on Supabase, GitHub, and Apple Developer accounts (requirements section 11).
- [ ] Install Supabase CLI. Run `supabase init` in `backend/`.
- [ ] Create the Xcode project as described in section 1.
- [ ] Add a placeholder `Localizable.strings` with English keys.
- [ ] Add a `Config.xcconfig` per build configuration for the Supabase URL and anon key. The anon key is public by design. Keep it out of the repo history if your policy requires it.
- [ ] Verify: app launches in simulator, shows a placeholder screen.

## 4. Phase 1: Data and auth

### 4.1 Schema

Write the first migration in `backend/supabase/migrations/0001_init.sql`. The tables follow requirements section 10:

```sql
create table public.entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  original_text text not null,
  corrected_text text,
  input_method text not null check (input_method in ('typed', 'voice')),
  stt_engine text,
  stt_version text,
  entry_date date not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, entry_date)
);

create table public.error_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  entry_id uuid not null references public.entries(id) on delete cascade,
  category text not null,
  rule_id text not null,
  entry_error_count int not null,
  entry_word_count int not null,
  input_method text not null,
  possible_stt_artifact boolean not null default false,
  transcript_edit_ratio real,
  prompt_version text not null,
  created_at timestamptz not null default now()
);

create table public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  timezone text not null default 'UTC',
  reminder_time time,
  created_at timestamptz not null default now()
);

alter table public.entries enable row level security;
alter table public.error_events enable row level security;
alter table public.profiles enable row level security;

create policy "owner reads entries" on public.entries
  for select using (auth.uid() = user_id);
create policy "owner writes entries" on public.entries
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "owner reads error events" on public.error_events
  for select using (auth.uid() = user_id);
create policy "owner writes error events" on public.error_events
  for insert with check (auth.uid() = user_id);

create policy "owner manages profile" on public.profiles
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
```

Notes:
- `unique (user_id, entry_date)` enforces one entry per day. If you later allow multiple entries per day, remove it.
- Corrections are written by the Edge Function using the service role, so `error_events` has no client update or delete policy. This keeps the correction record tamper-resistant.
- Add `ai_call_logs` and `prompt_versions` in migration `0002`. Neither stores entry text.

### 4.2 RLS tests

- [ ] Create two test users. Confirm user A cannot select, update or delete user B's rows in `entries`, `error_events` and `profiles`.
- [ ] Confirm an unauthenticated request returns no rows.
- [ ] Keep these tests in `backend/supabase/tests/` and run them before each migration release.

### 4.3 Client auth

- [ ] Implement magic link sign-in (`SupabaseClient.auth.signInWithOTP`).
- [ ] Handle the redirect URL with a custom scheme, for example `randnotiz://auth-callback`. Register it in Supabase Auth settings.
- [ ] Store the session with the SDK default. Do not write tokens to UserDefaults.
- [ ] Verify: sign in on simulator, sign out, sign in again.

### 4.4 Privacy notice gate

- [ ] Show the privacy notice screen (A3 in `randnotiz-screens.md`) before the first entry can be saved.
- [ ] Store acceptance in `profiles` with a timestamp. Add a `privacy_accepted_at` column in migration `0001` or `0002`.
- [ ] Verify: a new account cannot reach the Today screen without accepting.

## 5. Phase 2: Core writing loop

### 5.1 Local model and repository

- [ ] Define `Entry` as a Codable struct matching the `entries` table.
- [ ] Define `EntryRepository` with `fetchToday()`, `save(text:)`, `fetchRecent(limit:)`.
- [ ] Cache the last 30 entries in a local store (SwiftData or a JSON file). Read from cache first, then refresh.
- [ ] Writes go to the server first. If the network fails, show an error and keep the text on screen. Do not lose the text.

### 5.2 Today screen

- [ ] Build B1 from `randnotiz-screens.md`: header, text area, input label, word count, Save button.
- [ ] Use the design tokens from Stitch output in `DesignSystem/`. Do not hard-code colours in views.
- [ ] States: empty, typing, ready to save, saving, already saved today.
- [ ] Verify: text persists after app restart while unsaved (use `@AppStorage` or a draft file, cleared on save).

### 5.3 Correction Edge Function

Create `backend/supabase/functions/correct-entry/index.ts`:

1. Verify the caller's JWT. Reject if missing or invalid.
2. Load the active prompt version from `prompt_versions`.
3. Call the Groq adapter with the entry text and prompt.
4. Validate the JSON response against a schema (zod or equivalent). Retry once on failure.
5. If still invalid, return status `unavailable` and do not write a correction.
6. On success, update `entries.corrected_text`, insert rows into `error_events`, and insert one row into `ai_call_logs` with model, tokens, latency, and validation result. Do not log text.
7. Return the corrected text and the correction list to the client.

Adapter rule: the function calls `callModel(provider, model, messages)`. Provider and model come from environment config. Application code never names a provider directly.

Output schema (version 1):

```json
{
  "corrected_text": "string",
  "corrections": [
    {
      "category": "Kasus | Genus | Verb-Präposition | Wortstellung | Nebensatz | Perfekt-Präteritum | Rechtschreibung | other",
      "rule_id": "string",
      "original": "string",
      "corrected": "string",
      "explanation": "string (English or Vietnamese, matching the interface language)"
    }
  ]
}
```

Verify:
- [x] A valid response is stored and returned.
- [x] A malformed response is retried, then returns `unavailable`.
- [x] The Groq key is read from an Edge Function secret, not from the client.

### 5.4 Correction result screen

- [ ] Build C1 from `randnotiz-screens.md`: Original and Corrected toggle, highlights, correction list.
- [ ] Original text is always available, even when the correction is unavailable.
- [ ] Show the "unavailable" state with the calm message from section 4 of the screens spec.
- [ ] Verify: each state renders on iPhone SE size and on the largest Pro Max size.

## 6. Phase 3: Error tracking

- [x] Build the category and rule taxonomy as a versioned file in `backend/prompts/taxonomy-v1.json`. Requirements open question 8 needs an answer before this step. Start with the categories in the schema above.
- [x] Implement `TrendService` that reads `error_events` for the current user and returns counts per category per week.
- [x] Build D3 (Trends) with a line chart, no more than four series at once. Use Swift Charts.
- [x] Build D4 (Recurring errors): a rule is "recurring" when it appears in at least three entries in the last 30 days. Make the threshold a constant so it can be changed after testing.
- [x] Filter out `possible_stt_artifact = true` rows from the default trend view. Add the toggle "Include voice punctuation".
- [x] Verify: insert synthetic error events for a test user, confirm the chart and recurring list match a hand count.

## 7. Phase 4: Retention features

### 7.1 Reminders

- [x] Put back the Reminders section in `SettingsView` (toggle and time). It was removed before the first TestFlight build because it did nothing yet.
- [x] Request notification permission at the first reminder setup, not at launch.
- [x] Schedule a daily local notification at the user's chosen time (`UNUserNotificationCenter`).
- [x] Use local notifications only for MVP. No push server needed.
- [x] Store the chosen time in `profiles.reminder_time`.
- [x] Remind only on days without an entry, and offer the reminder once in Today after the first saved entry.
- [x] Change the question every day, and add a second reminder to practise that asks for missed words.
- [ ] Verify: the notification fires on a real device at the chosen time, and is cancelled when the user turns reminders off.

### 7.2 Streak and calendar

- [x] Define streak as consecutive calendar days with a saved entry, computed in the phone's time zone, the same one `entry_date` is saved with. `profiles.timezone` is not used.
- [x] Missing a day resets the streak to zero.
- [x] Build D1 (Calendar): a month grid with a soft marker on days with entries. Tapping a day opens D2 (read-only entry view).
- [x] Unit test the streak function with these cases: no entries, one entry today, gap of one day, entries across a month boundary, timezone change.

### 7.3 Quizlet export

- [ ] Build E1 (Export flashcards): choose recurring errors, then export.
- [ ] Generate CSV with two columns: front (the wrong fragment with a blank or marker) and back (the correction and the explanation). Quote fields that contain commas.
- [ ] Test the file by importing into Quizlet on a web browser. Record the exact column mapping that works.
- [ ] Share with the iOS share sheet (`ShareLink`).

## 8. Phase 5: Voice input

- [ ] Put back the Dictate button in `TodayView` and the Dictation section in `SettingsView`. Both were removed before the first TestFlight build because dictation did not work yet.
- [ ] Request microphone and speech recognition permission only when the user taps the microphone button. Add `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription` to Info.plist with clear text.
- [ ] Use `SFSpeechRecognizer` with `locale` set to `de-DE`. Set `requiresOnDeviceRecognition = true` where supported, and check the result.
- [ ] Do not store audio. Keep only the transcript.
- [ ] Build B2 (Dictation) and B3 (Review before saving) from the screens spec.
- [ ] Compute `transcript_edit_ratio` on the device: the number of characters changed between the raw transcript and the text the user saves, divided by the raw length. Store only the number.
- [ ] Set `input_method = 'voice'`, `stt_engine = 'apple-speech-on-device'`, and `stt_version` from the OS version.
- [ ] Handle: permission denied, silence, recording under two seconds, interruption by a call, language detected as not German (warn before saving).
- [ ] Measure with the test set in requirements section 18.2: at least 20 dictations in varied conditions. Record word error rate in `docs/voice-eval.md`.

Decision gate: if on-device accuracy is clearly poor, evaluate Groq Whisper through the same Edge Function pattern. Audio would then leave the device, so the privacy notice and App Store privacy label must change first.

## 9. Phase 6: Subscription and limits

- [ ] Create the subscription products in App Store Connect (monthly and yearly). Prices are placeholders until the internal test is done.
- [ ] Use StoreKit 2 for purchase flow. If you use RevenueCat, add it now, because it simplifies receipt validation.
- [ ] Store entitlement state in `subscriptions`. Update it from a server-side receipt or RevenueCat webhook, not only from the device.
- [ ] Enforce the free quota in the Edge Function, not in the app. The app can display the count, but the server decides whether a correction runs.
- [ ] Build G1 (Paywall) and G2 (Limit reached) from the screens spec.
- [ ] Verify with a sandbox tester account: purchase, restore, expire, and a quota reset.

## 10. Phase 7: Internal test

Setup:
- [ ] Distribute with TestFlight to the developer and a small group of testers (aim for 5 to 10 people).
- [ ] Add a short in-app feedback form that stores text in a `feedback` table. Do not attach entry text.
- [ ] Set up the admin view in Supabase Studio: a saved query for cost per day from `ai_call_logs`, and one for entries per user per week from `entries` (count only).

Measure, as in requirements section 16:
- [ ] Share of correction calls with valid JSON (target 98% or more).
- [ ] Median time from save to correction on Wi-Fi (target under 5 seconds).
- [ ] Share of testers writing on 5 or more days in the first two weeks (target 40% or more).
- [ ] Monthly cost per active user.
- [ ] Voice success rate and word error rate.

Stop and review at the end of week two. If the JSON validity rate is below 98%, fix the prompt or the schema before continuing.

## 11. Testing strategy

| Layer | What | Tool |
|---|---|---|
| Unit | Streak logic, CSV builder, edit ratio, schema validation | XCTest |
| Database | RLS policies, uniqueness, cascade delete | pgTAP or SQL test scripts |
| Edge Function | Retry logic, adapter, no text logged | Deno test |
| Quality | Correction accuracy on test set | `evals/run_eval.ts` |
| UI | Each screen state on two device sizes | Xcode previews, then manual on device |
| Device | Microphone, notifications, StoreKit sandbox | Real iPhone, TestFlight |

Run the quality eval before every change to `backend/prompts/`.

## 12. Privacy and security checklist (before any external tester)

- [ ] Privacy policy published and linked in the app and on App Store Connect.
- [ ] Privacy label states: entries stored on server, text sent to AI provider, developer can access entries.
- [ ] No service role key in the app, the repo, or the build settings.
- [ ] Account deletion works end to end: deletes entries, error events, profile, and auth user. Test with a real account.
- [ ] Backup retention period decided and written in the policy.
- [ ] Audit log table exists for access to `entries` by the developer role.
- [ ] Groq terms reviewed for data retention and training use. DPA requested if EU users are targeted.

## 13. Git workflow

- `main` is always buildable.
- Work in branches named `phase-N/short-name`, for example `phase-2/correction-screen`.
- Migrations are append-only. Never edit a migration that has run on any shared environment.
- Prompt changes are a separate commit with the eval result in the commit message.
- Tag each TestFlight build: `v0.1.0-testflight-1`.

## 14. Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Groq output not valid JSON often | Corrections fail | Schema validation, one retry, eval gate before release |
| Apple on-device German dictation weak | Voice entries noisy | Review step, edit ratio, decision gate in Phase 5 |
| Service role key leaked | Full data exposure | Keep in Edge Function secrets only, scan repo in CI |
| Users confused by plaintext storage | Trust loss | Privacy notice gate, clear policy wording |
| Streak logic wrong across timezones | Users lose trust | Unit tests with timezone cases |
| App Review rejects privacy label | Launch delay | Draft label during Phase 2, not at submission |

## 15. Open items for you to decide

1. Confirm native SwiftUI (section 0). If you prefer React Native or Flutter, tell me before Phase 0.
2. Trial length and free weekly quota (requirements open questions 4 and 7).
3. Taxonomy of error categories for version 1 (requirements open question 8).
4. Whether to keep audio at all for voice entries (requirements open question 12). This plan assumes no.
5. Whether to offer Sign in with Apple at launch.
