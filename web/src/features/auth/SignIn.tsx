import type { SupabaseClient } from '@supabase/supabase-js'
import { type FormEvent, useState } from 'react'
import { openedFromLink, signInLinkFailed } from '../../lib/supabase'

const LINK_PROBLEM =
  'Link đăng nhập không dùng được. Có thể link đã hết hạn, hoặc được mở ở trình duyệt khác với nơi bạn gửi. Gửi link mới nhé.'

export function SignIn({ client }: { client: SupabaseClient }) {
  const [email, setEmail] = useState('')
  const [isSending, setIsSending] = useState(false)
  const [sentTo, setSentTo] = useState<string>()
  // Still signed out after opening a link means that it didn't work.
  const [problem, setProblem] = useState(signInLinkFailed || openedFromLink ? LINK_PROBLEM : undefined)

  async function send(event: FormEvent) {
    event.preventDefault()
    setIsSending(true)
    setProblem(undefined)
    const { error } = await client.auth.signInWithOtp({
      email: email.trim(),
      // Accounts are made in the app, where people first accept the privacy notice.
      options: { emailRedirectTo: location.origin, shouldCreateUser: false },
    })
    setIsSending(false)
    if (!error) setSentTo(email.trim())
    else if (error.code === 'otp_disabled') setProblem('Chưa có tài khoản với email này. Dùng đúng email bạn đăng nhập trong app.')
    else if (error.status === 429) setProblem('Bạn vừa xin nhiều link quá. Đợi một lúc rồi thử lại.')
    else setProblem('Không gửi được link. Kiểm tra email và kết nối mạng rồi thử lại.')
  }

  if (sentTo) {
    return (
      <section className="card">
        <h2>Kiểm tra hộp thư</h2>
        <p>
          Link đăng nhập đã gửi tới <strong>{sentTo}</strong>. Mở link đó bằng chính trình duyệt này.
        </p>
        <button className="link" onClick={() => setSentTo(undefined)}>
          Dùng email khác
        </button>
      </section>
    )
  }

  return (
    <form className="card" onSubmit={send}>
      <h2>Đưa từ trong Anki sang iPhone</h2>
      <p>Đăng nhập bằng email bạn dùng trong app Randnotiz.</p>
      <label htmlFor="email">Email</label>
      <input
        id="email"
        type="email"
        autoComplete="email"
        required
        value={email}
        onChange={(event) => setEmail(event.target.value)}
      />
      {problem && <p className="notice" role="alert">{problem}</p>}
      <button className="primary" disabled={isSending}>
        {isSending ? 'Đang gửi…' : 'Gửi link đăng nhập'}
      </button>
    </form>
  )
}
