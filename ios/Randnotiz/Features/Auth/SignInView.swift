import SwiftUI

/// A2. Sign in with an email magic link.
/// States: default, email invalid, sending, link sent, network error.
struct SignInView: View {
    let auth: AuthModel

    @State private var email = ""
    @State private var phase = Phase.editing
    @State private var showsInvalidEmail = false
    @FocusState private var emailFocused: Bool

    enum Phase: Equatable {
        case editing
        case sending
        case sent(to: String)
        case failed
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: "Randnotiz")
                        .font(Theme.Fonts.serif(32, relativeTo: .largeTitle))
                        .foregroundStyle(Theme.Colors.primaryText)
                    Text("Write one entry a day in German. Get gentle corrections in the margin.")
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .padding(.top, 48)

                if let linkError = auth.linkError {
                    message(LocalizedStringKey(linkError))
                }

                if case .sent(let address) = phase {
                    sentCard(address)
                } else {
                    form
                }
            }
            .padding(Theme.Spacing.screen)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Theme.Colors.background)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Email")
                .font(Theme.Fonts.sans(14, .semibold, relativeTo: .subheadline))
                .foregroundStyle(Theme.Colors.primaryText)
            TextField("you@example.com", text: $email)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.primaryText)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.send)
                .focused($emailFocused)
                .onSubmit(send)
                .onChange(of: email) { showsInvalidEmail = false }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.input, style: .continuous)
                        .fill(Theme.Colors.surface)
                )
                .disabled(phase == .sending)

            if showsInvalidEmail {
                Text("That doesn't look like an email address yet.")
                    .font(Theme.Fonts.meta)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
            if phase == .failed {
                message("Couldn't send the link right now. Check your connection and try again.")
            }

            Button(action: send) {
                if phase == .sending {
                    ProgressView().tint(Theme.Colors.onAccent)
                } else {
                    Text("Send link")
                }
            }
            .buttonStyle(.randnotizPrimary)
            .disabled(email.trimmingCharacters(in: .whitespaces).isEmpty || phase == .sending)
            .padding(.top, 8)

            Text("We'll email you a sign-in link. Open it on this iPhone. No password needed.")
                .font(Theme.Fonts.meta)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
    }

    private func sentCard(_ address: String) -> some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                Label("Check your inbox", systemImage: "envelope")
                    .font(Theme.Fonts.sectionTitle)
                    .foregroundStyle(Theme.Colors.primaryText)
                Text("We sent a link to \(address). Open it on this iPhone to sign in.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.secondaryText)
                Button("Use a different email") {
                    phase = .editing
                    emailFocused = true
                }
                .font(Theme.Fonts.button)
                .foregroundStyle(Theme.Colors.accent)
                .padding(.top, 4)
            }
        }
    }

    private func message(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(Theme.Fonts.meta)
            .foregroundStyle(Theme.Colors.primaryText)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                    .fill(Theme.Colors.mutedSurface)
            )
    }

    private func send() {
        let address = email.trimmingCharacters(in: .whitespaces)
        guard AuthModel.looksLikeEmail(address) else {
            showsInvalidEmail = true
            return
        }
        phase = .sending
        auth.linkError = nil
        Task {
            do {
                try await auth.sendMagicLink(to: address)
                phase = .sent(to: address)
            } catch {
                phase = .failed
            }
        }
    }
}

#Preview {
    if let config = SupabaseConfig(info: ["SUPABASE_URL": "https://example.supabase.co", "SUPABASE_ANON_KEY": "preview"]) {
        SignInView(auth: AuthModel(client: config.makeClient()))
    }
}
