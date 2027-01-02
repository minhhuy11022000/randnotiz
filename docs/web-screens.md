# Randnotiz: Web Screens (for Google Stitch)

Status: prompts ready, nothing designed or built yet
Last updated: 2027-01-02
Companion to: [randnotiz-screens.md](randnotiz-screens.md) and [practice-screens.md](practice-screens.md) (the iPhone screens, with every state and text)

The web version has the same features as the iPhone app. It keeps the colours, fonts and words, and uses the wide screen for one idea the phone has no room for: **corrections stand in the margin next to the text**, like notes in a book. That is what "Randnotiz" means.

## Assumptions

Dylan has not decided these yet. Each is easy to change before the design starts.

| Assumption | If it changes |
|---|---|
| Computer first, and usable on a phone | Phone first: start with section 7 instead of W1 |
| No daily reminders and no import of Anki files in the first version | Add reminders to W14 and the import to W13 |
| People can create an account on the web, with the same privacy notice as in the app | Remove "New here?" from W2, and W2b and W3 |
| Sign-in with email and password, with Apple, or with an email link as now. No username | With a username: change the label in W2 to "Email or username" and add a username field to W2b |
| No dictation, flashcard export or paid plan, because the app doesn't have them yet | Add them when the app has them |

## 1. How to run it

1. Make a new Stitch project "Randnotiz Web" and choose **Web**, not App, as the type of design.
2. Paste the start prompt (section 2). It makes the design system and the first screen. Don't go on until the sidebar, colours and fonts are right, because every other screen copies them.
3. Paste the other prompts one at a time, in order. Each makes **one screen**. For a follow-up prompt (W1b, W1c ...), select the finished screen first.
4. If Stitch drops parts or rebuilds the layout, go back to the last good version and send a smaller change.
5. Check each screen against section 9. Do phone width (section 7) and dark mode (section 8) last.
6. Export each screen as PNG to `docs/design/web/`, named after its prompt: `w1-today-empty.png`, with `-phone` or `-dark` at the end for those versions.

## 2. W1: Start prompt (design system and Today)

```
Design a web app called "Randnotiz" for desktop browsers, 1440 px wide. It is
a calm journal for people learning German: they write one entry a day, get
gentle corrections, and practise what they get wrong. It should feel like a
personal notebook, not a dashboard, a game or an exam.

Design system "Randnotiz Web Light", use it for every screen:
- Background warm cream #FBF9F4. Cards and inputs #F0EDE5. Hover #EAE6DC.
  Borders #DCD7CD, 1 px. No pure white surfaces, no pure black.
- Text #2F3A46, secondary text #5B6670.
- One accent, dusty blue #3F6F9C, for the main action, links and the selected
  menu item. White text on it.
- Corrections: soft yellow #FCE7A1 behind the corrected words, with an
  underline. Red #B3261E only for a wrong word in Practice, struck through.
- Headings in Source Serif 4 SemiBold. Everything else in Source Sans 3. Body
  16 px, journal text 20 px with line height 1.6.
- Corner radius: buttons 12 px, inputs 14 px, cards 16 px. No pill shapes, no
  shadows, no gradients, no illustrations. Thin line icons.

First screen: "Today", with an empty page.
- Left sidebar, 240 px, same background as the page, thin border on its right.
  Top: the name "Randnotiz" in serif. Menu with icon and label: Today
  (selected, accent text on a light blue tint), Calendar, Practice, Trends.
  At the bottom: Settings.
- Main area: one column, 720 px wide, centred in the space beside the sidebar.
  - Header row: serif date "Thursday, December 24" on the left. On the right a
    small leaf icon and "6 days in a row" in secondary text.
  - A large writing area, #F0EDE5, radius 16, at least 420 px high, with the
    placeholder "Wie war dein Tag?" in secondary text.
  - Below it, one row: "0 words" in secondary text on the left, a "Save" button
    on the right, disabled. The button is as wide as its text needs.

One main action per screen. Generous empty space. Nothing else on the page.
```

**W1b, writing** (select W1):

