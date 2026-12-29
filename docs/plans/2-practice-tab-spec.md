# Randnotiz: Practice Tab Spec (Präpositionen)

Status: Steps 1 to 5 of section 10 are built. AI questions come next.
Last updated: 2026-12-24
Companion to: [practice-screens.md](../practice-screens.md) (design and Stitch prompts), [1-randnotiz-development-plan.md](1-randnotiz-development-plan.md)

## 1. What and why

A new Practice tab where a learner drills German prepositions in short rounds of 10 questions. The journal already shows which preposition mistakes a learner makes. Practice gives them a place to work on those mistakes.

### 1.1 Decided by Dylan (2026-12-24)

| Topic | Decision |
|---|---|
| Content | Three kinds: preposition + case (*mit* + dative, two-way prepositions), verb + preposition (*warten auf*) and, added later the same day, noun + preposition (*Mitleid mit*). The learner picks a topic. |
| Exercise | Pick the preposition, then pick the article in the right case (*auf* + *den*). |
| Questions | A prewritten bank, plus AI questions that keep growing it. Generated questions are stored and reused in later rounds. |
| Priority | Topics the learner gets wrong in the journal come first. |
| Levels | A1 to B2 for now. |
| Checking AI questions | No manual approval. AI checks them. |
| Results | Saved, so missed questions come back in later rounds. No history screen for replaying old rounds. |
| Faulty questions | The learner can report a question and add a comment. |

### 1.2 Calls made in this spec

These were not discussed in detail. Change any of them before the build starts.

1. A round has 10 questions.
2. Tapping an option answers at once. There is no separate "Check" button.
3. A wrong preposition stays in the sentence without comment, and the learner still answers the article. Right and wrong show only once both words are chosen (Dylan, 2026-12-24).
4. The noun's gender is always shown (*der Bus*). This tab trains prepositions and case, not gender.
5. Explanations come from fixed templates, not from AI, so an explanation cannot contradict the answer.
6. Starting a round needs a network connection. A round that has started keeps working without one.
7. Practice does not count towards the writing streak.
8. All users share one question bank. Journal text is never sent to the question generator or copied into the bank.

### 1.3 Textbooks

*Menschen*, *Schritte*, *Studio 21*, *Aspekte neu* and preposition workbooks are copyrighted. They may be used as a guide to which prepositions, verbs and themes belong to a level. **Do not copy their sentences, exercises or reading texts** into the bank, the prompts or the repo. Every sentence is newly written.

### 1.4 Not in this version

- Typing the answer, listening or speaking exercises
- C1, and adjective + preposition (*stolz auf*)
- Da- and wo-compounds (*darauf*, *worauf*), pronouns after a preposition (*auf ihn*)
- Round history, a practice streak, reminders to practise
- An admin screen for reports (Supabase Studio is enough)
- Other grammar topics. The tab is named Practice so they can be added later.

**It has failed if** learners meet wrong or ambiguous questions often enough to stop trusting it, or if it feels like an exam.

## 2. Approaches considered

| Approach | For | Against |
|---|---|---|
| A. Bank bundled in the app | Works offline, simplest | Growing or fixing the bank needs an app release |
| B. AI writes each round live | Never runs out | Slow start, cost on every round, unchecked questions reach the learner |
| **C. Bank on the server, AI refills it in the background** | Rounds start fast, each AI question is paid for once, a faulty question can be removed for everyone | Needs a network connection to start a round |

C follows from Dylan's answers: a stored bank that AI expands. The learner never waits for AI.

## 3. Content

### 3.1 Topics

| Topic id | Name (EN / DE) | From | Journal rules that point to it |
|---|---|---|---|
| `case_dative` | Dative prepositions / Präpositionen mit Dativ | A1 | `kasus.dativ.mit`, `kasus.dativ.praeposition` |
| `case_accusative` | Accusative prepositions / Präpositionen mit Akkusativ | A1 | `kasus.akkusativ.praeposition` |
| `case_two_way` | Two-way prepositions / Wechselpräpositionen | A1 | `kasus.wechselpraeposition` |
| `case_genitive` | Genitive prepositions / Präpositionen mit Genitiv | B1 | `kasus.genitiv` (this rule also covers possession, so it is a weaker signal) |
| `verb_accusative` | Verbs with preposition + accusative / Verben mit Präposition + Akkusativ | A2 | `verbprep.praeposition`, `verbprep.kasus` |
| `verb_dative` | Verbs with preposition + dative / Verben mit Präposition + Dativ | A2 | `verbprep.praeposition`, `verbprep.kasus` |
| `noun_preposition` | Nouns + preposition / Nomen + Präposition | B1 | none: the journal has no rule for them |

