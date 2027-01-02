import type { Deck } from './anki'
import { deckRows, toggleRow } from './deckTree'

interface Props {
  decks: Deck[]
  chosen: ReadonlySet<string>
  disabled: boolean
  onChange: (chosen: Set<string>) => void
}

export function DeckList({ decks, chosen, disabled, onChange }: Props) {
  const rows = deckRows(decks)
  if (rows.length === 0) {
    return (
      <section className="card">
        <h2>Anki chưa có thẻ nào</h2>
        <p>Thêm thẻ vào Anki rồi quay lại trang này.</p>
      </section>
    )
  }
  return (
    <fieldset className="card decks" disabled={disabled}>
      <legend className="visually-hidden">Deck trong Anki</legend>
      {rows.map((row) => {
        const ticked = row.members.filter((name) => chosen.has(name)).length
        return (
          <label key={row.name} style={{ '--depth': row.depth }}>
            <input
              type="checkbox"
              checked={ticked === row.members.length}
              ref={(box) => {
                if (box) box.indeterminate = ticked > 0 && ticked < row.members.length
              }}
              onChange={() => onChange(toggleRow(chosen, row))}
            />
            <span className="title">{row.title}</span>
            <span className="count">{row.count} từ</span>
          </label>
        )
      })}
    </fieldset>
  )
}