```
Show the page while writing. The writing area contains: "Heute ich bin mit
meine Freundin in die Stadt gefahren. Wir haben Glühwein getrunken, weil es war
sehr kalt." It has a 2 px accent border. The count says "19 words". "Save" is
now the filled accent button, with the small hint "Ctrl + Enter" in secondary
text to its left. Change nothing else.
```

**W1c, saved, with corrections in the margin** (select W1b). This is the most important screen of the web version:

```
Show the page after saving, with corrections. Keep the sidebar and the header.
The header now says "7 days in a row".

The main area becomes two columns, 1080 px together: the text on the left,
640 px, and a margin column on the right, 400 px, with no background of its own.

Left column:
- A segmented control: "Original", "Corrected" (selected).
- The text in a card: "Heute bin ich mit meiner Freundin in die Stadt gefahren.
  Wir haben Glühwein getrunken, weil es sehr kalt war." These words are
  underlined on soft yellow #FCE7A1: "bin ich", "meiner", "sehr kalt war".
- Below it, "19 words" on the left and a secondary button "Edit entry" on the
  right.

Margin column: title "3 corrections", then three notes, like notes in the margin
of a book. Each note has a thin accent line on its left and no card behind it:
1. Small label "Wortstellung". "ich bin" struck through in grey, an arrow,
   "bin ich" in semibold. Then "The verb comes second in a main clause."
2. Small label "Kasus". "meine" struck through in grey, arrow, "meiner". Then
   "“mit” always takes the dative."
3. Small label "Nebensatz". "war sehr kalt" struck through in grey,
   arrow, "sehr kalt war". Then "After “weil” the verb goes to the end."

Note 2 is selected: a light blue tint behind it, and "meiner" in the text has a
2 px accent outline. No red anywhere on this screen.
```

**W1d, no mistakes** (select W1c):

```
Show a saved entry without mistakes. No words are highlighted. The margin column
has no title and no notes, only a small sparkle icon and the sentence "No
corrections needed. Schön geschrieben!". Keep everything else.
```

**W1e, daily limit** (select W1c):

```
Show a saved entry without a correction, because the daily limit is used up. No
segmented control and no highlighted words, only the original text in the card.
The margin column has a small calendar icon and the text "You've used both
corrections for today. Your entry is saved, and you can get new ones tomorrow."
in secondary text. Keep everything else. Calm, not a warning.
```

## 3. Sign in and privacy

The app still signs in with an email link only. Passwords and Apple come later (Dylan, 2027-01-02), but the design has them from the start. People who have an account now have no password yet, so the email link stays.

**W2: Sign in**

```
Design the sign-in page of the Randnotiz web app, with the existing design
system. No sidebar. One column, 400 px wide, centred on the cream background.

- "Randnotiz" in large serif.
- Secondary text: "Write one entry a day in German. Get gentle corrections in
  the margin."
- Label "Email" and an input with the placeholder "you@example.com".
- Label "Password", with the text link "Forgot password?" on the right of the
  same line, and a password input with an eye icon inside on the right.
- Full-width primary button "Sign in", 48 px high.
- A thin line with the word "or" in the middle, in secondary text.
- Full-width button "Sign in with Apple", 48 px high, radius 12: black with the
  white Apple logo and white text. This is the only black element in the app.
- A quiet text link, centred: "Email me a sign-in link instead".
- At the bottom, secondary text "New here?" and the text link "Create an
  account".

No image, no second column, no other sign-in services.
```

**W2b, create an account** (select W2):

```
Show the page for a new account. Keep the layout. The secondary text says
"Create your account. It's the same one in the iPhone app." The password field
has no "Forgot password?" link, and below it the small secondary text "At least 8
characters". The primary button says "Create account", the black button "Sign up
with Apple". Remove the link "Email me a sign-in link instead". At the bottom:
"Already have an account?" and the text link "Sign in".
```

**W2c, wrong password** (select W2):

```
Show the page after a failed sign-in. The email stays filled in with
"anna@example.com", the password is empty and has a 2 px accent border. Between
the password input and the primary button is a small box, #EAE6DC, radius 12,
with the text "That email and password don't match. Try again, or get a sign-in
link by email." Keep everything else. No red and no warning icon.
```