**Mixed** is one more choice that draws from every topic open at the learner's level. It is not stored as a topic.

The journal rules for verbs do not say which case was involved, so they count for both verb topics.

The noun topic holds both cases, because it is small. The case belongs to each noun in the syllabus. Without a journal rule it is never suggested because of journal mistakes, only by score or as a starting point.

### 3.2 Syllabus

New items per level. A level includes everything from the levels below it. The placement is a proposal and has not been checked page by page against the textbooks.

| Topic | A1 | A2 | B1 | B2 |
|---|---|---|---|---|
| `case_dative` | mit, bei, zu, von, aus, nach, seit | ab, gegenüber | außer | laut |
| `case_accusative` | für, ohne, durch, um | gegen | same items, harder sentences | same items, harder sentences |
| `case_two_way` | in, an, auf (place) | all nine: in, an, auf, über, unter, vor, hinter, neben, zwischen (place and direction), plus time (vor, in, an) | same items, harder sentences | same items, harder sentences |
| `case_genitive` | – | – | wegen, während, trotz, statt | aufgrund, innerhalb, außerhalb, anhand, mithilfe |
| `verb_accusative` | – | warten auf, denken an, sich freuen auf, sich freuen über, sich interessieren für, sich kümmern um, sprechen über, sich ärgern über, danken für, aufpassen auf, ausgeben für, sich bedanken für, sich entschuldigen für, sich informieren über, lachen über, hoffen auf, diskutieren über, reden über, erzählen über | sich erinnern an, sich gewöhnen an, achten auf, antworten auf, bitten um, sich beschweren über, sich bewerben um, sich entscheiden für, sich verlieben in, glauben an, sich konzentrieren auf, sich vorbereiten auf, nachdenken über, berichten über, sich streiten über, sich streiten um, sich unterhalten über, sich anpassen an, sich begeistern für, sich beklagen über, sich einigen auf, einziehen in, sich engagieren für, sich entscheiden gegen, halten für, sich halten an, investieren in, kämpfen für, kämpfen gegen, schimpfen über, sorgen für, sich sorgen um, sich wenden an, ankommen auf, sich bewerben auf | verzichten auf, sich verlassen auf, reagieren auf, hinweisen auf, sich beziehen auf, sich auswirken auf, verfügen über, sich einsetzen für, sich handeln um, eingehen auf, einwirken auf, sich spezialisieren auf, sich einstellen auf, sich einmischen in |
| `verb_dative` | – | sprechen mit, telefonieren mit, sich treffen mit, anfangen mit, träumen von, erzählen von, fragen nach, einladen zu, helfen bei, anrufen bei, arbeiten bei, aufhören mit, beginnen mit, sich bedanken bei, sich entschuldigen bei, sich unterhalten mit, sich verabreden mit, sich verstehen mit, sich streiten mit, passen zu, hören von, bestellen bei, sich wünschen von, zurückkommen von | teilnehmen an, gehören zu, gratulieren zu, sich verabschieden von, sich beschäftigen mit, abhängen von, bestehen aus, sich fürchten vor, leiden unter, schmecken nach, klingen nach, vorbeikommen bei, sprechen von, erhalten von, sich melden bei, sich trennen von, vergleichen mit, sich abmelden von, abraten von, ändern an, arbeiten an, sich auskennen mit, sich austauschen mit, berichten von, sich beklagen bei, sich beschweren bei, sich bewerben bei, sich erkundigen bei, nachfragen bei, diskutieren mit, sich erholen von, erkennen an, erwarten von, handeln von, halten von, klarkommen mit, leiden an, liegen an, motivieren zu, raten zu, schimpfen mit, speichern auf, sich befinden in, überreden zu, umgehen mit, unterbrechen bei, unterstützen bei, verbinden mit, verlangen von, sich verstecken vor, weglaufen vor, sich beteiligen an, vorhaben mit, retten vor | zweifeln an, warnen vor, sich erkundigen nach, beitragen zu, führen zu, ausgehen von, sich unterscheiden von, überzeugen von, abhalten von, sich befassen mit, bringen zu, sich entschließen zu, erziehen zu, experimentieren mit, handeln mit, neigen zu, sich orientieren an, sich richten nach, sterben an, streben nach, vorkommen bei, vortragen vor, zählen zu, zusammenhängen mit, sich zwingen zu |
| `noun_preposition` | – | – | Angst vor (Dat.), Mitleid mit (Dat.), Rücksicht auf (Akk.), Schwierigkeiten mit (Dat.), Fortschritte bei (Dat.), Sorgen um (Akk.), Freude über (Akk.), Vertrag mit (Dat.), Termin bei (Dat.), Verantwortung für (Akk.), Vortrag über (Akk.), Kontakt zu (Dat.), Entscheidung für (Akk.), Entscheidung gegen (Akk.) | Bedarf an (Dat.), Scheu vor (Dat.), Ansprüche an (Akk.), Auseinandersetzung mit (Dat.), Bedeutung für (Akk.), Druck auf (Akk.), Streitigkeiten um (Akk.), Spur von (Dat.), Beweis für (Akk.), Belastung für (Akk.), Wert auf (Akk.), Preis für (Akk.) |

