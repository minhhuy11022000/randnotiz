import type { Session, SupabaseClient } from '@supabase/supabase-js'
import { useCallback, useEffect, useState } from 'react'

/** The signed-in person. `session` is undefined until the stored session has been read. */
export function useSession(client: SupabaseClient) {
  const [session, setSession] = useState<Session | null>()

  useEffect(() => {
    const { data } = client.auth.onAuthStateChange((_, session) => setSession(session))
    return () => data.subscription.unsubscribe()
  }, [client])

  // Only in this browser, so the iPhone stays signed in.
  const signOut = useCallback(() => client.auth.signOut({ scope: 'local' }), [client])

  return { session, signOut }
}