**W2d, check your inbox** (select W2):

```
Replace everything below the secondary text with one card: an envelope icon, the
title "Check your inbox", the text "We sent a link to anna@example.com. Open it
in this browser to sign in." and a text link "Use a different email". Keep the
name and the secondary text.
```

W2d is also shown after creating an account ("Open it in this browser to confirm your email.") and after asking for a new password ("If there is an account for anna@example.com, we sent it a link to set a new password.").

**W2e, forgot password** (select W2):

```
Replace everything below the name "Randnotiz" with: a text link "Sign in" with a
back arrow, the serif title "Forgot your password?", the secondary text "Enter
your email and we'll send you a link to set a new one.", the label "Email" with
an input, and the full-width primary button "Send link". No Apple button.
```

**W2f, new password** (select W2e):

```
Show the page that opens from the link in the email. No back link. Serif title
"Set a new password", label "New password", a password input with an eye icon,
the small secondary text "At least 8 characters", and the full-width primary
button "Save and sign in".
```

**W3: Privacy notice**

```
Design the privacy notice of the Randnotiz web app, with the existing design
system. It appears once, before the first entry. No sidebar. One column, 560 px
wide, centred.

- Serif title "Before you start".
- Secondary text "Randnotiz works best when you know where your writing goes."
- One card with three rows, each with a line icon, separated by thin lines:
  1. Cloud icon: "Your entries are stored on our server, so they sync and stay
     safe if you lose your device."
  2. Person icon: "The developer can access stored entries, for example to fix
     problems or improve corrections."
  3. Sparkle icon: "When you save an entry, its text is sent to an AI service to
     check your German."
- Text link "Read the full privacy policy".
- Primary button "I understand" and beside it a quiet text button "Sign out".
```

## 4. Calendar and Trends

**W4: Calendar**

```
Design the Calendar page of the Randnotiz web app, with the existing design
system and sidebar. "Calendar" is selected. Two columns, 1080 px together.

Left column, 520 px:
- Serif title "December 2026" with small previous and next arrow buttons on the
  right.
- A month grid, Monday to Sunday. December 1 is a Tuesday. Cells are 64 px high
  with the day number. Days with an entry have a card background and a small
  accent dot: 2, 3, 5, 8, 9, 11, 12, 15 and 18 to 24. Day 24 is today, with a
  thin accent border. Day 22 is selected, with a light blue tint. Days after the
  24th are in secondary text.
- Below the grid, a leaf icon, "7 days in a row" in semibold and "Keep it going,
  one entry a day." in secondary text.

Right column, 480 px: the entry of the selected day.
- Serif heading "Tuesday, December 22" and "11 words" in secondary text.
- Segmented control "Original", "Corrected" (selected).
- A card with the text "Ich habe lange gearbeitet. Am Abend habe ich meiner
  Mutter geholfen." Only "meiner" is underlined on soft yellow #FCE7A1.
- Title "1 correction" and one margin note as on the Today page: label
  "Kasus", "meine" struck through in grey, arrow, "meiner", then "“helfen” always
  takes the dative."
```

**W4b, empty month** (select W4):

```
Show a month without entries. No day has a dot or is selected. The right column
has only a closed book icon and the sentence "Your first entry is waiting. Even
one sentence counts." in secondary text.
```

**W5: Trends**

```
Design the Trends page of the Randnotiz web app, with the existing design system
and sidebar. "Trends" is selected. It answers one question: do I still make the
same mistakes? Quiet, no dashboard tiles, no big numbers, no percentages with
arrows. Content 1080 px wide.

- Serif title "Trends", and on the right a secondary button "Top categories"
  with a chevron.
- A full-width card "Errors per week": a line chart, 260 px high, 8 weeks from
  Nov 2 to Dec 21, whole numbers 0 to 6 on the left, thin grid lines. Three
  lines with small dots, all slowly going down: "Kasus" #3F6F9C, "Wortstellung"
  #6E8F72, "Rechtschreibung" #B08A4E. Each name stands at the end of its line.
- Below, two cards side by side:
  1. "Recurring this month": three rows with a chevron and thin lines between:
     "Dative after “mit”" / "5 entries · Last seen Dec 24",
     "Verb at the end of a subordinate clause" / "4 entries · Last seen Dec 24",
     "Wrong article for the noun's gender" / "3 entries · Last seen Dec 19".
  2. "Most missed in Practice": three rows with a chevron:
     "warten auf" / "Verbs + accusative" / "Missed 4 of 6",
     "denken an" / "Verbs + accusative" / "Missed 3 of 5",
     "in" / "Two-way prepositions" / "Missed 3 of 7".
- Below, a full-width card "Practice": a line chart, 180 px high, of correct
  answers per week, 0% to 100%, one accent line rising from 60% to 80%.
```