Left out on purpose: *bis* (rarely takes an article), *entlang* and *zufolge* (both usually follow the noun).

The syllabus lives in `backend/practice/syllabus-v1.json`: topics, levels, prepositions with their case and a short gloss in English, German and Vietnamese, the verb list, and the noun list with the case of each noun. The app bundles an identical copy for topic names and explanations, as it does with `taxonomy-v1.json`. A test fails when the copies differ.

### 3.3 Shape of a question

A sentence with two adjacent gaps, followed directly by the noun:

```
Ich warte schon lange {prep} {det} Bus.
```

Rules for every question:

- The two gaps and the noun stand next to each other. No adjective in between.
- The gaps are never at the start of the sentence, so capital letters give nothing away.
- No relative clause on that noun, so contractions are always safe.
- One sentence, or two short ones when context is needed. At most 14 words at A1 and A2, 20 at B1 and B2.
- No real people, brands, politics, violence or other sensitive themes.
- **Exactly one offered preposition fits.** "Fits" means a native speaker would say the sentence in an ordinary situation, with any article.
- **Exactly one offered article fits** once the right preposition is in place.

The one-preposition rule is the easiest to break. *Das Geschenk ist ___ ___ Lehrerin* may not offer both *für* and *von*, because both work.

Two prepositions double as conjunctions, which can make a second article right. *statt* is only used with nouns that show the genitive (*statt des Aufzugs*). *außer* is only used in the sense of "besides" (*außer dem Gehalt auch einen Bonus*).

**Step 1** offers four prepositions: the answer and three wrong ones.

**Step 2** offers three article forms, worked out by code and never by AI: the noun's own nominative, accusative and dative forms, filled up to three from the rest of the same article's forms. For `case_genitive` the dative form is left out, because many speakers do use the dative after *wegen* and *trotz*. Articles are *der*, *ein*, *mein*, *dein*, *sein*, *ihr* and *unser*.

**Contractions.** The learner picks *an* + *dem*. The finished sentence then shows *am*, with the note "an + dem = am". Contracted forms, with a definite article only: am, ans, beim, im, ins, vom, zum, zur.

### 3.4 Examples

| Topic, level | Sentence | Step 1 | Step 2 | Noun |
|---|---|---|---|---|
| `case_dative`, A1 | Ich fahre **mit dem** Bus zur Arbeit. | mit, aus, von, für | dem, den, der | der Bus |
| `case_accusative`, A1 | Das Geschenk ist **für die** Lehrerin. | für, um, durch, aus | die, der, den | die Lehrerin |
| `case_two_way`, A2 | Ich hänge das Bild **an die** Wand. | an, in, zwischen, mit | die, der, den | die Wand |
| `case_genitive`, B1 | Ich kann heute **wegen der** Grippe nicht arbeiten. | wegen, trotz, statt, innerhalb | der, die, den | die Grippe |
| `verb_accusative`, A2 | Ich warte schon lange **auf den** Bus. | auf, für, über, um | den, dem, der | der Bus |
| `verb_dative`, B1 | Viele Schüler nehmen **an dem** Ausflug teil. (shown as *am*) | an, auf, für, über | dem, den, der | der Ausflug |

### 3.5 Explanations

Built in the app from the question's stored facts, in the interface language.

