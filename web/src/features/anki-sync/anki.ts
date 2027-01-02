import { plainText } from './plainText'

/** The address of the AnkiConnect add-on. It only listens on this computer. */
const ANKI_CONNECT = 'http://127.0.0.1:8765'
const NOTES_PER_REQUEST = 500

export type Problem = 'unreachable' | 'denied' | 'needsKey' | 'failed'

export class AnkiError extends Error {
  constructor(readonly problem: Problem, message: string = problem) {
    super(message)
  }
}

/** Calls an AnkiConnect action. */
export type Call = <Result>(action: string, params?: object) => Promise<Result>

export interface Deck {
  /** Full name, for example "Deutsch::Vokabeln". */
  name: string
  /** Notes in this deck itself, without its subdecks. */
  noteIds: number[]
}

/** The same shape as SentenceLibrary in the app. */
export interface Library {
  noteTypes: { id: number; name: string; fields: string[] }[]
  notes: { id: string; noteType: number; deck: string; fields: string[] }[]
}

interface Reply {
  result: unknown
  error: string | null
}

interface NoteInfo {
  noteId: number
  modelName: string
  fields: Record<string, { value: string; order: number }>
}

export const callAnki: Call = async <Result>(action: string, params: object = {}) => {
  let reply: Reply
  try {
    // Sent as plain text, so the browser doesn't ask AnkiConnect for permission with an extra request.
    const response = await fetch(ANKI_CONNECT, {
      method: 'POST',
      body: JSON.stringify({ action, version: 6, params }),
    })
    reply = await response.json()
  } catch {
    throw new AnkiError('unreachable')
  }
  return unwrap(reply) as Result
}

function unwrap(reply: Reply): unknown {
  if (reply.error) throw new AnkiError('failed', reply.error)
  return reply.result
}

/** Anki asks the user here when it doesn't trust this address yet. */
export async function connect(call: Call = callAnki): Promise<void> {
  const answer = await call<{ permission: string; requireApiKey?: boolean }>('requestPermission')
  if (answer.permission !== 'granted') throw new AnkiError('denied')
  if (answer.requireApiKey) throw new AnkiError('needsKey')
}

/** Every deck with the notes in it. */
export async function readDecks(call: Call = callAnki): Promise<Deck[]> {
  const names = (await call<string[]>('deckNames')).sort((a, b) =>
    a.localeCompare(b, undefined, { numeric: true }),
  )
  const replies = await call<Reply[]>('multi', {
    actions: names.map((name) => ({ action: 'findNotes', version: 6, params: { query: deckQuery(name) } })),
  })
  return names.map((name, index) => ({ name, noteIds: unwrap(replies[index]!) as number[] }))
}

/** Anki's search for the cards in this deck but not in its subdecks. */
export function deckQuery(name: string): string {
  const escaped = name.replace(/[\\"*_]/g, '\\$&')
  return `"deck:${escaped}" -"deck:${escaped}::*"`
}

/** Reads the notes of these decks. A note with cards in two decks counts for the first one. */
export async function readLibrary(
  decks: Deck[],
  onProgress: (done: number, total: number) => void = () => {},
  call: Call = callAnki,
): Promise<Library> {
  const deckOf = new Map<number, string>()
  for (const deck of decks) for (const id of deck.noteIds) if (!deckOf.has(id)) deckOf.set(id, deck.name)
  const typeIds = await call<Record<string, number>>('modelNamesAndIds')

  const ids = [...deckOf.keys()]
  const noteTypes = new Map<number, Library['noteTypes'][number]>()
  const notes: Library['notes'] = []
  for (let start = 0; start < ids.length; start += NOTES_PER_REQUEST) {
    onProgress(start, ids.length)
    const infos = await call<Partial<NoteInfo>[]>('notesInfo', { notes: ids.slice(start, start + NOTES_PER_REQUEST) })
    for (const { noteId, modelName, fields } of infos) {
      // Anki returns {} for a note deleted in the meantime.
      if (noteId === undefined || modelName === undefined || fields === undefined) continue
      const noteType = typeIds[modelName]
      const deck = deckOf.get(noteId)
      if (noteType === undefined || deck === undefined) continue
      const ordered = Object.entries(fields).sort(([, a], [, b]) => a.order - b.order)
      noteTypes.set(noteType, { id: noteType, name: modelName, fields: ordered.map(([name]) => name) })
      notes.push({ id: String(noteId), noteType, deck, fields: ordered.map(([, field]) => plainText(field.value)) })
    }
  }
  return { noteTypes: [...noteTypes.values()], notes }
}
