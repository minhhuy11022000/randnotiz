# Randnotiz: Practice Screens (for Google Stitch)

Status: Designed in Stitch and built (`ios/Randnotiz/Features/Practice/`)
Last updated: 2026-12-24
Companion to: [Practice tab spec](plans/2-practice-tab-spec.md) (behaviour and data), [randnotiz-screens.md](randnotiz-screens.md) (all other screens)

Part 1 is for running Stitch. Part 2 is the detail for checking the output and building the screens.

**The screens exist in Stitch already?** Run [stitch-practice-update.md](stitch-practice-update.md) to bring them in line with the app.

**Changed after the first designs (Dylan, 2026-12-24 and 2026-12-25):** a wrong preposition is no longer corrected before the article step, wrong words are struck through in red, only the corrected word is yellow, and a word the learner got right is semibold blue. The prompts below include this. The PNG files for P3b, P3c, P3d and P5 in `docs/design/` show the old look until they are exported again.

**New since 2026-12-31:** the tab opens with a card for each kind of practice, and P1 below is the screen behind "Prepositions". The screens for "Write sentences" use the existing design system and have no Stitch designs yet ([plan](plans/3-sentence-practice.md)).

# Part 1: Stitch

## 1. How to run it

1. Open the Stitch project "Tagebuch" and use the existing design system **Randnotiz Light**, so the new screens match the current ones.
2. Paste one prompt at a time, in the order below. Each prompt makes **one screen**.
3. For the other states of a screen, select the finished screen and paste its follow-up prompts one by one. Each makes one change.
4. If Stitch rebuilds the layout or drops parts, go back to the last good version and send a smaller change. Stitch users report this with long prompts and with several changes at once ([Stitch Prompt Guide](https://discuss.ai.google.dev/t/stitch-prompt-guide/83844)).
5. Check each screen against section 8.
6. Do dark mode last, with **Randnotiz Dark** and the prompt in section 7.

The exports are in `docs/design/` as PNG, light and dark (`-dark`):

| Prompt | File |
|---|---|
| P1 Practice home | `10-practice-home.png` |
| P1b First visit | `11-practice-home-new.png` |
| P2 Level sheet | `12-practice-level.png` |
| P3 Question, step 1 | `13-question-preposition.png` |
| P3b Question, step 2 | `14-question-article.png` |
| P3c Answered correctly | `15-question-correct.png` |
| P3d Answered with a mistake | `16-question-mistake.png` |
| P4 Report sheet | `17-question-report.png` |
| P5 Round result | `18-practice-result.png` |
| P5b Everything correct | `19-practice-result-perfect.png` |

If the design system is missing in Stitch, run the prompt in section 2 of [randnotiz-screens.md](randnotiz-screens.md) first, then add: "Headings in Source Serif 4 SemiBold, all other text in Source Sans 3."

## 2. P1: Practice home

```
Design the Practice home screen for the Randnotiz iOS app, using the existing
design system. Learners start short rounds of German preposition exercises here.
Calm and gentle, like a diary, not like a game or an exam. iPhone, 390 pt wide.

Top to bottom:
- Header row: serif title "Practice" on the left. On the right a small outlined
  rounded-rectangle button "Level B1" with a chevron-down icon.
- Suggested card, surface #F0EDE5, radius 16: small caption "Suggested for you",
  title "Two-way prepositions", secondary line "in, an, auf, über, unter …",
  a line with a small book icon "From your journal: 4 entries in 30 days",
  and a full-width primary button "Start round" in dusty blue #3F6F9C.
- Section title "All topics".
- One surface card with six rows separated by thin lines. Each row: topic name,
  a smaller secondary line, and a chevron on the right:
  1. "Mixed" / "A bit of everything"
  2. "Dative prepositions" / "17 of the last 20 correct"
  3. "Accusative prepositions" / "14 of the last 20 correct"
  4. "Genitive prepositions" / "New"
  5. "Verbs + accusative" / "12 of the last 20 correct"
  6. "Verbs + dative" / "New"
- Tab bar with five items: Today, Calendar, Practice (selected), Trends, Settings.

"Start round" is the only filled button. Scores are plain text: no progress
rings, stars, trophies, points or percentages. No red, no pure white, no pills.
```

**P1b, first visit** (select the P1 screen):

```
Change only the content for a first visit. The button in the header says
"Level A2". In the suggested card, the title is "Dative prepositions", the
secondary line is "mit, bei, zu, von …", and the line with the icon says
"A good place to start". The second row is now "Two-way prepositions". Every
topic row says "New", except "Mixed". The row
"Genitive prepositions" is dimmed, has no chevron and says "From level B1".
```

## 3. P2: Level sheet

```
Design a bottom sheet for the Randnotiz iOS app, using the existing design
system. It opens over the Practice home screen, which is dimmed behind it.
The learner picks a German level.

Top to bottom:
- Grab handle.
- Serif title "Your German level".
- Secondary text "You can change this any time."
- Four selectable rows in rounded rectangles, at least 56 pt high, each with
  the level in semibold and a short description:
  "A1" / "First words and simple sentences"
  "A2" / "Everyday situations"
  "B1" / "Talking about experiences and plans"
  "B2" / "Complex topics and longer texts"
- "A2" is selected: a 2 pt dusty blue #3F6F9C border and a check icon on the
  right. The others have a thin #DCD7CD border and no icon.
- Full-width primary button "Save".

Quiet and roomy. No illustrations, no pills, no pure white.
```

## 4. P3: Question

The most important screen. Get P3 right before the follow-ups, because the sentence and the buttons must stay in the same place through all four states.

**P3, step 1: choose the preposition**

```
Design the Question screen for the Randnotiz iOS app, using the existing design
system. The learner completes a German sentence in two steps: first the
preposition, then the article. This is step 1. iPhone, 390 pt wide, full
screen, no tab bar.

Top to bottom:
- Top row: a close icon (X) on the left, "3 of 10" centred in secondary text.
  Below it a thin 4 pt progress line, 30% filled in dusty blue #3F6F9C.
- Small caption "Verbs + accusative".
- Large sentence in Source Sans 3, 24 pt, left aligned, generous line height:
  "Ich warte schon lange ____ ____ Bus."
  The two gaps are separate underlined blanks. The first is active: 2 pt dusty
  blue underline and a light tint. The second has a thin grey underline.
- Below the sentence, small secondary text "der Bus".
- Empty space.
- In the lower third, in easy reach of the thumb: label "Choose the preposition"
  and a 2 by 2 grid of four equal answer buttons "auf", "für", "über", "um".
  Each is 56 pt high, surface #F0EDE5, thin #DCD7CD border, radius 12,
  18 pt text.

No filled primary button in this state. No timer, no hearts, no score, no red.
```

**P3b, step 2: choose the article** (select P3):

```
Show step 2. Keep the layout exactly as it is. The first gap now contains "auf"
in semibold primary text #2F3A46 with a thin grey underline, no icon and no
blue, because the app does not show yet whether it is right. The second gap is
active: 2 pt dusty blue underline and a light tint. The label above the buttons says "Choose
the article". The four buttons become three equal buttons in one row: "den",
"dem", "der".
```

**P3c, answered correctly** (select P3b):

```
Show the finished question, answered correctly. The sentence is complete: "Ich
warte schon lange auf den Bus." with "auf den" in dusty blue and semibold.
Replace the label and answer buttons with a surface card #F0EDE5, radius 16:
a check icon and the title "Richtig!", then the line "warten auf: to wait for"
with "warten auf:" in semibold, then in secondary text "“warten” goes with
“auf” + accusative. der Bus → den Bus". Under the card, a small secondary text link
with a flag icon: "Report a problem". At the bottom, a full-width primary
button "Next".
```

**P3d, answered with a mistake** (select P3c):

```
Show the same finished question after a mistake: the learner chose "für"
instead of "auf", and "den" was right. Keep the layout. The sentence reads
"Ich warte schon lange für auf den Bus." with three different styles:
- "für": struck through in red #B3261E, regular weight, no background.
- "auf": semibold and underlined on a soft yellow #FCE7A1 background.
- "den": semibold in dusty blue #3F6F9C, no background, no underline.
The yellow covers "auf" only, not "auf den".
In the card, the title is "Not quite" with a pencil icon. Below it, one line:
"für den → auf den". Only the first "für" is struck through in red #B3261E, the
first "den" is regular secondary text, and "auf den" at the end is semibold in
primary text. Then the same meaning line and explanation. Keep the link and the
"Next" button. Friendly and calm. No other red and no X icon.
```

## 5. P4: Report sheet

```
Design a bottom sheet for the Randnotiz iOS app, using the existing design
system. It opens over the Question screen, which is dimmed behind it. The
learner reports a question that seems wrong.

Top to bottom:
- Grab handle, and a "Cancel" text button on the left.
- Serif title "Report a problem".
- The sentence in a small surface card: "Ich warte schon lange auf den Bus."
- Label "What's wrong?" and four single-choice rows with radio icons, at least
  48 pt high: "The answer is wrong", "More than one answer fits",
  "The sentence sounds unnatural" (selected), "Something else".
- Label "Comment (optional)" and a multi-line text field, surface #F0EDE5,
  radius 14, about 96 pt high, containing "“schon lange” sounds odd here."
  A small counter "30 / 500" below it on the right.
- Full-width primary button "Send report".

The selected row uses dusty blue #3F6F9C. No red and no warning icons.
```

## 6. P5: Round result

```
Design the Round Result screen for the Randnotiz iOS app, using the existing
design system. It closes a practice round of 10 questions. Encouraging and
quiet, not a game score screen. iPhone, 390 pt wide, full screen, no tab bar.

Top to bottom:
- Small caption "Verbs + accusative".
- Large serif headline "8 of 10 correct".
- Secondary text "The ones you missed will come back in your next rounds."
- Section title "Worth another look".
- Two surface cards, radius 16. Each has one German sentence and nothing below
  it:
  1. "Er denkt oft für an den Sommer." Here "für" is the wrong word, "an" the
     corrected word and "den" the word the learner got right.
  2. "Wir sprechen über dem das Wetter." Here "dem" is the wrong word, "das" the
     corrected word and "über" the word the learner got right.
  Wrong word: struck through in red #B3261E, regular weight, no background.
  Corrected word: semibold and underlined on soft yellow #FCE7A1. The yellow
  covers this one word only. Word the learner got right: semibold in dusty blue
  #3F6F9C, no background, no underline.
- Fixed at the bottom: a full-width primary button "Practise missed questions",
  and below it a secondary button "Done" with surface fill.

No confetti, stars, trophies, percentages or rings. No other red.
```

**P5b, everything correct** (select P5):

```
Show the result when everything was right. The headline says "10 of 10 correct".
The secondary text says "Schön gemacht! Nothing to repeat this time." Replace
the section "Worth another look" and its cards with a small, simple leaf icon in
dusty blue, centred with generous space around it. The primary button says
"Done". Below it is a secondary button "Another round".
```

## 7. Dark mode

For each finished screen, with the design system **Randnotiz Dark**:

```
Show this screen in dark mode with the Randnotiz Dark design system. Do not
change the layout or text. Background #1E2630, cards #2A3441, borders #3A4552,
primary text #E8E4DA, secondary text #A9B2BC, accent #7FA7CC with dark text
#1E2630 on filled buttons. Highlight #4A4126 with #F3E6B3 text. Words struck
through in red become #F28B82, blue words #7FA7CC. Desaturated, no pure black,
no other red.
```

## 8. Checklist for each Stitch output

The general checklist in section 5 of [randnotiz-screens.md](randnotiz-screens.md) applies too.

- [ ] German text is exactly as written in the prompt, with umlauts and ß.
- [ ] The sentence and "der Bus" stay in the same place in P3, P3b, P3c and P3d.
- [ ] Right and wrong differ by icon and words, not only by colour.
- [ ] After a mistake, only the corrected word is soft yellow. A word the learner got right is semibold blue. Red is only for the learner's wrong words, always struck through.
- [ ] At most one filled button per screen. None while a question is open.
- [ ] No game elements: points, hearts, stars, confetti, timers.
- [ ] The tab bar shows five items on P1, and is hidden during a round.
- [ ] Answer buttons are at least 56 pt high and equal in size.

# Part 2: Screen details

## 9. Flow

```
Practice tab
├─ first visit: level sheet (P2) ─┐
└─ Practice home (P1) ◄───────────┘
     ├─ "Level B1" ► level sheet (P2)
     └─ "Start round" or a topic row
          ► Question: preposition (P3) ► article (P3b) ► finished (P3c, P3d)
               ├─ "Report a problem" ► report sheet (P4)
               ├─ "Next" ► next question
               ├─ X ► Practice home, without a confirmation
               └─ after the last question ► Round result (P5)
                    ├─ "Practise missed questions" ► a round with only those
                    ├─ "Another round" ► a new round, same topic
                    └─ "Done" ► Practice home
```

The round opens full screen over the tab bar.

## 10. States

### Practice home

| State | What is shown |
|---|---|
| First visit | The level sheet opens by itself. If it is closed without saving, the level is A2. |
| Suggestion from the journal | "From your journal: 4 entries in 30 days" (1: "1 entry in 30 days") |
| Suggestion from practice results | "You found this one tricky" |
| No data yet | "A good place to start" |
| Topic above the learner's level | Dimmed row, "From level B1", cannot be tapped |
| Loading | A quiet progress indicator. After the first load, old content stays while it refreshes. |
| No network | Cloud icon, "Couldn't load your practice. Check your connection and try again.", button "Try again" |

The suggested topic is not repeated in "All topics".

### Question

| State | What happens |
|---|---|
| Loading a round | "Start round" shows a small progress indicator. The screen opens when the questions are there. |
| Step 1 open | First gap active, four buttons |
| Step 1 answered | The gap shows the chosen preposition in the normal text colour, right or wrong, with no icon. Then step 2. |
| Step 2 open | Second gap active, three buttons |
| Finished, both right | P3c |
| Finished, a mistake | In the sentence, the wrong word is struck through in red and the right one follows in soft yellow: "Ich warte schon lange ~~für~~ auf den Bus." A word that was right is semibold in `accent`, as in a right answer: "zahlt **außer** ~~das~~ dem Gehalt". With a contraction the whole answer is corrected: "~~in dem~~" shows as "~~im~~ am". The card shows "~~für~~ den → auf den" and the explanation. |
| Meaning | After right and wrong answers, the card first says what the whole phrase means, with the phrase in semibold: "**aus etwas stammen:** to come from something". The rule follows below it. |
| Sentence meaning | The last line of the card is a button in `accent` with an eye icon: "Show sentence meaning". A tap replaces that text with the whole sentence in the interface language, and the eye is crossed out. Another tap hides it. The space for the sentence, also for two lines, is kept from the start, so the card does not change size. The new text fades in and the old one goes at once. Hidden again on every new question. Not there with the German interface. |
| Contraction | The sentence shows "am Ausflug". The card adds "an + dem = am". |
| Reported | The link becomes "Reported. Thank you!" with a check and cannot be tapped again. |
| Last question | The button says "See result" instead of "Next" |
| No questions available | "No new questions here right now. Try another topic." and a button "Back" |

A tap counts at once. Buttons ignore further taps until the next step has appeared. The change takes about 0.2 seconds, or none with Reduce Motion on.

### Report sheet

| State | What happens |
|---|---|
| Opened | No reason selected, "Send report" disabled |
| "Something else" | The label becomes "Comment", and the button stays disabled until there is text |
| Sending | Progress indicator in the button, fields locked |
| Sent | The sheet closes and the link shows "Reported. Thank you!" |
| Failed | The sheet stays open with everything filled in: "Couldn't send. Try again." |

### Round result

| State | What is shown |
|---|---|
| Some missed | P5. The list shows every missed question and scrolls. |
| All right | P5b |
| Questions reported | An extra line, "1 reported question isn't counted", and a smaller total |
| Every question reported | Headline "Round finished", no score |
| Answers not sent yet | "Your answers are saved on this device and will sync later." |

## 11. Components and tokens

Use the names in `Theme.swift`. No new colours or fonts are needed.

| Element | Token or component |
|---|---|
| Cards | `SurfaceCard` |
| Filled and secondary buttons | `.randnotizPrimary`, `.randnotizSecondary` |
| Sentence | `Fonts.sans(24, relativeTo: .title2)`, `primaryText` |
| Noun hint, scores, captions | `Fonts.meta`, `secondaryText` |
| Answer button (new) | 56 pt high, `surface`, `border`, `Radius.button`, `Fonts.sans(18, .medium)` |
| Active gap (new) | 2 pt `accent` underline, `accent` at 10% behind it |
| Right answer | `accent` text and a check icon |
| Learner's wrong words | `mistake`, struck through |
| Right words after a mistake | `highlight` with `onHighlight` text, underlined |
| Empty and error messages | `GentleMessage` |

If Stitch returns slightly different values, `Theme.swift` wins.

## 12. Accessibility

- VoiceOver reads an open gap as "blank" ("Lücke"): "Ich warte schon lange, blank, blank, Bus." German text is marked as German so it is pronounced correctly.
- After both steps, VoiceOver announces the result, for example "Correct" or "Not quite. auf den fits here."
- At accessibility text sizes the answer buttons go into one column and the screen scrolls. "Next" stays visible.
- Everything fits on an iPhone SE (375 × 667) at the default text size without scrolling, except the result list.

## 13. Text

The interface exists in English, German (informal "du") and Vietnamese ("bạn"). The Vietnamese texts are in `Localizable.xcstrings`. Exercise sentences are always German.

| English | German |
|---|---|
| Practice | Üben |
| Level B1 | Niveau B1 |
| Suggested for you | Für dich vorgeschlagen |
| From your journal: 4 entries in 30 days | Aus deinem Tagebuch: 4 Einträge in 30 Tagen |
| You found this one tricky | Das war für dich nicht so leicht |
| A good place to start | Ein guter Anfang |
| Start round | Runde starten |
| All topics | Alle Themen |
| Mixed / A bit of everything | Gemischt / Von allem etwas |
| Dative prepositions | Präpositionen mit Dativ |
| Accusative prepositions | Präpositionen mit Akkusativ |
| Two-way prepositions | Wechselpräpositionen |
| Genitive prepositions | Präpositionen mit Genitiv |
| Verbs + accusative | Verben + Akkusativ |
| Verbs + dative | Verben + Dativ |
| Nouns + preposition | Nomen + Präposition |
| 17 of the last 20 correct | 17 der letzten 20 richtig |
| New | Neu |
| From level B1 | Ab Niveau B1 |
| Your German level | Dein Deutschniveau |
| You can change this any time. | Du kannst das jederzeit ändern. |
| First words and simple sentences | Erste Wörter und einfache Sätze |
| Everyday situations | Alltagssituationen |
| Talking about experiences and plans | Über Erfahrungen und Pläne sprechen |
| Complex topics and longer texts | Komplexe Themen und längere Texte |
| Save | Speichern |
| 3 of 10 | 3 von 10 |
| Choose the preposition | Wähle die Präposition |
| Choose the article | Wähle den Artikel |
| Richtig! | Richtig! |
| Not quite | Nicht ganz |
| Next / See result | Weiter / Ergebnis ansehen |
| Show sentence meaning / Hide sentence meaning (VoiceOver only) | (not shown in German) |
| Report a problem | Problem melden |
| Reported. Thank you! | Gemeldet. Danke! |
| What's wrong? | Was stimmt nicht? |
| The answer is wrong | Die Lösung ist falsch |
| More than one answer fits | Mehrere Antworten passen |
| The sentence sounds unnatural | Der Satz klingt unnatürlich |
| Something else | Etwas anderes |
| Comment (optional) | Kommentar (optional) |
| Send report | Meldung senden |
| Couldn't send. Try again. | Senden hat nicht geklappt. Versuch es noch einmal. |
| 8 of 10 correct | 8 von 10 richtig |
| The ones you missed will come back in your next rounds. | Was noch nicht saß, kommt in den nächsten Runden wieder. |
| Worth another look | Schau dir das noch einmal an |
| Practise missed questions | Fehler noch einmal üben |
| Another round | Noch eine Runde |
| Done | Fertig |
| Schön gemacht! Nothing to repeat this time. | Schön gemacht! Diesmal gibt es nichts zu wiederholen. |
| 1 reported question isn't counted | 1 gemeldete Frage zählt nicht mit |
| Round finished | Runde beendet |
| Your answers are saved on this device and will sync later. | Deine Antworten sind auf diesem Gerät gespeichert und werden später übertragen. |
| Couldn't save. Try again. | Speichern hat nicht geklappt. Versuch es noch einmal. |
| No connection / Nothing new here | Keine Verbindung / Gerade nichts Neues |
| Couldn't load your practice. Check your connection and try again. | Deine Übungen konnten nicht geladen werden. Prüfe deine Verbindung und versuch es noch einmal. |
| No new questions here right now. Try another topic. | Hier gibt es gerade keine neuen Fragen. Probier ein anderes Thema. |
| Try again / Back / Cancel | Erneut versuchen / Zurück / Abbrechen |
