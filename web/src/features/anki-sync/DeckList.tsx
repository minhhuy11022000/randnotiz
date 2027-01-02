// Card comes first, so this file's styles load after the card's and win over them.
import { Card } from '../../components/Card'
import type { Deck } from './anki'
import styles from './DeckList.module.css'
import { deckRows, toggleRow } from './deckTree'
import { texts } from './texts'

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
      <Card>
        <h2>{texts.noCardsTitle}</h2>
        <p>{texts.noCardsHelp}</p>
      </Card>
    )
  }
  return (
    <Card as="fieldset" className={styles.decks} disabled={disabled}>
      <legend className="visually-hidden">{texts.decksLegend}</legend>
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
            <span className={styles.title}>{row.title}</span>
            <span className={styles.count}>{texts.words(row.count)}</span>
          </label>
        )
      })}
    </Card>
  )
}
