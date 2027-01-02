import type { AnkiSyncRepository, SyncInfo } from '../../data/ankiSync'
import { type Call, callAnki, readDecks, readLibrary } from './anki'

export type SyncStep = { step: 'reading' } | { step: 'notes'; done: number; total: number } | { step: 'uploading' }

export type SyncResult = { kind: 'synced'; info: SyncInfo } | { kind: 'noWords' }

/** Reads the chosen decks from Anki and replaces the words on the server with them. */
export async function syncDecks(
  chosen: ReadonlySet<string>,
  server: AnkiSyncRepository,
  onStep: (step: SyncStep) => void,
  call: Call = callAnki,
): Promise<SyncResult> {
  onStep({ step: 'reading' })
  // Read again, for cards added since the page was opened.
  const decks = (await readDecks(call)).filter((deck) => chosen.has(deck.name) && deck.noteIds.length > 0)
  if (decks.length === 0) return { kind: 'noWords' }
  const library = await readLibrary(decks, (done, total) => onStep({ step: 'notes', done, total }), call)
  onStep({ step: 'uploading' })
  return { kind: 'synced', info: await server.upload(library) }
}
