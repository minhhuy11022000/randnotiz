import Foundation
import Supabase

/// Reads `public.anki_syncs` (migration 0018), which the page in `web/` writes. Row level security
/// limits it to the user's own row.
struct SupabaseAnkiSyncService: AnkiSyncService {
    let client: SupabaseClient

    func fetch(newerThan version: String?) async throws -> AnkiSync? {
        // The words can be a few megabytes, so look at the time first.
        let latest: [AnkiSyncVersionRow] = try await client.from("anki_syncs")
            .select("synced_at")
            .limit(1)
            .execute()
            .value
        guard let latest = latest.first, latest.syncedAt != version else { return nil }
        let rows: [AnkiSyncRow] = try await client.from("anki_syncs")
            .select("synced_at,library")
            .limit(1)
            .execute()
            .value
        return rows.first.map { AnkiSync(version: $0.syncedAt, library: $0.library) }
    }
}