**W5b, one recurring mistake** (select W5):

```
Open the first row of "Recurring this month" in a side panel, 480 px wide, from
the right edge, over the page, which is slightly dimmed. The panel has a close
button, the serif title "Dative after “mit”", and "In 5 entries in the last 30
days" in secondary text. Below are three examples with thin lines between. Each
has a date, the wrong words struck through in grey, an arrow, the right words in
semibold, and a one-line explanation:
"Thursday, December 24": "mit meine Freundin", "mit meiner Freundin".
"Sunday, December 20": "mit das Auto", "mit dem Auto".
"Friday, December 18": "mit mein Bruder", "mit meinem Bruder".
Each explanation: "“mit” always takes the dative."
```

**W5c, not enough entries** (select W5):

```
Show the page for a new user. Replace everything below the title with a small
line-chart icon and the sentence "Trends appear after a few entries. Keep
writing." in secondary text, with generous space around it.
```

## 5. Practice: prepositions

**W6: Practice home**

```
Design the Practice page of the Randnotiz web app, with the existing design
system and sidebar. "Practice" is selected. One column, 840 px wide.

- Header row: serif title "Practice". On the right a small outlined button
  "Level B1" with a chevron.
- Two cards side by side, equal height, whole card clickable, each with a line
  icon in accent and a chevron:
  1. "Prepositions" / "Choose the right preposition and article." / in accent:
     "Mistakes from your journal to practise"
  2. "Write sentences" / "Use your own words from Anki. AI checks what you
     write."
```

**W7: Prepositions**

```
Design the Prepositions page of the Randnotiz web app, with the existing design
system and sidebar. "Practice" is selected. Content 1000 px wide.

- Text link "Practice" with a back arrow, then the serif title "Prepositions".
  On the right an outlined button "Level B1" with a chevron.
- Left, 400 px: a card with the caption "Suggested for you", serif title
  "Two-way prepositions", "in, an, auf, über, unter …" in secondary text, a
  small book icon with "From your journal: 4 entries in 30 days", and the
  primary button "Start round".
- Right, 560 px: title "All topics" and one card with seven rows, thin lines
  between, topic on the left, score in secondary text on the right, chevron:
  "Mixed" / "A bit of everything"
  "Dative prepositions" / "17 of the last 20 correct"
  "Accusative prepositions" / "14 of the last 20 correct"
  "Genitive prepositions" / "New"
  "Verbs + accusative" / "12 of the last 20 correct"
  "Verbs + dative" / "New"
  "Nouns + preposition" / "New"

"Start round" is the only filled button. No rings, stars, trophies or points.
```

**W7b, level** (select W7):

```
Open a dialog, 480 px wide, centred over the dimmed page. Serif title "Your
German level", secondary text "You can change this any time.", then four
selectable rows: "A1" / "First words and simple sentences", "A2" / "Everyday
situations", "B1" / "Talking about experiences and plans", "B2" / "Complex
topics and longer texts". "B1" is selected: 2 px accent border and a check icon.
Below, right aligned: a quiet "Cancel" and the primary button "Save".
```

**W8: Question, step 1**

