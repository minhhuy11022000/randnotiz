import { expect, it } from 'vitest'
import { loadChoice, saveChoice } from './deckChoice'

function memoryStore(entries: Record<string, string> = {}) {
  const values = new Map(Object.entries(entries))
  return {
    values,
    getItem: (key: string) => values.get(key) ?? null,
    setItem: (key: string, value: string) => void values.set(key, value),
  }
}

it('remembers the chosen decks for each person', () => {
  const store = memoryStore()
  saveChoice('anna', new Set(['Deutsch::Verben', 'Andere']), store)
  expect(store.values.get('anki-decks-anna')).toBe('["Deutsch::Verben","Andere"]')
  expect(loadChoice('anna', store)).toEqual(new Set(['Deutsch::Verben', 'Andere']))
  expect(loadChoice('ben', store)).toEqual(new Set())
})

it('starts with nothing chosen when the stored value is damaged', () => {
  expect(loadChoice('anna', memoryStore({ 'anki-decks-anna': '{oops' }))).toEqual(new Set())
})
