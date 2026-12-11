import FormEngine
import SwiftUI

/// Settings: how the coach sounds and feels, the health answers, and the privacy promise in plain words,
/// with a way to delete everything.
struct SettingsView: View {
    /// Called after "Delete all my data": the app goes back to day one.
    let onDeletedAll: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var voiceCoaching = AppData.voiceCoaching
    @State private var voiceCommands = AppData.voiceCommands
    @State private var haptics = Feedback.hapticsOn
    @State private var editingAnswers = false
    @State private var confirmingDelete = false
    @State private var deleteError: String?
    @State private var equipmentVersion = 0

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Voice coaching", isOn: $voiceCoaching)
                        .onChange(of: voiceCoaching) { _, on in AppData.voiceCoaching = on }
                        .accessibilityIdentifier("settingVoiceCoaching")
                    Toggle("Voice commands", isOn: $voiceCommands)
                        .onChange(of: voiceCommands) { _, on in AppData.voiceCommands = on }
                        .accessibilityIdentifier("settingVoiceCommands")
                    Toggle("Haptics", isOn: $haptics)
                        .onChange(of: haptics) { _, on in
                            Feedback.hapticsOn = on
                            if on { Feedback.shared.play(.selection, soundOn: false) }
                        }
                        .accessibilityIdentifier("settingHaptics")
                } header: {
                    Text("Coach")
                } footer: {
                    Text("Voice commands listen for \"done\", \"next set\", \"show me\" or a number of reps, on your iPhone only.")
                }

                Section {
                    ForEach([(Equipment.pullUpBar, "Pull-up bar"), (.dipBars, "Dip bars"), (.mat, "Exercise mat")], id: \.0) { item, label in
                        Toggle(label, isOn: Binding(
                            get: { AppData.profile?.equipment?.contains(item) ?? false },
                            set: { on in
                                guard var profile = AppData.profile else { return }
                                var owned = profile.equipment ?? []
                                if on { owned.insert(item) } else { owned.remove(item) }
                                profile.equipment = owned
                                AppData.profile = profile
                                equipmentVersion += 1
                            }))
                        .id("\(item.rawValue)-\(equipmentVersion)")
                        .accessibilityIdentifier("settingEquip-\(item.rawValue)")
                    }
                } header: {
                    Text("Equipment")
                } footer: {
                    Text("Exercises that need equipment you don't have stay hidden.")
                }

                Section("Health") {
                    Button("Update health answers") { editingAnswers = true }
                        .accessibilityIdentifier("settingHealthAnswers")
                    if let profile = AppData.profile {
                        LabeledContent("Your plan", value: profile.summary)
                    }
                }

                Section {
                    NavigationLink {
                        WhatWeStoreView()
                    } label: {
                        Label("What we store", systemImage: "lock.fill")
                    }
                    .accessibilityIdentifier("settingWhatWeStore")
                    Button("Delete all my data", role: .destructive) { confirmingDelete = true }
                        .accessibilityIdentifier("settingDeleteAll")
                } header: {
                    Text("Privacy")
                } footer: {
                    Text("Video never leaves your phone. Only numbers are saved.")
                }

                Section {
                    LabeledContent("Version", value: Self.version)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("settingsDone")
                }
            }
            .confirmationDialog("Delete all your data?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete everything", role: .destructive) { deleteAll() }
                    .accessibilityIdentifier("confirmDeleteAll")
                Button("Cancel", role: .cancel) {}
                    .accessibilityIdentifier("cancelDeleteAll")
            } message: {
                Text("Your sets, progress, recordings, health answers and settings are removed from this iPhone. This can't be undone.")
            }
            .alert("Couldn't delete everything", isPresented: Binding(get: { deleteError != nil }, set: { _ in deleteError = nil })) {
                Button("OK") {}.accessibilityIdentifier("deleteErrorOK")
            } message: {
                Text(deleteError ?? "")
            }
            .sheet(isPresented: $editingAnswers) {
                OnboardingView(startAtQuestions: true) { record in
                    AppData.screening = record
                    editingAnswers = false
                }
            }
        }
        // A container: its own element, so the controls inside keep their own identifiers.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settingsView")
    }

    private func deleteAll() {
        do {
            try AppData.deleteAll()
            dismiss()
            onDeletedAll()
        } catch {
            deleteError = error.localizedDescription
        }
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "?"
        let b = info?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }
}

/// The privacy promise, in words a person reads.
struct WhatWeStoreView: View {
    var body: some View {
        List {
            Section {
                row("video.slash.fill", "No video, ever", "The camera feed is analysed on your iPhone and thrown away frame by frame. Nothing is recorded or uploaded.")
                row("number", "Numbers from each set", "Reps, clean reps, holds, range of motion, which form checks fired, and your answer to \"How did that feel?\". Used for your progress and targets.")
                row("figure.stand", "Recordings, only if you make them", "Record mode saves body-point positions (not video) so we can test the coach's accuracy. They're in Files → Dominion.")
                row("heart.text.square", "Your answers", "Your health answers and your goal, level, days and focus. They stay on this iPhone.")
                row("wifi.slash", "Nothing leaves the phone", "Dominion makes no network connections.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("What we store")
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("whatWeStore")
    }

    private func row(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: symbol).foregroundStyle(Theme.accent).frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Theme.body.weight(.semibold))
                Text(text).font(Theme.caption).foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .padding(.vertical, 4)
    }
}
