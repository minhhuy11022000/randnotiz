import { useEffect, useState } from 'react'
import { type AnkiSyncRepository, type SyncInfo, TooManyWords } from '../../data/ankiSync'
import { AnkiError } from './anki'
import { loadChoice, saveChoice } from './deckChoice'
import { syncDecks } from './syncDecks'
import { stepText, texts } from './texts'
import type { AnkiDecks } from './useAnkiDecks'

export type Message = { kind: 'done' | 'problem'; text: string }

/** The chosen decks, what the server has, and syncing or removing the words there. */
export function useDeckSync(server: AnkiSyncRepository, userId: string, { read, showProblem }: AnkiDecks) {
  const [chosen, setChosen] = useState(() => loadChoice(userId))
  const [lastSync, setLastSync] = useState<SyncInfo | null>(null)
  const [progress, setProgress] = useState<string>()
  const [message, setMessage] = useState<Message>()

  useEffect(() => {
    server.lastSync().then(setLastSync, () => setMessage({ kind: 'problem', text: texts.lastSyncFailed }))
  }, [server])

  function choose(next: Set<string>) {
    setChosen(next)
    setMessage(undefined)
    saveChoice(userId, next)
  }

  async function sync() {
    setMessage(undefined)
    try {
      const result = await syncDecks(chosen, server, (step) => setProgress(stepText(step)))
      if (result.kind === 'noWords') {
        await read()
        setMessage({ kind: 'problem', text: texts.noWords })
        return
      }
      setLastSync(result.info)
      setMessage({ kind: 'done', text: texts.synced(result.info.noteCount) })
    } catch (error) {
      if (error instanceof AnkiError) showProblem(error.problem)
      else if (error instanceof TooManyWords) setMessage({ kind: 'problem', text: texts.tooManyWords })
      else setMessage({ kind: 'problem', text: texts.uploadFailed })
    } finally {
      setProgress(undefined)
    }
  }

  async function remove() {
    setMessage(undefined)
    setProgress(texts.removing)
    try {
      await server.remove()
      setLastSync(null)
      setMessage({ kind: 'done', text: texts.removed })
    } catch {
      setMessage({ kind: 'problem', text: texts.removeFailed })
    } finally {
      setProgress(undefined)
    }
  }

  return { chosen, lastSync, progress, isBusy: progress !== undefined, message, choose, sync, remove }
}
