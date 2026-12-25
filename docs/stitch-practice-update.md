# Stitch update: how Practice shows right and wrong words

Status: ready to run (2026-12-25). Matches the app since commit `cd15c63`.

This brings the existing Practice screens in the Stitch project **Tagebuch** in line with the app. Run it from top to bottom. The full prompts in [practice-screens.md](practice-screens.md) already describe the new look, so use those only to make a screen from scratch.

## The rule

| Word | Look | Light | Dark |
|---|---|---|---|
| Wrong word the learner chose | Struck through, regular weight, no background | #B3261E | #F28B82 |
| Right word that replaces it | Semibold, underlined, on yellow, directly after the wrong word | #2F3A46 on #FCE7A1 | #F3E6B3 on #4A4126 |
| Word the learner got right | Semibold, dusty blue, no background, no underline | #3F6F9C | #7FA7CC |
| Rest of the sentence | Regular | #2F3A46 | #E8E4DA |

## How to run it

**By hand:** open each screen named below, select it, paste its prompt, and check the result before the next one. Steps 1 and 2 are for the design systems.

**With a local agent or tool connected to Stitch:** give it this file and say:

```
Follow docs/stitch-practice-update.md from top to bottom in the Stitch project
"Tagebuch". Edit the existing screens, do not create new layouts. Send each
prompt exactly as written, one per edit. After each one, compare the screen with
its "Check" line. If it does not match, send the repair prompt once. If it still
does not match, stop and tell me. Do not use the PNG files in docs/design/ as a
reference for these screens: they show the old look.
```

**Why Stitch can keep making the old look:** the first design system and the first prompts said "no red", and the first P5 prompt asked for yellow over the whole answer plus a second line. So do steps 1 and 2 first, and do not paste an old prompt again. If a screen has several versions, edit the newest one and delete the old one yourself when you are happy.

## Step 1. Design system Randnotiz Light

Skip this if it already has a `mistake` colour and the rule below.

```
Update the design system "Randnotiz Light". Add one colour named "mistake",
#B3261E. Keep all other colours, fonts, spacing and corner radii as they are.

Replace any rule that forbids red with this one: in Practice, a wrong word the
learner chose is struck through in mistake #B3261E. The right word that replaces
it follows directly after it, semibold and underlined in #2F3A46 on soft yellow
#FCE7A1. A word the learner got right is semibold in dusty blue #3F6F9C, with no
background and no underline. Use mistake for nothing else: no buttons, icons,
borders or backgrounds.
```

## Step 2. Design system Randnotiz Dark

```
Update the design system "Randnotiz Dark". Add one colour named "mistake",
#F28B82. Keep all other colours, fonts, spacing and corner radii as they are.

Replace any rule that forbids red with this one: in Practice, a wrong word the
learner chose is struck through in mistake #F28B82. The right word that replaces
it follows directly after it, semibold and underlined in #F3E6B3 on #4A4126. A
word the learner got right is semibold in #7FA7CC, with no background and no
underline. Use mistake for nothing else: no buttons, icons, borders or
backgrounds.
```

## Step 3. Round result, light

Screen P5, "8 of 10 correct" (`18-practice-result.png`).

```
Change only the two cards under "Worth another look". Keep everything else on
the screen exactly as it is. Each card contains one sentence and nothing below
it. Delete the smaller second line with the arrow.

Card 1 reads: Er denkt oft für an den Sommer.
- "für": struck through, #B3261E, regular weight, no background.
- "an": semibold, underlined, #2F3A46 on a soft yellow #FCE7A1 background.
- "den": semibold, dusty blue #3F6F9C, no background, no underline.
- All other words: regular, #2F3A46.

Card 2 reads: Wir sprechen über dem das Wetter.
- "über": semibold, dusty blue #3F6F9C, no background, no underline.
- "dem": struck through, #B3261E, regular weight, no background.
- "das": semibold, underlined, #2F3A46 on a soft yellow #FCE7A1 background.
- All other words: regular, #2F3A46.

The yellow covers one word only, never the pair.
```

**Check:** "den" and "über" are blue, only "an" and "das" are yellow, only "für" and "dem" are red, and there is no second line.

## Step 4. Round result, dark

The dark version of the same screen (`18-practice-result-dark.png`).

```
Change only the two cards under "Worth another look". Keep everything else on
the screen exactly as it is. Each card contains one sentence and nothing below
it. Delete the smaller second line with the arrow.

Card 1 reads: Er denkt oft für an den Sommer.
- "für": struck through, #F28B82, regular weight, no background.
- "an": semibold, underlined, #F3E6B3 on a #4A4126 background.
- "den": semibold, #7FA7CC, no background, no underline.
- All other words: regular, #E8E4DA.

Card 2 reads: Wir sprechen über dem das Wetter.
- "über": semibold, #7FA7CC, no background, no underline.
- "dem": struck through, #F28B82, regular weight, no background.
- "das": semibold, underlined, #F3E6B3 on a #4A4126 background.
- All other words: regular, #E8E4DA.

The highlight covers one word only, never the pair.
```

