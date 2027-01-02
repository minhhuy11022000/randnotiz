import type { Session, SupabaseClient } from '@supabase/supabase-js'
import { useEffect, useState } from 'react'
import { SignIn } from '../features/auth/SignIn'
import { SyncPage } from '../features/anki-sync/SyncPage'
import { supabase } from '../lib/supabase'

export function App() {
  return (
    <main>
      <h1>Randnotiz</h1>
      {supabase ? <Account client={supabase} /> : <MissingConfig />}
    </main>
  )
}

function Account({ client }: { client: SupabaseClient }) {
  // undefined until the stored session has been read.
  const [session, setSession] = useState<Session | null>()

  useEffect(() => {
    const { data } = client.auth.onAuthStateChange((_, session) => setSession(session))
    return () => data.subscription.unsubscribe()
  }, [client])

  if (session === undefined) return null
  if (session === null) return <SignIn client={client} />
  return (
    <>
      <SyncPage key={session.user.id} client={client} userId={session.user.id} />
      <footer>
        <span>{session.user.email}</span>
        {/* Only here, so the iPhone stays signed in. */}
        <button className="link" onClick={() => void client.auth.signOut({ scope: 'local' })}>
          Đăng xuất
        </button>
      </footer>
    </>
  )
}

function MissingConfig() {
  return (
    <section className="card">
      <h2>Chưa có cấu hình Supabase</h2>
      <p>
        Chép <code>web/.env.example</code> thành <code>web/.env</code>, điền URL và anon key của project
        Supabase, rồi chạy lại <code>npm run dev</code>.
      </p>
    </section>
  )
}
