import SwiftUI

/// Reports a question that seems wrong (docs/practice-screens.md, P4).
struct PracticeReportSheet: View {
    let question: PracticeQuestion
    /// Returns whether the report arrived.
    let onSend: @MainActor (PracticeReport) async -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var reason: PracticeReport.Reason?
    @State private var comment = ""
    @State private var isSending = false
    @State private var sendFailed = false

    private var report: PracticeReport? {
        reason.map { PracticeReport(questionID: question.id, reason: $0, comment: comment) }
    }

    private var canSend: Bool { report?.canBeSent == true }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button("Cancel") { dismiss() }
                    .font(Theme.Fonts.button)
                    .foregroundStyle(Theme.Colors.accent)
                    .buttonStyle(.plain)
                    .frame(minHeight: 44)
                    .disabled(isSending)
                Text("Report a problem")
                    .font(Theme.Fonts.screenTitle)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .accessibilityAddTraits(.isHeader)
                SurfaceCard {
                    Text(verbatim: question.finishedSentence)
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.primaryText)
                }
                label("What's wrong?")
                    .padding(.top, 8)
                ForEach(PracticeReport.Reason.allCases) { row($0) }
                label(reason == .other ? "Comment" : "Comment (optional)")
                    .padding(.top, 8)
                commentField
            }
            .padding(.horizontal, Theme.Spacing.screen)
            .padding(.top, 20)
            .padding(.bottom, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { sendArea }
        .background(Theme.Colors.background)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(isSending)
    }

    private func label(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(Theme.Fonts.sans(14, .medium, relativeTo: .footnote))
            .foregroundStyle(Theme.Colors.secondaryText)
    }

    private func row(_ option: PracticeReport.Reason) -> some View {
        let isSelected = option == reason
        return Button {
            reason = option
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? Theme.Colors.accent : Theme.Colors.secondaryText)
                    .accessibilityHidden(true)
                Text(title(option))
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 48)
            .practiceOptionBackground(isSelected: isSelected, fill: isSelected ? Theme.Colors.surface : .clear)
        }
        .buttonStyle(.plain)
        .disabled(isSending)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var commentField: some View {
        VStack(alignment: .trailing, spacing: 6) {
            TextField(text: $comment, axis: .vertical) { EmptyView() }
                .lineLimit(3...8)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.primaryText)
                .disabled(isSending)
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.input, style: .continuous)
                        .fill(Theme.Colors.surface)
                )
                .accessibilityLabel(Text("Comment"))
            Text(verbatim: "\(comment.unicodeScalars.count) / \(PracticeReport.commentLimit)")
                .font(Theme.Fonts.meta)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
    }

    private var sendArea: some View {
        VStack(spacing: 10) {
            if sendFailed {
                Text("Couldn't send. Try again.")
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.primaryText)
            }
            Button {
                Task { await send() }
            } label: {
                HStack(spacing: 10) {
                    if isSending {
                        ProgressView()
                            .tint(Theme.Colors.onAccent)
                    }
                    Text("Send report")
                }
            }
            .buttonStyle(.randnotizPrimary)
            .disabled(!canSend)
            .allowsHitTesting(!isSending)
        }
        .padding(.horizontal, Theme.Spacing.screen)
        .padding(.vertical, 12)
        .background(Theme.Colors.background)
    }

    private func send() async {
        guard let report, canSend else { return }
        isSending = true
        sendFailed = false
        let isSent = await onSend(report)
        isSending = false
        if isSent { dismiss() } else { sendFailed = true }
    }

    private func title(_ reason: PracticeReport.Reason) -> LocalizedStringKey {
        switch reason {
        case .wrongAnswer: "The answer is wrong"
        case .severalAnswers: "More than one answer fits"
        case .unnatural: "The sentence sounds unnatural"
        case .other: "Something else"
        }
    }
}

#Preview {
    PracticeReportSheet(question: MockPracticeData.questions[8]) { _ in true }
}
