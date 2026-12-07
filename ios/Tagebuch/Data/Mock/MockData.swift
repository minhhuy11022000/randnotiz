import Foundation

/// Sample German entries for the mock backend. Older entries contain more
/// mistakes, so the Trends chart shows errors going down over time.
enum MockData {
    static let userID = UUID(uuidString: "00000000-0000-0000-0000-00000000A11C")!
    static let email = "you@example.com"

    /// How many past days to seed.
    static let seededDays = 56

    static let earlyTexts = [
        "Gestern ich habe mit meine Freundin gekocht. Ich war früh im Bett, weil ich bin müde.",
        "Heute ich bin früh aufgestanden. Ich habe mit mein Bruder telefoniert und ich glaube dass er bald kommt.",
        "Heute habe ich der Mädchen aus meinem Kurs getroffen. Wir waren in der Strasse mit den Cafés.",
        "Ich freue mich über das Wochenende. Am Freitag habe ich ins Kino gegangen, weil ich bin müde.",
        "Am Samstag haben wir nach Hamburg gefahren. Ich glaube dass die Stadt sehr schön ist.",
    ]

    static let lateTexts = [
        "Heute war ich im Park und habe einen langen Spaziergang gemacht. Danach habe ich mit meine Freundin Kaffee getrunken.",
        "Ich habe den ganzen Tag gearbeitet. Am Abend habe ich ein Buch gelesen und Tee getrunken.",
        "Wir sind mit dem Fahrrad an den See gefahren. Das Wasser war kalt, aber schön.",
        "Ich glaube dass mein Deutsch besser wird. Heute habe ich zum ersten Mal ohne Wörterbuch gelesen.",
        "Am Wochenende habe ich meine Eltern besucht. Wir haben zusammen gegessen und viel gelacht.",
    ]

    /// Day offsets (days before today) with no entry. Offset 7 is empty so the
    /// current streak is 6 until today's entry is saved.
    static let skippedOffsets: Set<Int> = [7, 11, 16, 23, 24, 31, 38, 45, 46, 52]

    /// Day offsets whose correction was unavailable, to show that state in the Calendar.
    static let unavailableOffsets: Set<Int> = [12]

    /// Day offsets entered by voice. These include the "glaube dass" texts, so the
    /// missing comma is flagged as a possible voice punctuation artifact.
    static func isVoice(offset: Int) -> Bool { offset % 5 == 3 }

    static func text(forOffset offset: Int) -> String {
        let pool = offset > 28 ? earlyTexts : lateTexts
        return pool[offset % pool.count]
    }
}
