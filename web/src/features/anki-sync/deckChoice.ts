/** Where the choice is kept. The browser's localStorage outside of tests. */
type Store = Pick<Storage, 'getItem' | 'setItem'>

/** The decks this person chose last time in this browser. */
export function loadChoice(userId: string, store: Store = localStorage): Set<string> {
  try {
    return new Set<string>(JSON.parse(store.getItem(key(userId)) ?? '[]'))
  } catch {
    return new Set()
  }
}

export function saveChoice(userId: string, chosen: ReadonlySet<string>, store: Store = localStorage): void {
  store.setItem(key(userId), JSON.stringify([...chosen]))
}

function key(userId: string) {
  return `anki-decks-${userId}`
}
