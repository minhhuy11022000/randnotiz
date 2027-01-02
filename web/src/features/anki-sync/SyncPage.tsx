import { Button } from '../../components/Button'
import { Card } from '../../components/Card'
import { Notice } from '../../components/Notice'
import type { AnkiSyncRepository } from '../../data/ankiSync'
import { DeckList } from './DeckList'
import { chosenWordCount } from './deckTree'
import styles from './SyncPage.module.css'
import { problems, texts } from './texts'
import { useAnkiDecks, useReadAgainOnFocus } from './useAnkiDecks'
import { useDeckSync } from './useDeckSync'

export function SyncPage({ server, userId }: { server: AnkiSyncRepository; userId: string }) {
  const decks = useAnkiDecks()
  const { chosen, lastSync, progress, isBusy, message, choose, sync, remove } = useDeckSync(server, userId, decks)
  useReadAgainOnFocus(decks, isBusy)

  const { anki } = decks
  const count = anki.state === 'ready' ? chosenWordCount(anki.decks, chosen) : 0

  return (
    <>
      <p className={styles.intro}>{texts.intro}</p>

      {anki.state === 'connecting' && (
        <Card role="status">
          <h2>{texts.connectingTitle}</h2>
          <p>{texts.connectingHelp}</p>
        </Card>
      )}

      {anki.state === 'problem' && (
        <Card role="alert">
          <h2>{problems[anki.problem].title}</h2>
          <p>{problems[anki.problem].help}</p>
          <Button variant="primary" className={styles.retry} onClick={decks.retry}>
            {texts.tryAgain}
          </Button>
        </Card>
      )}

      {anki.state === 'ready' && <DeckList decks={anki.decks} chosen={chosen} disabled={isBusy} onChange={choose} />}

      {anki.state === 'ready' && (
        <div className={styles.actions}>
          <Button variant="primary" disabled={isBusy || count === 0} onClick={() => void sync()}>
            {progress ?? (count === 0 ? texts.chooseADeck : texts.sync(count))}
          </Button>
        </div>
      )}

      {message && (
        <Notice className={styles.notice} role={message.kind === 'done' ? 'status' : 'alert'}>
          {message.text}
        </Notice>
      )}

      {lastSync && (
        <p className={styles.meta}>
          {texts.lastSync(lastSync.syncedAt, lastSync.noteCount)}{' '}
          <Button variant="link" disabled={isBusy} onClick={() => void remove()}>
            {texts.remove}
          </Button>
        </p>
      )}
      <p className={styles.meta}>{texts.whatIsSent}</p>
    </>
  )
}
