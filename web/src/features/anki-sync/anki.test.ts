import { describe, expect, it } from 'vitest'
import { AnkiError, type Call, connect, deckQuery, readDecks, readLibrary } from './anki'

/** Answers each action with a fixed result, or with what a function returns. */
function fake(answers: Record<string, unknown>): Call {
  return (async (action: string, params: object) => {
    const answer = answers[action]
    return typeof answer === 'function' ? answer(params) : answer
  }) as Call
}

describe('connect', () => {
  it('names what is missing', async () => {
    await connect(fake({ requestPermission: { permission: 'granted', requireApiKey: false } }))
    await expect(connect(fake({ requestPermission: { permission: 'denied' } }))).rejects.toEqual(new AnkiError('denied'))
    await expect(
      connect(fake({ requestPermission: { permission: 'granted', requireApiKey: true } })),
    ).rejects.toEqual(new AnkiError('needsKey'))
  })
})

describe('reading', () => {
  it('asks for each deck without its subdecks', async () => {
    expect(deckQuery('Verben (Akk)::a_b*"c"')).toBe(
      String.raw`"deck:Verben (Akk)::a\_b\*\"c\"" -"deck:Verben (Akk)::a\_b\*\"c\"::*"`,
    )
    const decks = await readDecks(
      fake({ deckNames: ['B', 'A'], multi: [{ result: [1, 2], error: null }, { result: [], error: null }] }),
    )
    expect(decks).toEqual([
      { name: 'A', noteIds: [1, 2] },
      { name: 'B', noteIds: [] },
    ])
  })

  it('builds the library in batches and skips deleted notes', async () => {
    const sizes: number[] = []
    const library = await readLibrary(
      [
        { name: 'A', noteIds: Array.from({ length: 501 }, (_, i) => i + 1) },
        { name: 'B', noteIds: [1, 900] },
      ],
      undefined,
      fake({
        modelNamesAndIds: { Basic: 7, Unused: 8 },
        notesInfo: ({ notes }: { notes: number[] }) => {
          sizes.push(notes.length)
          return notes.map((noteId) =>
            noteId === 2
              ? {}
              : { noteId, modelName: 'Basic', fields: { Back: { value: '<i>b</i>', order: 1 }, Front: { value: 'f', order: 0 } } },
          )
        },
      }),
    )
    expect(sizes).toEqual([500, 2])
    expect(library.noteTypes).toEqual([{ id: 7, name: 'Basic', fields: ['Front', 'Back'] }])
    expect(library.notes).toHaveLength(501)
    expect(library.notes[0]).toEqual({ id: '1', noteType: 7, deck: 'A', fields: ['f', 'b'] })
    expect(library.notes.at(-1)).toMatchObject({ id: '900', deck: 'B' })
  })
})