```
Design the Question page of the Randnotiz web app, with the existing design
system. The learner completes a German sentence in two steps: first the
preposition, then the article. Full page without the sidebar. One column,
720 px wide, centred.

- Top row: a close icon on the left, "3 of 10" in the middle in secondary text.
  Below it a 4 px progress line, 30% filled in accent.
- Small caption "Verbs + accusative".
- Large sentence, 32 px: "Ich warte schon lange ____ ____ Bus." Two separate
  underlined gaps. The first is active: 2 px accent underline, light blue tint.
  The second has a thin grey underline.
- Secondary text "der Bus".
- Generous space, then the label "Choose the preposition" and four equal answer
  buttons in one row, 64 px high, card background, thin border: "auf", "für",
  "über", "um". Each has a small key hint 1, 2, 3, 4 in secondary text in its
  top left corner.

No filled button while the question is open. No timer, hearts, score or red.
```

**W8b, step 2** (select W8):

```
Show step 2. Keep the layout. The first gap contains "auf" in semibold text
#2F3A46 with a thin grey underline, not blue and without an icon. The second gap
is active. The label says "Choose the article" and there are three equal
buttons with the key hints 1 to 3: "den", "dem", "der".
```

**W8c, right** (select W8b):

```
Show the finished question, answered correctly. The sentence is complete, with
"auf den" semibold in accent. Replace the label and the answer buttons with a
card: a check icon and the title "Richtig!", then "warten auf: to wait for" with
"warten auf:" in semibold, then "“warten” goes with “auf” + accusative. der Bus →
den Bus" in secondary text, then a text button with an eye icon "Show sentence
meaning". Below the card, one row: a quiet link with a flag icon "Report a
problem" on the left, and the primary button "Next" on the right with the hint
"Enter" in secondary text beside it.
```

**W8d, a mistake** (select W8c):

```
Show the same question after a mistake: the learner chose "für" instead of
"auf", and "den" was right. Keep the layout. The sentence reads "Ich warte schon
lange für auf den Bus.":
- "für": struck through in red #B3261E, regular weight, no background.
- "auf": semibold, underlined, on soft yellow #FCE7A1. The yellow covers this
  one word only.
- "den": semibold in accent #3F6F9C, no background, no underline.
In the card the title is "Not quite" with a pencil icon. Below it one line:
"für den → auf den", where only the first "für" is struck through in red and the
last "auf den" is semibold. Then the same meaning, explanation and eye button.
No other red, no X icon.
```

**W8e, report a problem** (select W8c):

```
Open a dialog, 520 px wide, centred over the dimmed page. Serif title "Report a
problem". The sentence "Ich warte schon lange auf den Bus." in a small card.
Label "What's wrong?" and four rows with radio buttons: "The answer is wrong",
"More than one answer fits", "The sentence sounds unnatural" (selected),
"Something else". Label "Comment (optional)" and a text field, 96 px high, with
"0 / 500" below it on the right. At the bottom, right aligned: a quiet "Cancel"
and the primary button "Send report". No red.
```

**W9: Round result**

```
Design the Round Result page of the Randnotiz web app, with the existing design
system. Full page without the sidebar. One column, 720 px wide, centred.
Encouraging and quiet, not a score screen.

- Small caption "Verbs + accusative".
- Large serif headline "8 of 10 correct".
- Secondary text "The ones you missed will come back in your next rounds."
- Title "Worth another look" and two cards, each with one sentence and nothing
  else:
  1. "Er denkt oft für an den Sommer." "für" is the wrong word, "an" the
     corrected word, "den" the word the learner got right.
  2. "Wir sprechen über dem das Wetter." "dem" is the wrong word, "das" the
     corrected word, "über" the word the learner got right.
  Wrong word: struck through in red #B3261E. Corrected word: semibold,
  underlined, on soft yellow #FCE7A1, this one word only. Right word: semibold in
  accent, no background.
- One row: primary button "Practise missed questions" and secondary button
  "Done".

No confetti, stars, percentages or rings.
```

**W9b, everything right** (select W9):

```
The headline says "10 of 10 correct", the secondary text "Schön gemacht! Nothing
to repeat this time." Replace "Worth another look" and its cards with a small
leaf icon in accent. The buttons are "Done" (primary) and "Another round".
```

## 6. Practice: sentences, Anki and settings

**W10: Write sentences**

