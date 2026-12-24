import SwiftUI

/// Picks the German level (docs/practice-screens.md, P2).
struct PracticeLevelSheet: View {
    /// Returns whether the level was saved.
    let onSave: @MainActor (PracticeLevel) async -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var selected: PracticeLevel
    @State private var isSaving = false
    @State private var saveFailed = false

    init(current: PracticeLevel, onSave: @escaping @MainActor (PracticeLevel) async -> Bool) {
        self.onSave = onSave
        _selected = State(initialValue: current)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Your German level")
                    .font(Theme.Fonts.screenTitle)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .accessibilityAddTraits(.isHeader)
                Text("You can change this any time.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .padding(.bottom, 8)
                ForEach(PracticeLevel.allCases) { row($0) }
            }
            .padding(Theme.Spacing.screen)
            .padding(.top, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { saveArea }
        .background(Theme.Colors.background)
        .presentationDetents([.fraction(0.75), .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(isSaving)
    }

    private func row(_ level: PracticeLevel) -> some View {
        let isSelected = level == selected
        return Button {
            selected = level
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: level.rawValue)
                        .font(Theme.Fonts.sans(16, .semibold, relativeTo: .body))
                        .foregroundStyle(Theme.Colors.primaryText)
                    Text(description(level))
                        .font(Theme.Fonts.meta)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.Colors.accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 56)
            .practiceOptionBackground(isSelected: isSelected, fill: isSelected ? Theme.Colors.surface : .clear)
        }
        .buttonStyle(.plain)
        .disabled(isSaving)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var saveArea: some View {
        VStack(spacing: 10) {
            if saveFailed {
                Text("Couldn't save. Try again.")
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.primaryText)
            }
            Button {
                Task { await save() }
            } label: {
                HStack(spacing: 10) {
                    if isSaving {
                        ProgressView()
                            .tint(Theme.Colors.onAccent)
                    }
                    Text("Save")
                }
            }
            .buttonStyle(.randnotizPrimary)
            .allowsHitTesting(!isSaving)
        }
        .padding(.horizontal, Theme.Spacing.screen)
        .padding(.vertical, 12)
        .background(Theme.Colors.background)
    }

    private func save() async {
        isSaving = true
        saveFailed = false
        let isSaved = await onSave(selected)
        isSaving = false
        if isSaved { dismiss() } else { saveFailed = true }
    }

    private func description(_ level: PracticeLevel) -> LocalizedStringKey {
        switch level {
        case .a1: "First words and simple sentences"
        case .a2: "Everyday situations"
        case .b1: "Talking about experiences and plans"
        case .b2: "Complex topics and longer texts"
        }
    }
}

extension View {
    /// The rounded frame of a selectable row: thin border, or a stronger blue one when selected.
    func practiceOptionBackground(isSelected: Bool, fill: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
        return background(shape.fill(fill))
            .overlay(
                shape.strokeBorder(
                    isSelected ? Theme.Colors.accent : Theme.Colors.border,
                    lineWidth: isSelected ? 2 : 1
                )
            )
            .contentShape(shape)
    }
}

#Preview {
    PracticeLevelSheet(current: .a2) { _ in true }
}
