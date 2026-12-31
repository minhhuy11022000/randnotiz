import Foundation

extension SentenceStore {
    /// A few words in two decks, for previews.
    static var preview: SentenceStore {
        var library = SentenceLibrary()
        let notes = [
            ("Deutsch::Vokabeln", "die Verstärkung", "das Stärkermachen von etwas (reinforcement)"),
            ("Deutsch::Vokabeln", "locken", "jemanden mit etwas Schönem anziehen (to lure)"),
            ("Deutsch::Redewendung", "jemandem aus dem Weg gehen", "den Kontakt vermeiden (to avoid sb)"),
            ("Deutsch::Redewendung", "die Weichen stellen", "etwas früh entscheiden (to set the course)"),
            ("Deutsch::Vokabeln", "der Vorschlag", "eine Idee für andere (suggestion)"),
            ("Deutsch::Vokabeln", "reichhaltig", "mit viel Auswahl (rich, varied)"),
        ]
        library.add(
            AnkiPackage(
                noteTypes: [.init(id: 1, name: "Vokabel", fields: ["Wort", "Bedeutung"])],
                notes: notes.enumerated().map { index, note in
                    .init(guid: "preview-\(index)", noteType: 1, deck: note.0, fields: [note.1, note.2])
                }
            ),
            isWholeCollection: true
        )
        return SentenceStore(
            directory: .temporaryDirectory.appending(path: "sentences-preview-\(UUID().uuidString)"),
            initial: (library, SentenceProgress(decks: ["Deutsch::Vokabeln"]))
        )
    }
}
