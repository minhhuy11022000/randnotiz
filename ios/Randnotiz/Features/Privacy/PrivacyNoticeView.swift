import SwiftUI

/// Holds the app back until the signed-in user has accepted the privacy notice.
/// Give it `.id(userID)` so a different account is checked again.
struct PrivacyGate<Content: View>: View {
    let onSignOut: () -> Void
    @ViewBuilder var content: Content

    @State private var model: PrivacyGateModel

    init(profiles: any ProfileRepository, onSignOut: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.onSignOut = onSignOut
        self.content = content()
        _model = State(initialValue: PrivacyGateModel(profiles: profiles))
    }

    var body: some View {
        // The ZStack keeps one identity across states, so the check runs once.
        ZStack {
            switch model.state {
            case .checking:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.Colors.background)
            case .checkFailed:
                checkFailed
            case .needsAcceptance:
                PrivacyNoticeView(model: model, onSignOut: onSignOut)
            case .accepted:
                content
            }
        }
        .task { await model.check() }
    }

    private var checkFailed: some View {
        VStack(spacing: 16) {
            GentleMessage(
                systemImage: "wifi.exclamationmark",
                message: "Couldn't load your account. Check your connection and try again."
            )
            Button("Try again") {
                Task { await model.check() }
            }
            .buttonStyle(.randnotizPrimary)
            Button("Sign out", action: onSignOut)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.secondaryText)
                .frame(minHeight: 44)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.background)
    }
}

/// A3. Privacy notice, shown once after sign-in and before the first entry can be saved.
/// It must say plainly where entries go. Do not call the journal "private".
struct PrivacyNoticeView: View {
    let model: PrivacyGateModel
    let onSignOut: () -> Void
    var policyURL: URL? = AppLinks.privacyPolicy

    private let margin: CGFloat = 24

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Before you start")
                    .font(Theme.Fonts.screenTitle)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .accessibilityAddTraits(.isHeader)
                Text("Randnotiz works best when you know where your writing goes.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .padding(.top, 8)

                points
                    .padding(.top, 32)

                if let policyURL {
                    Link("Read the full privacy policy", destination: policyURL)
                        .font(Theme.Fonts.sans(16, .medium, relativeTo: .body))
                        .foregroundStyle(Theme.Colors.accent)
                        .frame(minHeight: 44)
                        .padding(.top, 16)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, margin)
            .padding(.top, 48)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) { actions }
        .background(Theme.Colors.background)
    }

    private var points: some View {
        VStack(spacing: 0) {
            point("cloud", "Your entries are stored on our server, so they sync and stay safe if you lose your phone.")
            divider
            point("person", "The developer can access stored entries, for example to fix problems or improve corrections.")
            divider
            point("sparkles", "When you save an entry, its text is sent to an AI service to check your German.")
        }
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.Colors.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(Theme.Colors.border, lineWidth: 1)
        )
    }

    private func point(_ systemImage: String, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Image(systemName: systemImage)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.secondaryText)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(text)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 20)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.Colors.separator)
            .frame(height: 1)
    }

    private var actions: some View {
        VStack(spacing: 8) {
            if model.acceptFailed {
                Text("Couldn't save that right now. Check your connection and try again.")
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.primaryText)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                            .fill(Theme.Colors.mutedSurface)
                    )
            }
            Button {
                Task { await model.accept() }
            } label: {
                if model.isAccepting {
                    ProgressView().tint(Theme.Colors.onAccent)
                } else {
                    Text("I understand")
                }
            }
            .buttonStyle(.randnotizPrimary)
            .disabled(model.isAccepting)

            Button("Sign out", action: onSignOut)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.secondaryText)
                .frame(maxWidth: .infinity, minHeight: 44)
                .disabled(model.isAccepting)
        }
        .padding(.horizontal, margin)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Theme.Colors.background)
    }
}

#Preview("Notice") {
    PrivacyNoticeView(
        model: PrivacyGateModel(profiles: MockBackend(seeded: false)),
        onSignOut: {},
        policyURL: URL(string: "https://example.com/privacy")
    )
}

#Preview("Gate") {
    PrivacyGate(profiles: MockBackend(options: .init(latency: .milliseconds(300)), seeded: false), onSignOut: {}) {
        Text(verbatim: "App")
    }
}
