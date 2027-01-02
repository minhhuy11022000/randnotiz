import type { SupabaseClient } from '@supabase/supabase-js'
import { type FormEvent, useState } from 'react'
import { Button } from '../../components/Button'
import { Card } from '../../components/Card'
import { Notice } from '../../components/Notice'
import { openedFromLink, signInLinkFailed } from '../../lib/supabase'
import styles from './SignIn.module.css'
import { texts } from './texts'

export function SignIn({ client }: { client: SupabaseClient }) {
  const [email, setEmail] = useState('')
  const [isSending, setIsSending] = useState(false)
  const [sentTo, setSentTo] = useState<string>()
  // Still signed out after opening a link means that it didn't work.
  const [problem, setProblem] = useState(signInLinkFailed || openedFromLink ? texts.linkProblem : undefined)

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
    else if (error.code === 'otp_disabled') setProblem(texts.noAccount)
    else if (error.status === 429) setProblem(texts.tooManyLinks)
    else setProblem(texts.sendFailed)
  }

  if (sentTo) {
    return (
      <Card>
        <h2>{texts.sentTitle}</h2>
        <p>
          {texts.sentTo} <strong>{sentTo}</strong>. {texts.openInThisBrowser}
        </p>
        <Button variant="link" className={styles.otherEmail} onClick={() => setSentTo(undefined)}>
          {texts.otherEmail}
        </Button>
      </Card>
    )
  }

  return (
    <Card as="form" onSubmit={send}>
      <h2>{texts.title}</h2>
      <p>{texts.intro}</p>
      <label className={styles.label} htmlFor="email">
        {texts.email}
      </label>
      <input
        id="email"
        className={styles.input}
        type="email"
        autoComplete="email"
        required
        value={email}
        onChange={(event) => setEmail(event.target.value)}
      />
      {problem && <Notice role="alert">{problem}</Notice>}
      <Button variant="primary" className={styles.send} disabled={isSending}>
        {isSending ? texts.sending : texts.send}
      </Button>
    </Card>
  )
}
