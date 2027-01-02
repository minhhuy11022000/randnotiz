import type { SupabaseClient } from '@supabase/supabase-js'
import { useMemo } from 'react'
import { Button } from '../components/Button'
import { Card } from '../components/Card'
import { supabaseAnkiSync } from '../data/ankiSync'
import { SyncPage } from '../features/anki-sync/SyncPage'
import { SignIn } from '../features/auth/SignIn'
import { useSession } from '../features/auth/useSession'
import { supabase } from '../lib/supabase'
import styles from './App.module.css'
import { texts } from './texts'

export function App() {
  return (
    <main className={styles.main}>
      <h1>{texts.name}</h1>
      {supabase ? <Account client={supabase} /> : <MissingConfig />}
    </main>
  )
}

function Account({ client }: { client: SupabaseClient }) {
  const { session, signOut } = useSession(client)
  const userId = session?.user.id
  const server = useMemo(() => (userId ? supabaseAnkiSync(client, userId) : undefined), [client, userId])

  if (session === undefined) return null
  if (session === null || !server) return <SignIn client={client} />
  return (
    <>
      <SyncPage key={session.user.id} server={server} userId={session.user.id} />
      <footer className={styles.footer}>
        <span>{session.user.email}</span>
        <Button variant="link" onClick={() => void signOut()}>
          {texts.signOut}
        </Button>
      </footer>
    </>
  )
}

/** Only developers see this, so it stays in the code. */
function MissingConfig() {
  return (
    <Card>
      <h2>{texts.missingConfigTitle}</h2>
      <p>
        Chép <code>web/.env.example</code> thành <code>web/.env</code>, điền URL và anon key của project
        Supabase, rồi chạy lại <code>npm run dev</code>.
      </p>
    </Card>
  )
}
