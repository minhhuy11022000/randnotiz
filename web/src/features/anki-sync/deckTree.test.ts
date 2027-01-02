import { expect, it } from 'vitest'
import { chosenWordCount, deckRows, toggleRow } from './deckTree'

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

it('counts a note in two chosen decks once', () => {
  const decks = [
    { name: 'A', noteIds: [1, 2] },
    { name: 'B', noteIds: [2, 3] },
    { name: 'C', noteIds: [4] },
  ]
  expect(chosenWordCount(decks, new Set(['A', 'B']))).toBe(3)
  expect(chosenWordCount(decks, new Set())).toBe(0)
})
