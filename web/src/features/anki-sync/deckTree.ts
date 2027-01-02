import type { Deck } from './anki'

export interface DeckRow {
  name: string
  /** The last part of the name. */
  title: string
  depth: number
  /** With all subdecks. */
  count: number
  /** This deck and its subdecks, as far as they have notes. Ticking the row ticks these. */
  members: string[]
}

/** The decks as an indented list. Empty ones are left out. */
export function deckRows(decks: Deck[]): DeckRow[] {
  return decks.flatMap(({ name }) => {
    const family = decks.filter((d) => d.noteIds.length > 0 && (d.name === name || d.name.startsWith(`${name}::`)))
    if (family.length === 0) return []
    const parts = name.split('::')
    return {
      name,
      title: parts.at(-1)!,
      depth: parts.length - 1,
      count: new Set(family.flatMap((d) => d.noteIds)).size,
      members: family.map((d) => d.name),
    }
  })
}

/** Ticks the whole row, or clears it if it was fully ticked. */
export function toggleRow(chosen: ReadonlySet<string>, row: DeckRow): Set<string> {
  const next = new Set(chosen)
  const isFull = row.members.every((name) => chosen.has(name))
  for (const name of row.members) isFull ? next.delete(name) : next.add(name)
  return next
}

/** How many words a sync of these decks sends. A note in two chosen decks counts once. */
export function chosenWordCount(decks: Deck[], chosen: ReadonlySet<string>): number {
  return new Set(decks.filter((deck) => chosen.has(deck.name)).flatMap((deck) => deck.noteIds)).size
}
