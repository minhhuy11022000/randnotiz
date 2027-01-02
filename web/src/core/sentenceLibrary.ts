/** The words from Anki. The same JSON as SentenceLibrary in ios/Randnotiz/Core/SentenceLibrary.swift: change both together. */
export interface Library {
  noteTypes: { id: number; name: string; fields: string[] }[]
  notes: { id: string; noteType: number; deck: string; fields: string[] }[]
}
