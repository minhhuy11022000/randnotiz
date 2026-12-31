# Randnotiz: Screen Specification (for Google Stitch)

Status: Draft v0.1
Last updated: 2026-11-04
Companion to: randnotiz-requirements.md

This file describes the screens, components, and states for the Randnotiz iOS MVP. Use it to write Stitch prompts one screen at a time. Copy the relevant sections into the prompt. Do not paste this whole file at once.

## 1. Design Direction

### 1.1 Tone

- Calm, gentle, and encouraging. The app should feel like a personal diary, not a grading tool.
- Pastel palette, low saturation. Nothing should feel bright, loud, or glaring.
- Corrections must look helpful, not punishing. Avoid alarm red for errors. Use the soft yellow highlight (#FCE7A1) instead.

### 1.2 Colour

- Palette: Palette A (dusty blue), chosen 2026-11-04.
- Background: #FBF9F4 (warm cream). Avoid pure #FFFFFF.
- Surface (cards, input area): #F0EDE5.
- Primary text: #2F3A46 (slate). Secondary text: #5B6670. Not pure black.
- Primary accent (Save and main actions): #3F6F9C (dusty blue). One accent only.
- Correction highlight: #FCE7A1 (soft yellow). Not red. One exception: the learner's wrong words in Practice are struck through in red (#B3261E light, #F28B82 dark).
- Dark mode: background #1E2630, accent #7FA7CC. Do not invert colours directly.
- Accessibility: pastel is pleasant but must still work. Body text must meet WCAG AA contrast (at least 4.5:1 against its background). Test every text and background pair, especially for correction highlights.

### 1.3 Shape

- Corner radius: moderate and consistent. Buttons about 10 to 12 pt, cards about 14 to 16 pt.
- Do not use fully rounded pill-shaped buttons. Keep buttons as rounded rectangles.
- Shadows: very soft or none. Prefer subtle borders or tonal surface changes over heavy shadows.

### 1.4 Typography

- Body text: a readable humanist sans-serif or a soft serif. Comfortable line height (about 1.5).
- Diary text area: generous size, easy to read for long entries.
- Headings: same family, slightly heavier weight, not large or shouty.
- Language: English interface. German sample text should use correct umlauts and ß.

### 1.5 Spacing and layout

- Generous whitespace. One main action per screen.
- Single column on iPhone. Respect the safe area and the home indicator.
- Touch targets at least 44 pt.

### 1.6 Motion and feedback (static notes for designers)

- Save and correction states should feel calm. No flashing or aggressive transitions.

## 2. Design System Prompt (run this first)

```
Create a design system for "Randnotiz", a mobile journaling app for
learning German, for iOS. Tone: calm, gentle, encouraging, like a personal
diary. Palette: soft pastel and low saturation. Background warm cream
#FBF9F4 (not pure white). Surface #F0EDE5. Primary accent dusty blue
#3F6F9C for main actions only. Correction highlight soft yellow #FCE7A1.
Primary text slate #2F3A46, secondary text #5B6670, never pure black.
Nothing bright, loud, or glaring. Corrections must look helpful, not
punishing: avoid alarm red. One exception: in Practice, a wrong word the learner
chose is struck through in #B3261E (dark mode #F28B82). Corner radius moderate: buttons about 10 to 12
points, cards about 14 to 16 points, not pill-shaped. Very soft or no
shadows. Generous spacing, one main action per screen. Readable humanist
sans-serif, comfortable line height. Dark mode: background #1E2630, accent
#7FA7CC, desaturated. All text must meet WCAG AA contrast.
```

## 3. Screen List

Screens are grouped by flow. Each screen lists its purpose, components, and states.

### Flow A: Onboarding and sign-in

**A1. Welcome**

- Purpose: introduce the app in one or two sentences.
- Components: app name, short tagline, primary button "Get started", secondary text link "I already have an account".
- States: default only.

**A2. Sign in**

- Purpose: sign in with email (magic link) or other methods chosen later.
- Components: email field, primary button "Send link", note explaining the link.
- States: default, email invalid, link sent (confirmation message), network error.

**A3. Privacy notice (before first entry)**

- Purpose: state clearly that entries are stored on the server and the developer can access them, and that text is sent to an AI service when saved for correction. Link to the full privacy policy.
- Components: heading, short explanatory text, checkbox or "I understand" button, link to policy.
- States: default; must be accepted before the first entry is saved.
- Note: this screen is required by the privacy design. Do not hide it.

**A4. Permissions (microphone and speech)**

- Purpose: explain why microphone access is needed before the system prompt appears.
- Components: short explanation, primary button "Continue", secondary "Type instead".
- States: default.

### Flow B: Daily entry

**B1. Today (entry screen)**

- Purpose: the main screen. Write or dictate today's German entry.
- Components:
  - Header: today's date, streak count (small, not loud).
  - Large text area with a German question as placeholder, such as "Wie war dein Tag?". It changes every day (`WritingPrompt`) and is the same one the reminder asks.
  - Input method label: "Typed" or "Voice" (small, subtle).
  - Microphone button for dictation (secondary visual weight).
  - Primary button "Save" (main accent).
  - Word count (subtle, bottom of text area).
  - Navigation: Today, Calendar, Trends, Settings.
- States:
  - Empty (no text yet, placeholder visible).
  - Typing.
  - Ready to save (text present, Save enabled).
  - Saving (button shows a gentle progress indicator).
  - Entry already saved today (show it, with option to edit). The first time, also a small card offering the daily reminder: "Remind me at 20:00" or "Not now".
  - Offline (if offline writing is supported).

**B2. Dictation**

- Purpose: record a spoken entry, then review the transcript.
- Components:
  - Large microphone button in centre, pulses softly while recording.
  - Elapsed time and maximum length indicator.
  - Stop button.
  - After stopping: transcript shown as editable text, with buttons "Continue" (goes to review) and "Record again".
- States:
  - Ready to record.
  - Recording.
  - Paused (after interruption) with "Resume".
  - Transcript ready for review.
  - Language warning (transcript appears not to be German).
  - Permission denied, with link to Settings and option "Type instead".
  - Recording too short or silent.
  - Network failure (if cloud transcription is used): text is kept and user can retry.

**B3. Review before saving**

- Purpose: let the user fix misrecognised words before the correction service sees them. This step is required for voice entries.
- Components: editable text, short note "Check the spelling before saving", primary button "Save and check".
- States: default; voice entries show the note, typed entries may omit it.

### Flow C: Correction review

**C1. Correction result**

- Purpose: show the original text, the corrected text, and each correction with a short explanation.
- Components:
  - Segmented control or toggle: "Original" and "Corrected" views. Original is always available.
  - Corrected view: corrections highlighted in soft peach or amber, not red.
  - Correction list below or as a sheet: each item shows category (for example Kasus), original fragment, correction, and a short explanation.
  - Button "Done" (primary), and "Save as flashcard" on each item (optional for MVP).
- States:
  - Loading (gentle indicator, "Checking your entry").
  - Result shown.
  - No corrections found (positive message, not a blank screen).
  - Correction unavailable (AI error or invalid response): original text shown, message "Correction isn't available right now. Your entry is saved."
  - Voice entry note: small line "Some punctuation changes may come from voice input." (only for voice entries).

**C2. Correction detail (sheet)**

- Purpose: show one error in more depth.
- Components: category, rule name, original and corrected fragment side by side, explanation paragraph, "Got it" button.
- States: default.

### Flow D: Progress

**D1. Calendar**

- Purpose: see which days have entries, and the current streak.
- Components: monthly calendar grid with soft indicators on days with entries, streak summary card, tap a day to open its entry.
- States: empty month (encouraging message), current month, a day with entry (opens read-only entry view).

**D2. Entry view (read-only)**

- Purpose: review a past entry and its corrections.
- Components: date, original text, toggle to corrected view, correction list, button "Edit" (if within allowed rules).
- States: default; saved with corrections; saved without corrections; correction unavailable.

**D3. Trends**

- Purpose: show whether errors are decreasing over time.
- Components:
  - Chart: error rate per category over weeks. Gentle colours, no more than four lines or bars visible at once.
  - Summary card: "Recurring this month" with the top three repeated categories.
  - Toggle: "Include voice punctuation" (off by default, see requirements section 18.4).
  - Practice section: correct answers per week, most missed pairs (tap to see the missed questions), Practice next to the journal. See section 4.5 of the [Practice spec](plans/2-practice-tab-spec.md).
  - Button "Export flashcards".
- States:
  - Not enough data (fewer than about five entries): show a message that trends appear after more entries.
  - Data shown.
  - Filtered by category.

**D4. Recurring errors list**

- Purpose: list errors the user repeats across entries, sorted by frequency.
- Components: list rows with category, rule, count, last seen. Tap a row to see examples from past entries (correction only, no quoting full entries).
- States: empty (no recurring errors yet, encouraging message), populated.

### Practice

The Practice tab sits between Calendar and Trends. Its screens and Stitch prompts are in [practice-screens.md](practice-screens.md).

### Flow E: Flashcards

**E1. Export flashcards**

- Purpose: choose which recurring errors to export as cards.
- Components: checklist of recurring errors, count selected, primary button "Export CSV", note "Import the file into Quizlet".
- States: nothing selected (button disabled), selected, export in progress, export done (share sheet).

### Flow F: Settings

**F1. Settings**

- Purpose: reminders, dictation, account, and privacy.
- Components: grouped list.
  - Reminders: to write and to practise, each with on/off and a time picker.
  - Dictation: on/off, language (German, fixed for MVP).
  - Account: email, sign out, delete account (with confirmation).
  - Privacy: link to policy, what is stored, data export (later).
  - Subscription: current plan, manage.
  - Interface language: English (Vietnamese later).
- States: default; delete confirmation dialog.

**F2. Reminder**

- Purpose: set the daily reminder time. The reminder comes only on days without an entry. A second one, to practise, comes only on days without practice and asks for words the user missed. Practice offers it once after a round.
- Components: time picker, toggle, short explanation.
- States: notifications permission denied (show how to enable).

### Flow G: Subscription

**G1. Paywall**

- Purpose: explain premium value and offer a trial.
- Components:
  - Heading, short list of benefits (more corrections, full trends, flashcard export).
  - Plan options: monthly and yearly, prices shown as placeholders.
  - Primary button "Start trial" (pending trial decision).
  - Text links: "Restore purchases", "Terms", "Privacy".
- States: default, purchase in progress, purchase failed, purchase complete.
- Note: prices are placeholders until pricing is decided.

**G2. Free limit reached**

- Purpose: inform the user they reached this week's correction limit, without punishing tone.
- Components: calm message, what resets and when, button "See plans", secondary "Keep writing" (entries save without correction).
- States: default.

## 4. Empty and Error State Copy (for reference)

Use gentle language. Examples:

- No entries yet: "Your first entry is waiting. Even one sentence counts."
- No trends yet: "Trends appear after a few entries. Keep writing."
- Correction unavailable: "Correction isn't available right now. Your entry is saved."
- Offline: "You're offline. Your entry is saved on this device."

## 5. Checklist for Each Stitch Output

For each generated screen, check:

- [ ] Colours are pastel and not glaring. No pure white or pure black.
- [ ] No alarm red for corrections.
- [ ] Buttons are rounded rectangles, not pills.
- [ ] One clear primary action.
- [ ] Text contrast meets WCAG AA.
- [ ] Touch targets are at least 44 pt.
- [ ] Original text is always accessible on the correction screen.
- [ ] Empty, loading, and error states exist for this screen.
- [ ] Dark mode is defined.
- [ ] Layout works on iPhone width.

## 6. Screen Prompt Template

Use this structure for each screen:

```
Design the [SCREEN NAME] screen for the Randnotiz iOS app, using the design
system already created. [One-sentence purpose.]

Components, top to bottom:
- [component]
- [component]

Primary action: [action].

Show these states as separate frames: [state 1], [state 2], [state 3].

Keep the palette pastel and low saturation. Buttons rounded rectangles,
not pill-shaped. No alarm red.
```

Example, for the correction result screen:

```
Design the Correction Result screen for the Randnotiz iOS app, using the
design system already created. Show the user's German diary entry with
corrections, and the explanation for each correction.

Components, top to bottom:
- Segmented control: "Original" and "Corrected"
- Text area showing the text, with corrections highlighted in soft yellow
- List of corrections below, each with category label, original fragment,
  corrected fragment, and a short explanation
- Primary button "Done" at the bottom

Primary action: Done.

Show these states as separate frames: result shown, no corrections found,
correction unavailable (original text only with a calm message).

Keep the palette pastel and low saturation. Buttons rounded rectangles,
not pill-shaped. No alarm red.
```

## 7. Order of Work in Stitch

1. Design system (section 2).
2. Today (B1) and Dictation (B2).
3. Correction result (C1) and detail (C2).
4. Calendar (D1) and Trends (D3).
5. Onboarding, sign-in, privacy notice (A1 to A4).
6. Settings and reminder (F1, F2).
7. Paywall and limit screens (G1, G2).
8. Recurring errors and flashcard export (D4, E1).
9. Dark mode review across all screens.

Keep Stitch output for each screen with the prompt that produced it. This helps when you need to regenerate a screen or explain the design later.
