import type { SupabaseClient } from '@supabase/supabase-js'
import type { Library } from '../features/anki-sync/anki'

/** The database refuses more than 12 MB, counted with the extra spaces of jsonb (migration 0018). */
export const MAX_LIBRARY_BYTES = 8 * 1024 * 1024

export class TooManyWords extends Error {}

export interface SyncInfo {
  syncedAt: string
  noteCount: number
}

/** What the server has now, or null before the first sync. */
export async function lastSync(client: SupabaseClient): Promise<SyncInfo | null> {
  const { data, error } = await client.from('anki_syncs').select('synced_at, note_count').maybeSingle()
  if (error) throw error
  return data && { syncedAt: data.synced_at, noteCount: data.note_count }
}

/** Replaces the words on the server with these. */
export async function upload(client: SupabaseClient, userId: string, library: Library): Promise<SyncInfo> {
  if (new Blob([JSON.stringify(library)]).size > MAX_LIBRARY_BYTES) throw new TooManyWords()
  const { data, error } = await client
    .from('anki_syncs')
    .upsert({ user_id: userId, library }, { onConflict: 'user_id' })
    .select('synced_at, note_count')
    .single()
  if (error) throw error
  return { syncedAt: data.synced_at, noteCount: data.note_count }
}

export async function removeSync(client: SupabaseClient, userId: string): Promise<void> {
  const { error } = await client.from('anki_syncs').delete().eq('user_id', userId)
  if (error) throw error
}
