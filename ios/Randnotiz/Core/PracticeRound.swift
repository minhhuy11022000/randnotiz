import Foundation

/// A round of questions, from the first tap to the score (spec section 4). No UI and no
/// network: the screen draws `current` and sends the answers this returns.
struct PracticeRound: Sendable {
    enum Step: Sendable {
        case preposition
        case determiner
        /// Both steps are answered and the explanation shows.
        case finished
    }

    struct Item: Sendable {
        let question: PracticeQuestion
        /// Shuffled once, so the buttons keep their places.
        let prepositionOptions: [String]
        let determinerOptions: [String]
        fileprivate(set) var chosenPreposition: String?
        fileprivate(set) var chosenDeterminer: String?
        fileprivate(set) var isReported = false

        var step: Step {
            if chosenPreposition == nil { return .preposition }
            return chosenDeterminer == nil ? .determiner : .finished
        }

        /// `nil` until the step is answered.
        var prepositionCorrect: Bool? { chosenPreposition.map { $0 == question.preposition } }
        var determinerCorrect: Bool? { chosenDeterminer.map { $0 == question.determiner } }

        /// What the learner chose in both steps, for example "für den". `nil` until then.
        var chosenText: String? {
            guard let chosenPreposition, let chosenDeterminer else { return nil }
            return PracticeQuestion.joined(chosenPreposition, chosenDeterminer)
        }

        fileprivate init(question: PracticeQuestion) {
            self.question = question
            prepositionOptions = question.prepositionOptions.shuffled()
            determinerOptions = question.determinerOptions.shuffled()
        }

        /// A question answered earlier, to look at again.
        init(question: PracticeQuestion, chosenPreposition: String, chosenDeterminer: String) {
            self.init(question: question)
            self.chosenPreposition = chosenPreposition
            self.chosenDeterminer = chosenDeterminer
        }

        /// Right only when both steps were right on the first try.
        var isCorrect: Bool { prepositionCorrect == true && determinerCorrect == true }

        /// What to strike through and what to put next to it. `nil` until both steps
        /// are answered, and when both were right.
        var mistake: Mistake? {
            guard !isCorrect, let chosenPreposition, let chosenDeterminer, let chosenText else { return nil }
            // "im" and "am" cannot be split, so they are corrected as a whole.
            let canSplit = chosenText.contains(" ") && question.contraction == nil
            if canSplit, determinerCorrect == true {
                return Mistake(before: nil, wrong: chosenPreposition, right: question.preposition, after: chosenDeterminer)
            }
            if canSplit, prepositionCorrect == true {
                return Mistake(before: chosenPreposition, wrong: chosenDeterminer, right: question.determiner, after: nil)
            }
            return Mistake(before: nil, wrong: chosenText, right: question.answerText, after: nil)
        }
    }

    /// The wrong part of an answer. The part that was right stays outside the correction:
    /// "gegenüber einem" for "bei einem" is wrong "gegenüber", right "bei", after "einem".
    struct Mistake: Hashable, Sendable {
        let before: String?
        let wrong: String
        let right: String
        let after: String?
    }

    let id: UUID
    let choice: PracticeChoice
    /// A replay of missed questions. It counts for review, not for the topic score.
    let isRetry: Bool
    private(set) var items: [Item]
    private(set) var index = 0

    init(questions: [PracticeQuestion], choice: PracticeChoice, isRetry: Bool = false, id: UUID = UUID()) {
        self.id = id
        self.choice = choice
        self.isRetry = isRetry
        items = questions.map { Item(question: $0) }
    }

    /// `nil` when the round is over.
    var current: Item? { items.indices.contains(index) ? items[index] : nil }
    var isOver: Bool { current == nil }
    var isLastQuestion: Bool { index == items.count - 1 }

    // MARK: Playing

    /// The first tap counts. Later taps in this step are ignored.
    mutating func choosePreposition(_ choice: String) {
        guard current?.step == .preposition else { return }
        items[index].chosenPreposition = choice
    }

    /// Finishes the question. Returns the answer to save, or `nil` when the tap is ignored.
    mutating func chooseDeterminer(_ choice: String, at date: Date = .now, answerID: UUID = UUID()) -> PracticeAnswer? {
        guard let item = current, item.step == .determiner, let preposition = item.chosenPreposition else { return nil }
        items[index].chosenDeterminer = choice
        return PracticeAnswer(
            id: answerID,
            questionID: item.question.id,
            roundID: id,
            chosenPreposition: preposition,
            chosenDeterminer: choice,
            prepositionCorrect: preposition == item.question.preposition,
            determinerCorrect: choice == item.question.determiner,
            isRetry: isRetry,
            answeredAt: date
        )
    }

    /// Takes the finished question out of the score. Call it once the report is sent.
    mutating func markCurrentReported() {
        guard current?.step == .finished else { return }
        items[index].isReported = true
    }

    /// Goes to the next question, or ends the round after the last one.
    mutating func advance() {
        guard current?.step == .finished else { return }
        index += 1
    }

    // MARK: Result

    private var counted: [Item] { items.filter { $0.step == .finished && !$0.isReported } }

    var correctCount: Int { counted.count(where: \.isCorrect) }
    /// Answered questions without the reported ones.
    var countedCount: Int { counted.count }
    var reportedCount: Int { items.count(where: \.isReported) }
    var missed: [Item] { counted.filter { !$0.isCorrect } }

    /// A new round with only the missed questions, or `nil` when there are none.
    func retryRound(id: UUID = UUID()) -> PracticeRound? {
        let questions = missed.map(\.question)
        guard !questions.isEmpty else { return nil }
        return PracticeRound(questions: questions.shuffled(), choice: choice, isRetry: true, id: id)
    }
}