| Situation | English | German |
|---|---|---|
| Fixed case | "mit" takes the dative. der Bus → dem Bus | „mit“ steht mit Dativ. der Bus → dem Bus |
| Two-way, direction | Wohin? Movement towards a place takes the accusative. die Wand → die Wand | Wohin? Bei einer Richtung steht der Akkusativ. die Wand → die Wand |
| Two-way, place | Wo? A fixed place takes the dative. die Wand → der Wand | Wo? Bei einem Ort steht der Dativ. die Wand → der Wand |
| Two-way, time | Wann? With a time, "vor" takes the dative. | Wann? Bei der Zeit steht „vor“ mit Dativ. |
| Verb | "warten" goes with "auf" + accusative. der Bus → den Bus | „warten“ steht mit „auf“ + Akkusativ. der Bus → den Bus |

- **Meaning.** After right and wrong answers alike, the card first says what the whole phrase means: "aus etwas stammen: to come from something", "warten auf: to wait for" (Dylan, 2026-12-24). It uses the interface language; in German it says the same in other words.
  - Verbs and nouns: `gloss` in `syllabus-v1.json`.
  - Case topics: each question has its own phrase in the columns `phrase`, `phrase_en`, `phrase_de` and `phrase_vi`. The source is `backend/practice/meanings-v1.txt`. `backend/scripts/build_practice_meanings.ts` turns it into migrations `0012_practice_meanings.sql` and `0013_practice_meanings_vi.sql`.
  - A case question without a phrase shows the gloss of its preposition: "mit: with, by (transport)".
  - Claude wrote the meanings. No German or Vietnamese speaker has read them yet.
- **Sentence meaning.** At the bottom of the card, after right and wrong answers alike, "Show sentence meaning" shows the whole sentence in English or Vietnamese, whichever the interface uses. It is hidden until the learner taps, and again on every new question (Dylan, 2026-12-25). The meaning takes the place of the button's text, and its space is kept from the start, so the card does not change size (Dylan, 2026-12-29). With the German interface there is no button.
  - The columns are `sentence_en` and `sentence_vi`. The source is `backend/practice/translations-v1.txt`. `backend/scripts/build_practice_translations.ts` turns it into migration `0016_practice_sentence_translations.sql`. A question without a translation shows no button.
  - Claude wrote the translations. No English or Vietnamese speaker has read them yet.
- **Vietnamese** uses the same templates and the German names of the cases: "“warten” đi với “auf” + Akkusativ." The texts are in `PracticeExplanation.swift`.
- After a contraction, add "an + dem = am".
- With *mein*, *ein* and so on, the last part shows that article: "mein Chef → meinem Chef".
- When both forms are the same (*die Wand → die Wand*), show the form once with the case: "die Wand (accusative)".

### 3.6 The starting bank

20 questions for each open topic and level. That is 20 combinations (3 at A1, 5 at A2, 6 at B1, 6 at B2) and **400 questions**.

Claude wrote them. They pass the code checks of section 5.3 and were read through once more by Claude, but not yet by the AI check or a German speaker. The source of truth is `backend/practice/questions-v1.txt`. `backend/scripts/build_practice_bank.ts` checks it and generates the seed migration, and a test checks that both match.

### 3.7 The second bank

`backend/practice/questions-v2.txt` adds **230 questions**: two for each of 115 verb + preposition pairs from Dylan's Anki cards (repo `deutsch-mit-anki`) that the first bank did not have. Migration `0008_practice_question_bank_v2.sql` adds them, so the two banks hold 630 questions.

The example sentences on the cards were written for the cards, not taken from a textbook, so some were adapted. Most needed a change to fit section 3.3: no adjective before the noun, and an article after the preposition. Level and wrong options are Claude's choice. Like the first bank, these questions have not been read by a German speaker.

*sich einigen über* is not included.

### 3.8 Nouns with a preposition

`backend/practice/questions-v3.txt` adds **52 questions**: two for each of 26 noun + preposition pairs, 28 at B1 and 24 at B2. The nouns come from Dylan's Anki cards. Most cards name the preposition or use it in their example. For *Angst vor*, *Verantwortung für*, *Vortrag über*, *Kontakt zu*, *Entscheidung für / gegen* and *Beweis für*, the card has only the noun and Claude added its usual preposition.

Migration `0009_practice_noun_topic.sql` allows the topic and adds it to `get_practice_overview()`. `0010_practice_question_bank_v3.sql` adds the questions, so the banks hold 682. The phrase (*Mitleid mit*) is stored in `verb_phrase`, and the explanation uses the verb template: "Mitleid" goes with "mit" + dative.

App builds from before this topic cannot read its questions, so a Mixed round at B1 or B2 fails there. Install a new build when 0010 goes live.

