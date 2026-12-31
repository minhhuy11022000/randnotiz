import Foundation

extension Calendar {
    /// Counts calendar days, so texts that change daily can take turns. Never negative.
    func dayNumber(of date: Date) -> Int {
        let start = startOfDay(for: Date(timeIntervalSince1970: 0))
        return max(0, dateComponents([.day], from: start, to: startOfDay(for: date)).day ?? 0)
    }
}

/// A small question to write about. Each day has its own, so the reminder doesn't get
/// boring. The reminder and the empty page in Today show the same one.
struct WritingPrompt: Equatable, Sendable {
    /// German in every interface language, like the entry itself.
    let question: String
    /// The line below it in the reminder. The English text, which is also the key in
    /// `Localizable.xcstrings`. English and Vietnamese repeat the question's meaning.
    let invitation: String

    /// The question of the day. All of them come up before one repeats.
    static func of(_ date: Date, calendar: Calendar) -> WritingPrompt {
        all[calendar.dayNumber(of: date) % all.count]
    }

    static let all: [WritingPrompt] = [
        .init(
            question: "Wie war dein Tag?",
            invitation: "How was your day? A few sentences are enough."
        ),
        .init(
            question: "Was hast du heute gelernt?",
            invitation: "What did you learn today? Write it down before you forget it."
        ),
        .init(
            question: "Was hast du heute gegessen?",
            invitation: "What did you eat today? Even a plain lunch makes a good entry."
        ),
        .init(
            question: "Worüber hast du heute gelacht?",
            invitation: "What made you laugh today? Tell it in German."
        ),
        .init(
            question: "Mit wem hast du heute gesprochen?",
            invitation: "Who did you talk to today, and what about?"
        ),
        .init(
            question: "Was war heute schwierig?",
            invitation: "What was hard today? Writing it down can help."
        ),
        .init(
            question: "Was war heute dein schönster Moment?",
            invitation: "What was your best moment today? Keep it in two or three sentences."
        ),
        .init(
            question: "Wie ist das Wetter heute?",
            invitation: "What's the weather like today? An easy way to start."
        ),
        .init(
            question: "Was hast du morgen vor?",
            invitation: "What are your plans for tomorrow? Good practice for the future tense."
        ),
        .init(
            question: "Welches neue Wort kennst du seit heute?",
            invitation: "Which new word did you meet today? Use it in a sentence."
        ),
        .init(
            question: "Wo warst du heute?",
            invitation: "Where were you today? Describe one place."
        ),
        .init(
            question: "Wofür bist du heute dankbar?",
            invitation: "What are you thankful for today? One small thing is enough."
        ),
        .init(
            question: "Was hat dich heute überrascht?",
            invitation: "What surprised you today? Your notebook is curious."
        ),
        .init(
            question: "Wie fühlst du dich gerade?",
            invitation: "How do you feel right now? Start with “Ich bin …”."
        ),
        .init(
            question: "Was hast du heute gehört oder gelesen?",
            invitation: "What did you listen to or read today? Say if you liked it."
        ),
        .init(
            question: "Was möchtest du heute noch machen?",
            invitation: "What else would you like to do today? Writing counts too."
        ),
        .init(
            question: "Was hast du heute zum ersten Mal gemacht?",
            invitation: "Did you do something for the first time today? If not, make something up."
        ),
        .init(
            question: "Was würdest du heute anders machen?",
            invitation: "What would you do differently today? A good chance to use “würde”."
        ),
        .init(
            question: "Worauf freust du dich?",
            invitation: "What are you looking forward to? Tell your notebook."
        ),
        .init(
            question: "Was hast du heute gekauft?",
            invitation: "Did you buy anything today? A shopping list is a start too."
        ),
        .init(
            question: "Kannst du deinen Tag in drei Sätzen erzählen?",
            invitation: "Can you tell your day in three sentences? Try it."
        ),
    ]
}