```
Design the "Write sentences" page of the Randnotiz web app, with the existing
design system and sidebar. "Practice" is selected. The learner writes sentences
with words from their own Anki decks. Content 1000 px wide.

- Text link "Practice" with a back arrow, then the serif title "Write
  sentences".
- Left, 400 px: a card with the serif title "Write 5 sentences", "312 words to
  pick from", "3 checks left today" in secondary text, and the primary button
  "Start round".
- Right, 560 px: title "Your decks" and one card with rows: checkbox, deck name,
  number of words in secondary text on the right:
  "Vokabeln" / "184 words" (ticked)
  "Nomen-Verb-Verbindung" / "128 words" (ticked)
  "Redewendung" / "46 words" (not ticked)
  Below the card: "Last synced Dec 23, 20:15" in secondary text and a secondary
  button "Sync from Anki".
```

**W10b, no words yet** (select W10):

```
Show the page before the first sync. Replace both columns with one card, 640 px
wide: serif title "Practise the words you learn in Anki", the text "Write a
sentence with 5 of your words. AI then checks spelling, meaning and how natural
it sounds.", the primary button "Sync from Anki", and in small secondary text
"When you have sentences checked, those words and sentences are sent to an AI
service."
```

**W11: Writing a sentence**

```
Design the page where the learner writes one sentence, for the Randnotiz web
app, with the existing design system. Full page without the sidebar. One column,
720 px wide, centred.

- Top row: a close icon on the left, "2 of 5" in the middle. Below it a 4 px
  progress line, 40% filled in accent.
- Secondary text "Write a sentence with", then the word "die Rücksicht" in large
  serif, then its meaning "consideration, regard" in secondary text.
- A quiet text button with a circular arrow icon "Another word".
- A text area, card background, radius 14, 140 px high, 20 px text, with the
  sentence "Im Zug nehmen viele Leute keine Rücksicht auf andere."
- One row: secondary button "Back" on the left, primary button "Next" on the
  right.
```

**W12: Sentence result**

```
Design the result page for five checked sentences, for the Randnotiz web app,
with the existing design system. Full page without the sidebar. One column,
840 px wide, centred, and it scrolls.

- Large serif headline "4 of 5 sentences are good as they are".
- Secondary text "Words with a mistake come back in a later round."
- A card for each sentence. Show two.
  Card 1: "die Rücksicht" in semibold, the sentence "Im Zug nehmen viele Leute
  keine Rücksicht auf andere.", and a row of three marks with check icons:
  "Spelling", "Meaning", "Natural".
  Card 2: "sich bewerben" in semibold, the sentence "Ich habe mich für eine
  Stelle beworben.", the marks "Spelling" and "Natural" with a check and
  "Meaning" with a pencil icon. Then the label "Corrected" and "Ich habe mich um
  eine Stelle beworben." with "um" underlined on soft yellow #FCE7A1, and the
  explanation "You apply for a job with “sich bewerben um” + accusative."
- Small secondary text "AI can be wrong, especially about what sounds natural."
- Primary button "Done".

Marks differ by icon and word, not only by colour. No red, no grades.
```

**W13: Sync from Anki**

```
Design the "Sync from Anki" page of the Randnotiz web app, with the existing
design system and sidebar. "Practice" is selected. One column, 640 px wide.

- Text link "Write sentences" with a back arrow, then the serif title "Sync from
  Anki".
- Secondary text "Choose the decks you want to practise with. Anki must be open
  on this computer."
- One card with a deck tree: checkbox, name, number of words on the right, thin
  lines between rows, sub-decks indented:
  "Deutsch" (partly ticked) / "358 words"
    "Vokabeln" (ticked) / "184 words"
    "Nomen-Verb-Verbindung" (ticked) / "128 words"
    "Redewendung" (not ticked) / "46 words"
- Primary button "Sync 312 words".
- Small secondary text: "Only the text of these decks is sent. No pictures,
  audio or review history. Each sync replaces the last one."
```

**W13b, Anki not found** (select W13):

```
Replace the deck card and the button with one card: a plug icon, the title
"Can't find Anki", the text "Open Anki on this computer and check that the
AnkiConnect add-on is turned on. This page tries again when you come back." and
a secondary button "Try again". Calm, no red and no warning triangle.
```

