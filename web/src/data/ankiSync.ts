import type { SupabaseClient } from '@supabase/supabase-js'
import type { Library } from '../core/sentenceLibrary'

/** The database refuses more than 12 MB, counted with the extra spaces of jsonb (migration 0018). */
export const MAX_LIBRARY_BYTES = 8 * 1024 * 1024

export class TooManyWords extends Error {}

export interface SyncInfo {
  syncedAt: string
  noteCount: number
}

/** The words synced from the computer, in `public.anki_syncs`. Row level security limits it to the user's own row. */
export interface AnkiSyncRepository {
  /** What the server has now, or null before the first sync. */
  lastSync(): Promise<SyncInfo | null>
  /** Replaces the words on the server with these. Throws TooManyWords before sending too much. */
  upload(library: Library): Promise<SyncInfo>
  remove(): Promise<void>
}

export function isTooLarge(library: Library): boolean {
  return new Blob([JSON.stringify(library)]).size > MAX_LIBRARY_BYTES
}

export function supabaseAnkiSync(client: SupabaseClient, userId: string): AnkiSyncRepository {
  return {
    async lastSync() {
      const { data, error } = await client.from('anki_syncs').select('synced_at, note_count').maybeSingle()
      if (error) throw error
      return data && { syncedAt: data.synced_at, noteCount: data.note_count }
    },

    async upload(library) {
      if (isTooLarge(library)) throw new TooManyWords()
      const { data, error } = await client
        .from('anki_syncs')
        .upsert({ user_id: userId, library }, { onConflict: 'user_id' })
        .select('synced_at, note_count')
        .single()
      if (error) throw error
      return { syncedAt: data.synced_at, noteCount: data.note_count }
    },

    async remove() {
      const { error } = await client.from('anki_syncs').delete().eq('user_id', userId)
      if (error) throw error
    },
  }
}
