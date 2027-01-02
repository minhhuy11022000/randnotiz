import type { Library } from '../core/sentenceLibrary'
import { type AnkiSyncRepository, isTooLarge, type SyncInfo, TooManyWords } from './ankiSync'

/** Keeps the synced words in memory, for tests. */
export class FakeAnkiSync implements AnkiSyncRepository {
  library: Library | null = null
  /** Every call fails, like without a connection. */
  isFailing = false
  private syncs = 0

  async lastSync(): Promise<SyncInfo | null> {
    this.check()
    return this.library && this.info(this.library)
  }

  async upload(library: Library): Promise<SyncInfo> {
    if (isTooLarge(library)) throw new TooManyWords()
    this.check()
    this.library = library
    this.syncs += 1
    return this.info(library)
  }

  async remove(): Promise<void> {
    this.check()
    this.library = null
  }

  private info(library: Library): SyncInfo {
    return { syncedAt: String(this.syncs), noteCount: library.notes.length }
  }

  private check() {
    if (this.isFailing) throw new Error('offline')
  }
}