## 4. How a round works

1. The learner opens Practice. On the first visit they pick a level. It is stored and can be changed at any time.
2. The home screen suggests one topic and lists the others.
3. They start a round. The app loads up to 10 questions.
4. For each question: pick the preposition, pick the article, then see what was right or wrong with the explanation, tap Next. Wrong words are struck through in red, with the right ones to their right.
5. The result screen shows the score and the missed questions, with "Practise missed questions" and "Done".

A question counts as correct only when both steps are right on the first try. Each step's result is stored separately, compared with the finished sentence: after a wrong preposition, an article that fits only that preposition counts as wrong too.

Leaving in the middle needs no confirmation. Every finished question is already saved.

### 4.1 The suggested topic

1. Look at the learner's `error_events` from the last 30 days. For each topic, count the different entries that contain one of its rules. Skip rows with `possible_stt_artifact`.
2. Suggest the open topic with the highest count. On a tie, take the most recent mistake.
3. No such mistakes: suggest the topic with the lowest share of correct answers, among topics with at least 10 answers and at least one mistake.
4. Neither: suggest the first open topic that has not been practised, in the order of section 3.1.

The card says why: "From your journal: 4 entries in 30 days", "You found this one tricky" or "A good place to start".

This uses a lower bar than Trends, where a rule must appear in 3 entries. One mistake is enough to suggest practice.

### 4.2 Choosing the 10 questions

Never include a question the learner has reported, unless the report was marked `fixed`. Never include a retired question. Fill the round in this order:

1. **Review, at most 4.** Questions from this topic that are still in review.
2. **New at the learner's level**, in random order.
3. **Seen at this level**, longest ago first, not seen in the last 24 hours.
4. **Lower levels**, new ones first, then longest ago.

Then shuffle. If fewer than 10 are available, play a shorter round. The progress display uses the real number.

**In review** means the last answer was wrong, or the last answer was right, the one before it was wrong, and more than 24 hours have passed. So a missed question returns in the next round and leaves review after two correct answers in a row.

**Mixed:** at most 4 review questions from any topic. Half of the remaining places go to the two topics with the most journal mistakes. The rest are spread evenly over the open topics. With no journal mistakes, all are spread evenly.

"Practise missed questions" replays only the missed ones. Those answers are saved with `is_retry = true`. They count for review but not for the topic score.

### 4.3 The topic score

"17 of the last 20 correct" for each topic, across levels, without retries and without questions the learner has reported. Below 5 answers, show "New" instead.

### 4.4 No network

- Starting a round: a calm message with "Try again".
- During a round: go on. Answers are kept in a small file on the device and sent when the connection is back. Each answer has an id made on the device, so sending twice does no harm.
- Signing out deletes answers that were not sent, so they never reach another account.
- Reporting: the sheet stays open with the comment intact and shows "Couldn't send. Try again."

### 4.5 Practice in Trends

Asked for by Dylan on 2026-12-24. The Trends tab has a Practice section below the journal cards. Its numbers are never added to the journal chart: there a mistake happens while writing, here while being quizzed, and a week with a lot of practice would look like a bad week. It shows even with fewer than 5 journal entries.

| Card | Shows |
|---|---|
| Correct answers per week | Share of right answers for the last 8 weeks. A week without answers has no point. |
| Most missed in Practice | Up to 5 pairs from the last 30 days, such as *sich freuen über* or *mit*, with the most mistakes first. A tap opens the questions that were missed. Three right answers in a row take a pair off the list. |
| Practice and journal | Share right in Practice next to the number of journal entries with such a mistake, both for 30 days. |

- Retries do not count as right or wrong, as in the topic score. They do count towards the three in a row. Reported and retired questions are left out.
- **Your mistakes**, the screen behind a pair, is only for reading. Each missed question appears once, newest first, with the latest wrong answer struck through, the right one and the explanation. At first a tap started a round of 10 questions; Dylan asked for this instead on 2026-12-27.
- **The comparison** needs 10 answers and at least one corrected entry. The note "You know it in Practice, but it still slips when you write" appears from 80 % right with at least one journal mistake. Both verb topics share one row, because the journal rules do not name the case. Genitive is left out, because its rule also covers possession, and nouns, because they have no rule.
- No migration: the app reads `practice_answers` with their questions and does the maths (`PracticeTrends`).

## 5. Growing the bank with AI

### 5.1 When

A new Edge Function, `grow-practice-bank`. The app calls it after a round has loaded and does not wait for it.

