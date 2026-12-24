import SwiftUI

/// F1. Settings. Reminder, dictation and plan values are local placeholders until
/// Supabase profiles are wired up.
struct SettingsView: View {
    @Environment(\.services) private var services
    @Environment(\.auth) private var auth

    @State private var remindersOn = false
    @State private var reminderTime = Calendar.current.date(from: DateComponents(hour: 20)) ?? .now
    @State private var dictationOn = true
    @State private var confirmsDelete = false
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

                Section {
                    Toggle("Daily reminder", isOn: $remindersOn)
                    if remindersOn {
                        DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    }
                } header: {
                    Text("Reminders")
                } footer: {
                    Text("A gentle nudge to write. Notifications are set up in a later update.")
                }

                Section("Dictation") {
                    Toggle("Dictation", isOn: $dictationOn)
                    LabeledContent("Language") { Text("German") }
                }

                Section("Account") {
                    if let auth {
                        LabeledContent("Email", value: auth.email ?? "—")
                        Button("Sign out") {
                            Task { await auth.signOut() }
                        }
                    } else {
                        LabeledContent("Email", value: MockData.email)
                        Button("Sign out") {}
                            .disabled(true)
                    }
                    Button("Delete account", role: .destructive) { confirmsDelete = true }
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
                Button("Delete account", role: .destructive) {}
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This deletes all entries, corrections and your profile. It can't be undone.")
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

    private func applyMockOptions() {
        guard let backend = services.mockBackend else { return }
        let options = mockOptions
        Task { await backend.setOptions(options) }
    }
}

#Preview {
    SettingsView()
}
