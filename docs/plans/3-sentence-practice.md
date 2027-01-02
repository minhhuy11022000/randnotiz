# Randnotiz: Write sentences with your Anki words

Status: first version built, not yet tried on a device
Last updated: 2027-01-02
Companion to: [Practice tab spec](2-practice-tab-spec.md)

Asked for by Dylan (2026-12-31): pick Anki decks, get 5 words, write sentences, and let AI check spelling, meaning and naturalness.

## 1. How it works

1. The Practice tab opens with two cards: **Prepositions** (the existing practice) and **Write sentences**. The practice reminder still opens Prepositions directly.
2. The words come from Anki in one of two ways. On the computer, the page in `web/` sends the chosen decks (section 6). Or the learner exports on the iPhone (Add/Export, Export to Share, Save to Files) and picks the file in Randnotiz. Sharing the file straight to Randnotiz may also work, see section 5.
3. They choose decks, and check which card fields hold the word and its meaning if the guess is wrong.
4. A round has 5 words, one sentence each, one word per screen. "Another word" swaps a word.
5. All 5 sentences are checked in one AI call. Each gets three marks (spelling and grammar, meaning, sounds natural), a corrected sentence, a more natural one if needed, and a short explanation in the interface language.

## 2. Decisions

Claude's calls, all open to change:

- Five separate sentences, not one text with all words. Easier to check, and easier at A2.
- 3 checks per person per day. A failed check costs nothing. Change it with a migration that replaces `sentence_check_daily_limit()`.
- A round takes up to 2 words that went wrong before, then new words, then the ones practised longest ago. An unnatural but correct sentence doesn't bring a word back.
- The choices and the progress stay on the device (`SentenceStore`), and so do words imported from a file. Sign-out clears them. Words synced from the computer are also on the server, in `anki_syncs`. Sentences are never stored there.
- Importing again: a `.colpkg` holds the whole collection and replaces all words. An `.apkg` replaces only the decks inside it. Chosen decks, field choices and progress stay, because Anki's note ids stay the same.

Later, if the practice proves useful: a desktop add-on for Anki that sends new words by itself, so nobody has to open the sync page.

## 3. Reading an Anki file

`AnkiPackage` reads `.colpkg` and `.apkg`. Both are zip files with one SQLite database:

| File in the zip | Compression | Note types and decks |
|---|---|---|
| `collection.anki21b` (current) | Zstandard | tables |
| `collection.anki21`, `collection.anki2` (older) | deflate or none | JSON in `col` |

iOS cannot unpack Zstandard, so the app uses the official [zstd](https://github.com/facebook/zstd) package. Media files are never unpacked. A note belongs to the deck of its first card. A card in a filtered deck counts for its real deck.

## 4. Checking

The app calls the Edge Function `check-sentences`. It takes one of the day's checks (migration `0017`), calls the model through the same adapter as `correct-entry`, validates the reply, retries once, and returns the feedback.

The prompt is `backend/prompts/sentences-v1.md`. After a change, run `backend/scripts/build_sentence_prompt.ts` and deploy the function again. The function decides itself whether spelling and naturalness are fine, by comparing the sentences, so a mark never contradicts the text next to it.

## 5. Not verified yet

- The whole flow on an iPhone, including what AnkiMobile's export looks like there. The reader was tested with exports from Anki 26.11 on a computer.
- Whether Randnotiz shows up in Anki's share sheet. Picking the file from Files doesn't depend on that.
- The quality of the AI feedback. The prompt has not run against the real model.

## 6. Syncing from the computer

Asked for by Dylan (2027-01-02). `web/` is a small page that reads decks through AnkiConnect, turns the fields into plain text and replaces the person's row in `anki_syncs`. The app compares `synced_at` when "Write sentences" opens, when the app comes back to the front and on pull to refresh, and downloads the words if it changed.

Claude's calls, open to change:

- The page runs on the computer with `npm run dev`, not on a public address. AnkiConnect trusts `localhost` from the start, and browsers restrict public pages that call a program on the same computer. It asks AnkiConnect with `requestPermission`, so a public address can work later.
- A sync holds only the chosen decks and replaces everything from the last one, including words imported from a file. New decks are ticked in the app.
- All text fields are sent, cut at 300 characters, because the learner picks the word and meaning fields in the app. No media, no review history.
- Words are matched by Anki's note id, in a sync and in a file, so progress stays when someone switches between the two.
- Signing in on the page doesn't create accounts, because the privacy notice is in the app.

The page was tested with a stand-in for AnkiConnect on top of a real Anki 26.11 collection, and with a stand-in for Supabase. Not verified yet: the real add-on, a real sign-in link, and the app on an iPhone.
