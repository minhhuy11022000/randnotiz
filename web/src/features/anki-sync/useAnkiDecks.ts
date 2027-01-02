import { useCallback, useEffect, useRef, useState } from 'react'
import { AnkiError, type Call, callAnki, connect, type Deck, type Problem, readDecks } from './anki'

export type AnkiState = { state: 'connecting' } | { state: 'ready'; decks: Deck[] } | { state: 'problem'; problem: Problem }

export interface AnkiDecks {
  anki: AnkiState
  /** Reads the decks again. Gives nothing while a read is already running, or when Anki can't be read. */
  read(): Promise<Deck[] | undefined>
  retry(): void
  showProblem(problem: Problem): void
}

/** The decks in Anki, read when the page opens. */
export function useAnkiDecks(call: Call = callAnki): AnkiDecks {
  const [anki, setAnki] = useState<AnkiState>({ state: 'connecting' })
  // Anki shows one dialog per request, so never ask twice at once.
  const isReading = useRef(false)

  const read = useCallback(async (): Promise<Deck[] | undefined> => {
    if (isReading.current) return
    isReading.current = true
    try {
      await connect(call)
      const decks = await readDecks(call)
      setAnki({ state: 'ready', decks })
      return decks
    } catch (error) {
      setAnki({ state: 'problem', problem: error instanceof AnkiError ? error.problem : 'failed' })
    } finally {
      isReading.current = false
    }
  }, [call])

  useEffect(() => void read(), [read])

  const retry = useCallback(() => {
    setAnki({ state: 'connecting' })
    void read()
  }, [read])

  const showProblem = useCallback((problem: Problem) => setAnki({ state: 'problem', problem }), [])

  return { anki, read, retry, showProblem }
}

/** Back from opening Anki or adding cards. */
export function useReadAgainOnFocus({ anki, read }: AnkiDecks, isBusy: boolean) {
  const isUnreachable = anki.state === 'problem' && anki.problem === 'unreachable'
  useEffect(() => {
    if (isBusy || (!isUnreachable && anki.state !== 'ready')) return
    const again = () => void read()
    window.addEventListener('focus', again)
    return () => window.removeEventListener('focus', again)
  }, [isBusy, isUnreachable, anki.state, read])
}
