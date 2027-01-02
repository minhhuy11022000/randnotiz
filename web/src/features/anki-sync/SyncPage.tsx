import type { SupabaseClient } from '@supabase/supabase-js'
import { useCallback, useEffect, useRef, useState } from 'react'
import { AnkiError, connect, type Deck, type Problem, readDecks, readLibrary } from './anki'
import { DeckList } from './DeckList'
import { lastSync, removeSync, type SyncInfo, TooManyWords, upload } from '../../data/ankiSync'

type Anki = { state: 'connecting' } | { state: 'ready'; decks: Deck[] } | { state: 'problem'; problem: Problem }

type Message = { kind: 'done' | 'problem'; text: string }

const PROBLEMS: Record<Problem, { title: string; help: string }> = {
  unreachable: {
    title: 'Chưa thấy Anki',
    help: 'Mở Anki trên máy này và kiểm tra add-on AnkiConnect đã được bật. Trang sẽ tự thử lại khi bạn quay lại đây.',
  },
  denied: {
    title: 'Anki chưa cho phép trang này',
    help: 'Bấm Thử lại, rồi chọn Yes trong hộp thoại hiện ra ở Anki.',
  },
  needsKey: {
    title: 'AnkiConnect đang đòi API key',
    help: 'Trang chưa hỗ trợ API key. Trong Anki, vào Tools → Add-ons → AnkiConnect → Config và đặt "apiKey" về null.',
  },
  failed: {
    title: 'Anki báo lỗi',
    help: 'Kiểm tra Anki có đang mở hộp thoại nào hoặc đang sync không, rồi thử lại.',
  },
}