```
POST { "topic": "verb_accusative" | ... | "mixed", "level": "B1" }
202  { "status": "started" }
200  { "status": "skipped", "reason": "enough_questions" | "limit_reached" | "already_running" }
```

The server decides whether to generate. It does so only if all of these hold:

- The learner has fewer than 20 unseen questions for this topic and level. For Mixed, it takes the topic with the fewest.
- The topic and level have fewer than 500 active questions.
- The learner has started fewer than 3 batches today, and all users together fewer than 20 (UTC days). These are constants.
- No batch is running for the same topic and level.

It answers at once and works in the background with `EdgeRuntime.waitUntil`. Supabase stops a function after 150 seconds on the Free plan, so each of the two model calls gets a 50-second limit. A retry is allowed only when enough time is left. A batch marked `running` for more than 10 minutes counts as failed.

### 5.2 Generate

One call asks for 10 questions. The prompt contains the topic, level, allowed prepositions or verbs, a random everyday theme (work, travel, family, health, housing, free time, school, shopping), the rules of section 3.3 and up to 40 existing sentences to avoid. It contains no user data.

Reply format, enforced with a strict JSON schema:

```json
{
  "questions": [
    {
      "sentence": "Ich warte schon lange {prep} {det} Bus.",
      "preposition": "auf",
      "wrong_prepositions": ["für", "über", "um"],
      "article": "der",
      "noun": "Bus",
      "noun_base": "der Bus",
      "gender": "m",
      "plural": false,
      "case": "accusative",
      "use": null,
      "verb_phrase": "warten auf"
    }
  ]
}
```

`article` is the dictionary form (*der*, *ein*, *mein* …). `noun` is the form in the sentence, such as *Kindern*, and `noun_base` the nominative with its definite article, such as *die Kinder*. `use` is `direction`, `place` or `time` for two-way prepositions, else `null`. Groq's strict mode needs every field listed as required, so unused fields are `null`.

For case topics the format also needs `phrase`, `phrase_en`, `phrase_de` and `phrase_vi` (section 3.5). For verb and noun topics they stay `null`. Every question also needs `sentence_en` and `sentence_vi`.

### 5.3 Check

Every question must pass both checks. A failed question is dropped, not repaired.

**By code, no AI:**

- The reply matches the schema, and both gaps are followed by the noun.
- The preposition, verb or noun belongs to the topic and level in the syllabus.
- The case agrees with the syllabus. For two-way prepositions in a case topic, it agrees with `use`.
- `noun_base` starts with the article that matches `gender` and `plural`.
- The three wrong prepositions are known, different from each other and not the answer.
- The sentence length is within the limit, and the sentence is not in the bank yet.
- The article form and its options are then calculated from gender, number and case.

**By a second AI call that does not see the answer.** It gets each sentence with its options, once for step 1 and once for step 2 with the preposition filled in. It returns:

```json
{
  "results": [
    {
      "index": 0,
      "fitting_prepositions": ["auf"],
      "fitting_articles": ["den"],
      "natural": true,
      "noun_base_correct": true,
      "level": "A2"
    }
  ]
}
```

A question is accepted only if each list contains exactly the expected answer, `natural` and `noun_base_correct` are true, and `level` is not above the requested one.

The checker model is set separately (`PRACTICE_CHECK_MODEL`, default the same as `AI_MODEL`). A different model is less likely to repeat the first one's mistakes, so compare the two during the build. This check lowers the error rate but cannot bring it to zero. Reports cover the rest.

### 5.4 Prompts

Store both prompts as versioned files next to the function and bundle them with it. Do not add them to `prompt_versions`: that table allows one active prompt in total, and `correct-entry` loads whichever is active. A second active row would break corrections.

Calls are logged in `ai_call_logs` with `function_name = 'grow-practice-bank'` and no entry id, through the existing model adapter. Question-level rejections are counted in `practice_generation_runs`.

## 6. Reporting a question

After both steps, each question has a "Report a problem" link. It opens a sheet:

- **What's wrong?** The answer is wrong · More than one answer fits · The sentence sounds unnatural · Something else
- **Comment**, optional, up to 500 characters. Required for "Something else".
- **Send report**

After sending:

- The question no longer counts in this round's score, and the result screen says "1 reported question isn't counted".
- The learner does not see it again unless it is marked as fixed.
- Everyone else still sees it until Dylan decides. One mistaken report should not remove a good question.