**Check:** as in step 3, in the dark colours.

## Step 5. Question with a mistake, light

Screen P3d, "Not quite" (`16-question-mistake.png`).

```
Change only the sentence and the text inside the "Not quite" card. Keep
everything else on the screen exactly as it is.

The sentence reads: Ich warte schon lange für auf den Bus.
- "für": struck through, #B3261E, regular weight, no background.
- "auf": semibold, underlined, #2F3A46 on a soft yellow #FCE7A1 background.
- "den": semibold, dusty blue #3F6F9C, no background, no underline.
- All other words: regular, #2F3A46.
The yellow covers "auf" only, not "auf den".

The card contains, top to bottom:
1. The pencil icon and the title "Not quite", unchanged.
2. One line: für den → auf den. Only the first "für" is struck through, in
   #B3261E. The first "den" is regular, #5B6670, not struck through. The final
   "auf den" is semibold, #2F3A46, with no background.
3. One line: warten auf: to wait for. "warten auf:" is semibold, the rest is
   regular, all #2F3A46.
4. The text "“warten” goes with “auf” + accusative. der Bus → den Bus" in
   #5B6670.
```

**Check:** in the sentence, "für" is red, "auf" yellow and "den" blue. In the card, only "für" is struck through, and the meaning stands above the rule.

## Step 6. Question with a mistake, dark

The dark version of the same screen (`16-question-mistake-dark.png`).

```
Change only the sentence and the text inside the "Not quite" card. Keep
everything else on the screen exactly as it is.

The sentence reads: Ich warte schon lange für auf den Bus.
- "für": struck through, #F28B82, regular weight, no background.
- "auf": semibold, underlined, #F3E6B3 on a #4A4126 background.
- "den": semibold, #7FA7CC, no background, no underline.
- All other words: regular, #E8E4DA.
The highlight covers "auf" only, not "auf den".

The card contains, top to bottom:
1. The pencil icon and the title "Not quite", unchanged.
2. One line: für den → auf den. Only the first "für" is struck through, in
   #F28B82. The first "den" is regular, #A9B2BC, not struck through. The final
   "auf den" is semibold, #E8E4DA, with no background.
3. One line: warten auf: to wait for. "warten auf:" is semibold, the rest is
   regular, all #E8E4DA.
4. The text "“warten” goes with “auf” + accusative. der Bus → den Bus" in
   #A9B2BC.
```

**Check:** as in step 5, in the dark colours.

## Step 7. Two smaller differences, light and dark

These screens also changed in the app. Send each prompt to the light and the dark version. It names no colours that differ between them.

**P3b, "Choose the article"** (`14-question-article.png`, `14-question-article-dark.png`): the app no longer shows after the first word whether it was right.

```
Change only the word "auf" in the sentence. Remove the check icon next to it.
Show "auf" semibold in the primary text colour, not blue, with a thin 1 pt line
in the secondary text colour under it. Keep everything else exactly as it is.
```

**P3c, "Richtig!"** (`15-question-correct.png`, `15-question-correct-dark.png`): the card also says what the phrase means.

```
Change only the "Richtig!" card. Add one line between the title and the
explanation: "warten auf: to wait for", in the primary text colour, with
"warten auf:" in semibold. Keep everything else exactly as it is.
```

## Step 8. "Show sentence meaning", light and dark

P3c and P3d (`15-question-correct`, `16-…`) get a button at the bottom of the card. Send this to the light and the dark version of both.

```
Change only the card under the sentence. Add one text button as its last line,
left aligned: a small eye icon and "Show sentence meaning", 14 pt medium, in the
accent blue of the design system, no background, no border. Do not show a
translation. Keep everything else exactly as it is.
```

The other screens stay as they are.

## If Stitch goes back to the old look

Repair prompt for steps 3 to 6. Send it to the screen that is wrong, then send that step's prompt again if needed.

```
The highlight is wrong. It must cover only the one corrected word, directly
after the struck-through red word. The word the learner got right must have no
background and no underline: show it semibold in the accent blue of the design
system. Change nothing else.
```

If that does not help, go back to the last good version of the screen and send the step's prompt there.

## After the update

Export the changed screens as PNG over the files of the same name in `docs/design/`: `14-`, `15-`, `16-` and `18-`, each light and dark (eight files).
