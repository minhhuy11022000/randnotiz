import SwiftUI

/// F1. Settings. The plan value is a placeholder until subscriptions exist.
/// Dictation comes with Phase 5.
struct SettingsView: View {
    @Environment(\.services) private var services
    @Environment(\.auth) private var auth
    @Environment(\.writingReminder) private var writingReminder
    @Environment(\.practiceReminder) private var practiceReminder

    @State private var confirmsDelete = false
    @State private var isDeleting = false
    @State private var showsDeleteError = false
    @State private var mockOptions = MockBackend.Options()
    @AppStorage(AppearanceMode.storageKey) private var appearance: AppearanceMode = .system
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .deviceDefault()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Language", selection: $language) {
                        ForEach(AppLanguage.allCases) { option in
                            Text(verbatim: option.nativeName).tag(option)
                        }
                    }
                } header: {
                    Text("Interface language")
                } footer: {
                    Text("New corrections are explained in this language too.")
                }

                Section {
                    Picker("Theme", selection: $appearance) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Appearance")
                } footer: {
                    Text("System follows your device's light or dark setting.")
                }

                if let writingReminder, let practiceReminder {
                    ReminderSection(writing: writingReminder, practice: practiceReminder)
                }

                Section("Account") {
                    if let auth {
                        LabeledContent("Email", value: auth.email ?? "—")
                        Button("Sign out") {
                            Task { await auth.signOut() }
                        }
                        .disabled(isDeleting)
                    } else {
                        LabeledContent("Email", value: MockData.email)
                        Button("Sign out") {}
                            .disabled(true)
                    }
                    Button(role: .destructive) {
                        confirmsDelete = true
                    } label: {
                        HStack {
                            Text("Delete account")
                            if isDeleting {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    // Mock data has no account to delete.
                    .disabled(auth == nil || isDeleting)
                }

                Section("Privacy") {
                    LabeledContent("What is stored") { Text("Entries and corrections") }
                    Text("Your entries are stored on our server. When you save, the text is sent to an AI service for correction.")
                        .font(Theme.Fonts.meta)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }

                Section("Subscription") {
                    LabeledContent("Plan") { Text("Free") }
                }

                if services.mockBackend != nil {
                    developerSection
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Colors.background)
            .tint(Theme.Colors.accent)
            .navigationTitle("Settings")
            .confirmationDialog(
                "Delete your account?",
                isPresented: $confirmsDelete,
                titleVisibility: .visible
            ) {
                Button("Delete account", role: .destructive) { deleteAccount() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This deletes all entries, corrections and your profile. It can't be undone.")
            }
            .alert("Couldn't delete your account", isPresented: $showsDeleteError) {
                Button("Close", role: .cancel) {}
            } message: {
                Text("Check your connection and try again.")
            }
        }
        .task {
            if let backend = services.mockBackend {
                mockOptions = await backend.options
            }
        }
        .onChange(of: mockOptions.simulateSaveFailure) { applyMockOptions() }
        .onChange(of: mockOptions.simulateCorrectionUnavailable) { applyMockOptions() }
        .onChange(of: mockOptions.simulatePracticeOffline) { applyMockOptions() }
        .onChange(of: mockOptions.simulateNoPracticeQuestions) { applyMockOptions() }
    }

    /// Switches for trying every screen state while running on mock data.
    private var developerSection: some View {
        Section {
            Toggle("Simulate save failure", isOn: $mockOptions.simulateSaveFailure)
            Toggle("Simulate correction unavailable", isOn: $mockOptions.simulateCorrectionUnavailable)
            Toggle("Simulate practice offline", isOn: $mockOptions.simulatePracticeOffline)
            Toggle("Simulate no practice questions", isOn: $mockOptions.simulateNoPracticeQuestions)
        } header: {
            Text("Developer (mock data)")
        } footer: {
            Text("Data is in memory and resets when the app restarts.")
        }
    }

    /// On success the app goes back to the sign-in screen by itself.
    private func deleteAccount() {
        guard let auth, !isDeleting else { return }
        isDeleting = true
        Task {
            do {
                try await auth.deleteAccount()
            } catch {
                showsDeleteError = true
            }
            isDeleting = false
        }
    }

    private func applyMockOptions() {
        guard let backend = services.mockBackend else { return }
        let options = mockOptions
        Task { await backend.setOptions(options) }
    }
}

#Preview {
    SettingsView()
}