Dylan's routine in Supabase Studio: open the view `practice_open_reports`, then do one of these.

| Decision | Question | Report `status` |
|---|---|---|
| Fix it | Correct the row, keep `active` | `fixed` |
| Remove it | Set `status` to `retired` | `retired` |
| It was fine | No change | `dismissed` |

Questions are retired, never deleted, because answers refer to them.

## 7. Data

Migration `0006_practice.sql` creates the tables and functions. `0007_practice_question_bank_v1.sql` adds the 400 starting questions and `0008_practice_question_bank_v2.sql` adds 230 more (section 3.7). `0009` and `0010` add the noun topic (section 3.8); the listing below shows the state of `0006`.

```sql
create table public.practice_questions (
  id uuid primary key default gen_random_uuid(),
  topic text not null check (topic in
    ('case_dative', 'case_accusative', 'case_two_way', 'case_genitive', 'verb_accusative', 'verb_dative')),
  level text not null check (level in ('A1', 'A2', 'B1', 'B2')),
  -- Contains "{prep} {det} " once.
  sentence text not null check (sentence like '%{prep} {det} %'),
  preposition text not null,
  -- Four, including the answer.
  preposition_options text[] not null
    check (cardinality(preposition_options) = 4 and preposition = any (preposition_options)),
  determiner text not null,
  -- Three, including the answer.
  determiner_options text[] not null
    check (cardinality(determiner_options) = 3 and determiner = any (determiner_options)),
  -- Dictionary form of the article: der, ein, mein ...
  article text not null,
  -- Nominative with definite article: "der Bus", "die Kinder".
  noun_base text not null,
  gender text not null check (gender in ('m', 'f', 'n')),
  plural boolean not null default false,
  grammatical_case text not null check (grammatical_case in ('accusative', 'dative', 'genitive')),
  two_way_use text check (two_way_use in ('direction', 'place', 'time')),
  verb_phrase text,
  source text not null check (source in ('curated', 'ai')),
  status text not null default 'active' check (status in ('active', 'retired')),
  -- The finished sentence in lower case. Stops duplicates.
  sentence_key text generated always as
    (lower(replace(replace(sentence, '{prep}', preposition), '{det}', determiner))) stored unique,
  generation_run_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index practice_questions_pick on public.practice_questions (topic, level) where status = 'active';

create table public.practice_answers (
  id uuid primary key,  -- made on the device, so a resend is harmless
  user_id uuid not null references auth.users(id) on delete cascade,
  question_id uuid not null references public.practice_questions(id),
  round_id uuid not null,
  chosen_preposition text not null,
  chosen_determiner text not null,
  preposition_correct boolean not null,
  determiner_correct boolean not null,
  is_retry boolean not null default false,
  answered_at timestamptz not null default now()
);
create index practice_answers_by_user on public.practice_answers (user_id, question_id, answered_at desc);

create table public.practice_question_reports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  question_id uuid not null references public.practice_questions(id),
  reason text not null check (reason in ('wrong_answer', 'several_answers', 'unnatural', 'other')),
  comment text check (char_length(comment) <= 500),
  status text not null default 'open' check (status in ('open', 'fixed', 'retired', 'dismissed')),
  created_at timestamptz not null default now(),
  check (reason <> 'other' or char_length(trim(coalesce(comment, ''))) > 0)
);
create unique index practice_reports_one_open
  on public.practice_question_reports (user_id, question_id) where status = 'open';

create table public.practice_generation_runs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  topic text not null,
  level text not null,
  status text not null default 'running' check (status in ('running', 'done', 'failed')),
  accepted int not null default 0,
  -- Counts by reason, for example {"several_prepositions_fit": 2}. No sentences.
  rejected jsonb not null default '{}',
  created_at timestamptz not null default now(),
  finished_at timestamptz
);
create unique index practice_runs_one_running
  on public.practice_generation_runs (topic, level) where status = 'running';

alter table public.practice_questions
  add foreign key (generation_run_id) references public.practice_generation_runs(id);
alter table public.profiles
  add column practice_level text check (practice_level in ('A1', 'A2', 'B1', 'B2'));

alter table public.practice_questions enable row level security;
alter table public.practice_answers enable row level security;
alter table public.practice_question_reports enable row level security;
alter table public.practice_generation_runs enable row level security;  -- no policies: server only

create policy "signed-in users read questions" on public.practice_questions
  for select to authenticated using (status = 'active');
create policy "owner reads answers" on public.practice_answers
  for select to authenticated using (auth.uid() = user_id);
create policy "owner adds answers" on public.practice_answers
  for insert to authenticated with check (auth.uid() = user_id);
create policy "owner reads reports" on public.practice_question_reports
  for select to authenticated using (auth.uid() = user_id);
create policy "owner adds reports" on public.practice_question_reports
  for insert to authenticated with check (auth.uid() = user_id and status = 'open');

-- Explicit, so this does not depend on the project's default privileges.
revoke all on public.practice_questions, public.practice_answers,
  public.practice_question_reports, public.practice_generation_runs from anon, authenticated;
grant select on public.practice_questions to authenticated;
grant select, insert on public.practice_answers, public.practice_question_reports to authenticated;
grant all on public.practice_questions, public.practice_answers,
  public.practice_question_reports, public.practice_generation_runs to service_role;

create view public.practice_open_reports with (security_invoker = true) as
  select r.created_at, r.reason, r.comment, q.topic, q.level, q.source,
         q.sentence, q.preposition, q.preposition_options, q.determiner, q.determiner_options,
         r.id as report_id, q.id as question_id
    from public.practice_question_reports r
    join public.practice_questions q on q.id = r.question_id
   where r.status = 'open'
   order by r.created_at;
revoke all on public.practice_open_reports from anon, authenticated;
```

