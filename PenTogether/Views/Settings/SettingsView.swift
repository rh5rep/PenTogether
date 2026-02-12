import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore

    @State private var profileDisplayName = ""
    @State private var selectedAvatarImages: [UIImage] = []
    @State private var showAvatarPicker = false

    @State private var reminderEnabled = false
    @State private var reminderCadence: ReminderSettings.Cadence = .daily
    @State private var reminderTime: Date = Date()
    @State private var selectedWeekdays: Set<Int> = [2]
    @State private var autoSyncInterval: Int = 30

    @State private var exportURL: URL?
    @State private var showShareSheet = false
    @State private var showDeleteConfirmation = false
    @State private var showResetRemoteConfirmation = false
    @AppStorage("appearanceMode") private var appearanceMode = AppAppearanceMode.system.rawValue

    private let exportService: ExportService = LocalExportService()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.contentSpacing) {
                    AppHeaderView(subtitle: "Configure reminders and local data")

                    if store.usesSupabase {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Profile")
                                .font(.headline)
                                .foregroundStyle(AppTheme.primary)

                            HStack(spacing: 12) {
                                profileAvatarPreview
                                Button("Choose Avatar") {
                                    showAvatarPicker = true
                                }
                                .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                            }

                            BrandedTextField(placeholder: "Display name", text: $profileDisplayName)

                            Button("Save Profile") {
                                store.updateCurrentUserProfile(
                                    displayName: profileDisplayName,
                                    avatarImage: selectedAvatarImages.first
                                )
                                selectedAvatarImages.removeAll()
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        }
                        .brandedCard()

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Account")
                                .font(.headline)
                                .foregroundStyle(AppTheme.primary)

                            if let email = store.currentUserEmail {
                                Text(email)
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }

                            Button("Log Out", role: .destructive) {
                                store.signOut()
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        }
                        .brandedCard()
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Reminder Notifications")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)

                        Toggle("Enable reminders", isOn: $reminderEnabled)
                            .tint(AppTheme.primary)

                        Picker("Cadence", selection: $reminderCadence) {
                            ForEach(ReminderSettings.Cadence.allCases) { cadence in
                                Text(cadence.displayName).tag(cadence)
                            }
                        }
                        .pickerStyle(.segmented)

                        if reminderCadence == .selectedDays {
                            Text("Days")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44)), count: 4), spacing: 8) {
                                ForEach(1...7, id: \.self) { day in
                                    Button(weekdayShortLabel(for: day)) {
                                        toggleWeekday(day)
                                    }
                                    .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                                    .opacity(selectedWeekdays.contains(day) ? 1.0 : 0.45)
                                }
                            }
                        }

                        DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)

                        Button("Save Reminder Settings") {
                            saveReminder()
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                    .brandedCard()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Data Management")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)

                        if store.usesSupabase {
                            HStack(alignment: .top, spacing: 8) {
                                Circle()
                                    .fill(store.isSupabaseConnected ? Color.green : Color.orange)
                                    .frame(width: 8, height: 8)
                                    .padding(.top, 5)

                                Text(store.supabaseStatus)
                                    .font(.footnote)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }

                            Button("Sync from Supabase") {
                                store.refreshFromSupabase()
                            }
                            .buttonStyle(PrimaryButtonStyle())

                            Picker("Auto Sync", selection: $autoSyncInterval) {
                                Text("Off").tag(0)
                                Text("15s").tag(15)
                                Text("30s").tag(30)
                                Text("60s").tag(60)
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: autoSyncInterval) { _, newValue in
                                store.updateAutoSyncInterval(seconds: newValue)
                            }

                            Text("Auto sync is best at 30-60 seconds during prototyping.")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)

                            Button("Reset Supabase Prototype Data", role: .destructive) {
                                showResetRemoteConfirmation = true
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        } else {
                            Text("Supabase not configured. Add keys in Info.plist to enable cloud sync.")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        Button("Export All Entries") {
                            exportEntries()
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(store.entries.isEmpty)

                        Button("Erase Local Entries", role: .destructive) {
                            showDeleteConfirmation = true
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(store.entries.isEmpty)

                        Text("Export generates a PDF of entries and opens the share sheet.")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .brandedCard()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Appearance")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)

                        Picker("Theme", selection: $appearanceMode) {
                            ForEach(AppAppearanceMode.allCases) { mode in
                                Text(mode.title).tag(mode.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)

                        Text("Choose System, Light, or Dark. Changes apply immediately.")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .brandedCard()
                }
                .padding(.horizontal, AppTheme.contentPadding)
                .padding(.vertical, 14)
            }
            .appScreenBackground()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.primary, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .onAppear {
                loadReminderState()
                profileDisplayName = store.currentUserProfile?.displayName ?? ""
                autoSyncInterval = store.autoSyncIntervalSeconds
            }
            .onChange(of: store.currentUserProfile?.displayName) { _, newName in
                if profileDisplayName.isEmpty {
                    profileDisplayName = newName ?? ""
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let exportURL {
                    ShareSheetView(activityItems: [exportURL])
                }
            }
            .sheet(isPresented: $showAvatarPicker) {
                PhotoPickerView(pickedImages: $selectedAvatarImages)
            }
            .alert("Erase local entries?", isPresented: $showDeleteConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Erase", role: .destructive) {
                    store.clearAllEntries()
                }
            } message: {
                Text("This removes saved entries and image scans from this device.")
            }
            .alert("Reset Supabase data?", isPresented: $showResetRemoteConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    store.resetAllSupabaseData()
                }
            } message: {
                Text("This will clear shared prototype tables for all users. Auth users are kept.")
            }
        }
    }

    private func loadReminderState() {
        let settings = store.reminderSettings
        reminderEnabled = settings.enabled
        reminderCadence = settings.cadence
        reminderTime = settings.timeOfDay
        selectedWeekdays = Set(settings.selectedWeekdays)
    }

    private func saveReminder() {
        let settings = ReminderSettings(
            id: store.reminderSettings.id,
            cadence: reminderCadence,
            timeOfDay: reminderTime,
            enabled: reminderEnabled,
            selectedWeekdays: Array(selectedWeekdays).sorted()
        )

        store.updateReminderSettings(settings)
        NotificationService.shared.requestAuthorization { granted in
            guard granted else { return }
            if settings.enabled {
                NotificationService.shared.scheduleReminder(reminderSettings: settings)
            } else {
                NotificationService.shared.cancelReminder()
            }
        }
    }

    private func exportEntries() {
        exportURL = exportService.exportEntries(entries: store.entries)
        showShareSheet = exportURL != nil
    }

    private func weekdayShortLabel(for weekday: Int) -> String {
        Calendar.current.shortWeekdaySymbols[(weekday - 1).clamped(to: 0...6)]
    }

    private func toggleWeekday(_ weekday: Int) {
        if selectedWeekdays.contains(weekday) {
            if selectedWeekdays.count > 1 {
                selectedWeekdays.remove(weekday)
            }
        } else {
            selectedWeekdays.insert(weekday)
        }
    }

    private var profileAvatarPreview: some View {
        SwiftUI.Group {
            if let selected = selectedAvatarImages.first {
                Image(uiImage: selected)
                    .resizable()
                    .scaledToFill()
            } else if let avatarURL = store.currentUserProfile?.avatarURL {
                AsyncImage(url: avatarURL) { phase in
                    switch phase {
                    case let .success(image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(AppTheme.secondary)
                    }
                }
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(AppTheme.secondary)
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(Circle())
        .overlay(Circle().stroke(AppTheme.fieldBorder, lineWidth: 1))
    }
}

private extension Comparable {
    func clamped(to limits: ClosedRange<Self>) -> Self {
        min(max(self, limits.lowerBound), limits.upperBound)
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SwiftUI.Group {
            SettingsView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.light)
                .previewDisplayName("Settings Light")

            SettingsView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.dark)
                .previewDisplayName("Settings Dark")
        }
    }
}
