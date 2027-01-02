import { describe, expect, it } from 'vitest'
import { FakeAnkiSync } from '../../data/fakeAnkiSync'
import type { Call } from './anki'
import { type SyncStep, syncDecks } from './syncDecks'

const basic = { Front: { value: 'gehen', order: 0 }, Back: { value: 'to go', order: 1 } }

/** AnkiConnect with the decks A (notes 1, 2), B (note 3) and an empty C. */
const anki = (async (action: string, params: { notes?: number[] }) => {
  switch (action) {
    case 'deckNames':
      return ['A', 'B', 'C']
    case 'multi':
      return [{ result: [1, 2], error: null }, { result: [3], error: null }, { result: [], error: null }]
    case 'modelNamesAndIds':
      return { Basic: 7 }
    case 'notesInfo':
      return params.notes!.map((noteId) => ({ noteId, modelName: 'Basic', fields: basic }))
  }
}) as Call

describe('syncDecks', () => {
  it('sends only the chosen decks and reports each step', async () => {
    const server = new FakeAnkiSync()
    const steps: SyncStep[] = []
    const result = await syncDecks(new Set(['A', 'C', 'Gone']), server, (step) => steps.push(step), anki)

    expect(result).toEqual({ kind: 'synced', info: { syncedAt: '1', noteCount: 2 } })
    expect(server.library?.notes.map((note) => [note.id, note.deck])).toEqual([
      ['1', 'A'],
      ['2', 'A'],
    ])
    expect(steps).toEqual([{ step: 'reading' }, { step: 'notes', done: 0, total: 2 }, { step: 'uploading' }])
  })

  it('sends nothing when the chosen decks have no words left', async () => {
    const server = new FakeAnkiSync()
    const result = await syncDecks(new Set(['C']), server, () => {}, anki)
    expect(result).toEqual({ kind: 'noWords' })
    expect(server.library).toBeNull()
  })

  it('keeps the words on the server when the upload fails', async () => {
    const server = new FakeAnkiSync()
    await syncDecks(new Set(['B']), server, () => {}, anki)
    server.isFailing = true
    await expect(syncDecks(new Set(['A']), server, () => {}, anki)).rejects.toThrow()
    expect(server.library?.notes.map((note) => note.id)).toEqual(['3'])
  })
})
