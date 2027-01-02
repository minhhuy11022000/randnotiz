import { describe, expect, it } from 'vitest'
import { AnkiError, type Call, connect, deckQuery, readDecks, readLibrary } from './anki'
import { deckRows, toggleRow } from './deckTree'
import { plainText } from './plainText'

/** Answers each action with a fixed result, or with what a function returns. */
function fake(answers: Record<string, unknown>): Call {
  return (async (action: string, params: object) => {
    const answer = answers[action]
    return typeof answer === 'function' ? answer(params) : answer
  }) as Call
}

// The same cases as `fieldsBecomePlainText` in SentenceTests.swift.
it.each([
  ['<b>der&nbsp;Hund</b><br>', 'der Hund'],
  ['dog &amp; hound [sound:hund.mp3]', 'dog & hound'],
  ['sich ärgern {{c1::über}}', 'sich ärgern über'],
  ['kämpfen {{c1::für::Ziel}}', 'kämpfen für'],
  ['{{c1::a {{c2::b::x}} c}}', 'a b c'],
  ['<div>eins</div><div>zwei</div>', 'eins zwei'],
  ['<style>.a{color:red}</style>Haus', 'Haus'],
  ['gr&uuml;n &#228; &#xDF; &bogus; A & B', 'grün ä ß &bogus; A & B'],
  ['etw/jdn [Akk]', 'etw/jdn [Akk]'],
  ['{{c1::offen', '{{c1::offen'],
  ['a&#0;b', 'a&#0;b'],
  ['😀'.repeat(301), '😀'.repeat(300)],
])('turns %s into plain text', (field, expected) => {
  expect(plainText(field)).toBe(expected)
})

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

it('ticks a deck together with its subdecks', () => {
  const rows = deckRows([
    { name: 'Default', noteIds: [] },
    { name: 'Deutsch', noteIds: [] },
    { name: 'Deutsch::Verben', noteIds: [1, 2] },
    { name: 'Deutsch::Vokabeln', noteIds: [2, 3] },
    { name: 'Deutsch2', noteIds: [4] },
  ])
  expect(rows.map((row) => [row.title, row.depth, row.count])).toEqual([
    ['Deutsch', 0, 3],
    ['Verben', 1, 2],
    ['Vokabeln', 1, 2],
    ['Deutsch2', 0, 1],
  ])
  const some = toggleRow(new Set(), rows[1]!)
  const all = toggleRow(some, rows[0]!)
  expect([...all]).toEqual(['Deutsch::Verben', 'Deutsch::Vokabeln'])
  expect(toggleRow(all, rows[0]!).size).toBe(0)
})