**W14: Settings**

```
Design the Settings page of the Randnotiz web app, with the existing design
system and sidebar. "Settings" is selected. One column, 640 px wide. Serif title
"Settings", then groups, each a small title and a card with rows, label on the
left and control on the right:

- "Interface language": a select with "English". Below the card, small: "New
  corrections are explained in this language too."
- "Appearance": a segmented control "System" (selected), "Light", "Dark".
- "Account": "Email" / "anna@example.com". "Password" / text button "Change".
  "Sign in with Apple" / "Not connected" in secondary text and a text button
  "Connect". A row "Sign out". A row "Delete account" in normal text, not red.
- "Privacy": "What is stored" / "Entries and corrections". Below the card,
  small: "Your entries are stored on our server. When you save, the text is sent
  to an AI service for correction."
```

**W14b, change the password** (select W14):

```
Open a dialog, 440 px wide, centred over the dimmed page. Serif title "Change
your password", label "New password", a password input with an eye icon, the small
secondary text "At least 8 characters", and right aligned a quiet "Cancel" and
the primary button "Save".
```

For an account without a password, the row says "Not set" with the button "Set a password", and the dialog has the same title as the button.

**W14c, delete account** (select W14):

```
Open a dialog, 440 px wide, centred over the dimmed page. Title "Delete your
account?", text "This deletes all entries, corrections and your profile. It
can't be undone.", and right aligned a secondary button "Cancel" and an outlined
button "Delete account". No red.
```

## 7. Phone width

For the finished screens W1, W1c, W2, W4, W5, W7, W8, W10 and W14, one at a time:

```
Show this page at phone width, 390 px. Same content, text and design system.
One column with 20 px side margins. The sidebar becomes a tab bar at the bottom
with five items: Today, Calendar, Practice, Trends, Settings. Pages without a
sidebar have no tab bar. Columns that stood side by side go below each other,
the text first and the corrections after it. Main buttons are full width and at
least 48 px high. Hide the keyboard hints.
```

## 8. Dark mode

First make the design system "Randnotiz Web Dark", then run this on each finished screen:

```
Show this page in dark mode. Do not change the layout or text. Background
#1E2630, cards #2A3441, hover #323D4A, borders #3A4552, text #E8E4DA, secondary
text #A9B2BC, accent #7FA7CC with dark text #1E2630 on filled buttons.
Corrected words #F3E6B3 on #4A4126. Struck-through red words #F28B82. Chart
lines #7FA7CC, #9DBFA0, #D6B47E. A "Sign in with Apple" button is white with a
black logo and black text. No pure black elsewhere, no other red.
```

## 9. Checklist for each Stitch output

- [ ] The sidebar is the same on every page: same width, items, order and icons.
- [ ] German text is exactly as written, with umlauts and ß.
- [ ] Headings in Source Serif 4, everything else in Source Sans 3.
- [ ] At most one filled button, apart from the Apple button. None while a question is open.
- [ ] The Apple button is as large as "Sign in", visible without scrolling, and says only "Sign in with Apple" or "Sign up with Apple" ([Apple's rules](https://developer.apple.com/design/human-interface-guidelines/sign-in-with-apple)). The built page uses Apple's own logo file, not the one Stitch draws.
- [ ] Red only for a wrong word in Practice, struck through. Journal mistakes are struck through in grey.
- [ ] Yellow covers only the corrected words.
- [ ] Right and wrong differ by icon and words, not only by colour.
- [ ] No pills, shadows, gradients, illustrations or game elements.
- [ ] Lines of journal text stay under about 75 characters.
- [ ] Everything works with the keyboard, and the focused element is visible.

States without their own prompt (loading, no connection, failed saves) use the texts in section 10 of [practice-screens.md](practice-screens.md) and section 4 of [randnotiz-screens.md](randnotiz-screens.md), and the same quiet style as W1e.
If Stitch returns slightly different colours, `web/` uses the values in `ios/Randnotiz/DesignSystem/Theme.swift`.
