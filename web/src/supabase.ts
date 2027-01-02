import { createClient } from '@supabase/supabase-js'

const url = import.meta.env.VITE_SUPABASE_URL
const anonKey = import.meta.env.VITE_SUPABASE_ANON_KEY

/** Supabase reports a dead sign-in link in the address. Read before the client cleans it up. */
export const signInLinkFailed = /[?#&]error(_code)?=/.test(location.search + location.hash)
/** Set when this page was opened from a sign-in link. */
export const openedFromLink = new URLSearchParams(location.search).has('code')

/** null when web/.env is missing. */
export const supabase = url && anonKey ? createClient(url, anonKey, { auth: { flowType: 'pkce' } }) : null
