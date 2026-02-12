import SwiftUI

struct SettingsScreen: View {
    @ObservedObject var viewModel: SettingsViewModel
    @ObservedObject var authViewModel: AuthViewModel

    var body: some View {
        Form {
            Section("Notifications") {
                Toggle("Enable reminders", isOn: $viewModel.settings.enabled)

                DatePicker(
                    "Reminder time",
                    selection: $viewModel.settings.reminderTime,
                    displayedComponents: .hourAndMinute
                )

                MultiWeekdayPicker(selection: $viewModel.settings.reminderDays)

                DatePicker("Quiet start", selection: Binding($viewModel.settings.quietStart, replacingNilWith: Date()), displayedComponents: .hourAndMinute)
                DatePicker("Quiet end", selection: Binding($viewModel.settings.quietEnd, replacingNilWith: Date()), displayedComponents: .hourAndMinute)

                PrimaryButton(title: "Save", isLoading: viewModel.isSaving) {
                    Task { await viewModel.saveSettings() }
                }
            }

            Section("Onboarding") {
                Text("You can restart the tutorial from the home screen overlay after sign in.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Account") {
                Button("Sign Out", role: .destructive) {
                    Task { await authViewModel.signOut() }
                }
            }

            if let error = viewModel.errorMessage {
                Section {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .appBackground()
        .navigationTitle("Settings")
        .task {
            await viewModel.loadSettings()
        }
    }
}

struct MultiWeekdayPicker: View {
    @Binding var selection: [Int]

    private let days: [(Int, String)] = [
        (1, "Sun"), (2, "Mon"), (3, "Tue"), (4, "Wed"), (5, "Thu"), (6, "Fri"), (7, "Sat")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Reminder days")
                .font(.subheadline.weight(.semibold))

            HStack {
                ForEach(days, id: \.0) { day in
                    Button(day.1) {
                        if selection.contains(day.0) {
                            selection.removeAll { $0 == day.0 }
                        } else {
                            selection.append(day.0)
                            selection.sort()
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(selection.contains(day.0) ? AppTheme.secondary : AppTheme.accent.opacity(0.35))
                    .foregroundStyle(selection.contains(day.0) ? .white : AppTheme.primary)
                    .clipShape(Capsule())
                }
            }
        }
    }
}

private extension Binding {
    init(_ source: Binding<Value?>, replacingNilWith defaultValue: Value) {
        self.init(
            get: { source.wrappedValue ?? defaultValue },
            set: { source.wrappedValue = $0 }
        )
    }
}