Two database functions, both `security invoker` so the rules above still apply:

- `get_practice_round(p_topic text, p_level text)` returns the questions of section 4.2.
- `get_practice_overview()` returns, per topic, the journal count of section 4.1 with its latest date, and the score of section 4.3.

The app receives the answers together with the questions. That is fine here: learners can only fool themselves.

**Privacy.** Practice answers and report comments are new stored data. Before release, add them to the privacy policy and to "What is stored" in Settings. Deleting an account removes both.

## 8. App structure

| Part | Contents |
|---|---|
| `Core/` | `PracticeQuestion`, `PracticeTopic`, `PracticeLevel`, `PracticeSyllabus`, `PracticeRound` (current step, answers, score; no UI, so it can be tested), `PracticeExplanation`, `TopicSuggestion` |
| `Data/` | `PracticeRepository` protocol: `overview()`, `level()`, `setLevel(_:)`, `loadRound(topic:level:)`, `save(_:)`, `report(_:)`, `growBank(topic:level:)`. Implemented in `SupabaseBackend` and `MockBackend`. `PendingAnswerStore` for answers not yet sent. |
| `App/` | `AppServices.practice`. A Practice tab between Calendar and Trends in `RootTabView`, symbol `text.badge.checkmark`. |
| `Features/Practice/` | `PracticeHomeView`, `LevelPickerSheet`, `PracticeRoundView`, `ReportQuestionSheet`, `PracticeResultView` |
| `Resources/` | `syllabus-v1.json`, new strings in English, German and Vietnamese |

The app then has five tabs, the most an iPhone tab bar shows without a "More" tab.

The mock backend needs about 12 questions covering all topics, and switches for "no network" and "no questions", so every screen state can be opened without a server.

## 9. Tests

- **Swift:** scoring when either step is wrong; a reported question leaves the score; every explanation template in both languages; the suggested topic, including ties and no data; unsent answers survive a restart and are not sent twice.
- **Deno:** article forms for every gender, number, case and article; contractions; each code check rejects a bad example; the checker's verdict is applied; limits and "already running"; prompts contain no user data; syllabus copies match.
- **SQL:** one user cannot read or add another's answers or reports; the app cannot change questions or read generation runs; retired questions are invisible; `get_practice_round` with a fresh user, review questions, a small bank and a reported question.
- **Question quality:** before release, generate 100 questions with the real model and have a competent German speaker read them. Target: at most 2 with a wrong or ambiguous answer. Above that, change the prompt or the checker model first.

## 10. Build order

1. [x] Syllabus file and article logic, with tests
2. [x] Migration 0006, SQL tests, the two database functions
3. [x] The 400 starting questions and migration 0007
4. [x] App logic, repository and mock data
5. [x] Screens, from the finished Stitch designs
6. [ ] `grow-practice-bank`, the two prompts and the 100-question quality check
7. [ ] Privacy text, then a run-through on a real iPhone

Steps 1 to 4 do not depend on the design. After step 5 the tab is usable with the starting bank, and step 6 makes it grow.

To deploy, from `backend/`: `supabase db push --remote`, then `supabase functions deploy grow-practice-bank`. `correct-entry` does not change.