export function SyncPage({ client, userId }: { client: SupabaseClient; userId: string }) {
  const [anki, setAnki] = useState<Anki>({ state: 'connecting' })
  const [chosen, setChosen] = useState(() => storedChoice(userId))
  const [server, setServer] = useState<SyncInfo | null>(null)
  const [progress, setProgress] = useState<string>()
  const [message, setMessage] = useState<Message>()
  // Anki shows one dialog per request, so never ask twice at once.
  const isReading = useRef(false)

  const read = useCallback(async (): Promise<Deck[] | undefined> => {
    if (isReading.current) return
    isReading.current = true
    try {
      await connect()
      const decks = await readDecks()
      setAnki({ state: 'ready', decks })
      return decks
    } catch (error) {
      setAnki({ state: 'problem', problem: error instanceof AnkiError ? error.problem : 'failed' })
    } finally {
      isReading.current = false
    }
  }, [])

  useEffect(() => void read(), [read])

  useEffect(() => {
    lastSync(client).then(setServer, () => {
      setMessage({ kind: 'problem', text: 'Không đọc được lần sync trước từ Supabase. Kiểm tra mạng, và migration 0018 đã chạy chưa.' })
    })
  }, [client])

  // Back from opening Anki or adding cards.
  const isUnreachable = anki.state === 'problem' && anki.problem === 'unreachable'
  const isBusy = progress !== undefined
  useEffect(() => {
    if (isBusy || (!isUnreachable && anki.state !== 'ready')) return
    const again = () => void read()
    window.addEventListener('focus', again)
    return () => window.removeEventListener('focus', again)
  }, [isBusy, isUnreachable, anki.state, read])

  function choose(next: Set<string>) {
    setChosen(next)
    setMessage(undefined)
    localStorage.setItem(storageKey(userId), JSON.stringify([...next]))
  }

  async function sync() {
    setMessage(undefined)
    setProgress('Đang đọc Anki…')
    try {
      // Read again, for cards added since the page was opened.
      const decks = (await readDecks()).filter((deck) => chosen.has(deck.name) && deck.noteIds.length > 0)
      if (decks.length === 0) {
        await read()
        setMessage({ kind: 'problem', text: 'Các deck đã chọn không còn từ nào trong Anki. Chọn lại deck nhé.' })
        return
      }
      const library = await readLibrary(decks, (done, total) => setProgress(`Đang đọc ${done}/${total} từ…`))
      setProgress('Đang gửi lên…')
      const info = await upload(client, userId, library)
      setServer(info)
      setMessage({
        kind: 'done',
        text: `Đã sync ${info.noteCount} từ. Trên iPhone, mở Randnotiz, vào Luyện tập → Đặt câu là có từ mới.`,
      })
    } catch (error) {
      if (error instanceof AnkiError) setAnki({ state: 'problem', problem: error.problem })
      else if (error instanceof TooManyWords) setMessage({ kind: 'problem', text: 'Nhiều từ quá, không gửi được một lần. Chọn ít deck hơn nhé.' })
      else setMessage({ kind: 'problem', text: 'Không gửi được lên Supabase. Từ cũ trên đó vẫn còn nguyên. Kiểm tra mạng rồi thử lại.' })
    } finally {
      setProgress(undefined)
    }
  }

  async function remove() {
    setMessage(undefined)
    setProgress('Đang xoá…')
    try {
      await removeSync(client, userId)
      setServer(null)
      setMessage({ kind: 'done', text: 'Đã xoá các từ trên Supabase. Từ đã tải về iPhone vẫn còn ở đó.' })
    } catch {
      setMessage({ kind: 'problem', text: 'Không xoá được. Kiểm tra mạng rồi thử lại.' })
    } finally {
      setProgress(undefined)
    }
  }

  const chosenIds = anki.state === 'ready' ? anki.decks.filter((d) => chosen.has(d.name)).flatMap((d) => d.noteIds) : []
  const count = new Set(chosenIds).size

  return (
    <>
      <p className="intro">Chọn deck trong Anki để luyện đặt câu trên iPhone.</p>

      {anki.state === 'connecting' && (
        <section className="card" role="status">
          <h2>Đang tìm Anki…</h2>
          <p>Nếu Anki hiện hộp thoại hỏi quyền, chọn Yes.</p>
        </section>
      )}

      {anki.state === 'problem' && (
        <section className="card" role="alert">
          <h2>{PROBLEMS[anki.problem].title}</h2>
          <p>{PROBLEMS[anki.problem].help}</p>
          <button
            className="primary"
            onClick={() => {
              setAnki({ state: 'connecting' })
              void read()
            }}
          >
            Thử lại
          </button>
        </section>
      )}

      {anki.state === 'ready' && <DeckList decks={anki.decks} chosen={chosen} disabled={isBusy} onChange={choose} />}

      {anki.state === 'ready' && (
        <div className="actions">
          <button className="primary" disabled={isBusy || count === 0} onClick={() => void sync()}>
            {progress ?? (count === 0 ? 'Chọn ít nhất một deck' : `Sync ${count} từ`)}
          </button>
        </div>
      )}

      {message && (
        <p className={`notice ${message.kind}`} role={message.kind === 'done' ? 'status' : 'alert'}>
          {message.text}
        </p>
      )}

      {server && (
        <p className="meta">
          Lần sync gần nhất: {formatTime(server.syncedAt)}, {server.noteCount} từ.{' '}
          <button className="link" disabled={isBusy} onClick={() => void remove()}>
            Xoá khỏi Supabase
          </button>
        </p>
      )}
      <p className="meta">
        Chỉ nội dung chữ trong các deck bạn chọn được gửi đi, không có ảnh, âm thanh hay lịch ôn. Mỗi lần sync thay toàn
        bộ từ của lần trước.
      </p>
    </>
  )
}

function storageKey(userId: string) {
  return `anki-decks-${userId}`
}

function storedChoice(userId: string): Set<string> {
  try {
    return new Set<string>(JSON.parse(localStorage.getItem(storageKey(userId)) ?? '[]'))
  } catch {
    return new Set()
  }
}

function formatTime(iso: string): string {
  return new Date(iso).toLocaleString('vi-VN', { dateStyle: 'short', timeStyle: 'short' })
}
