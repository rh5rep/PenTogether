import SwiftUI

struct DayEntriesView: View {
    @EnvironmentObject private var store: AppStore

    let date: Date

    private var entries: [Entry] {
        store.entries(on: date)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if entries.isEmpty {
                    Text("No entries for this day.")
                        .foregroundStyle(AppTheme.textSecondary)
                        .brandedCard()
                } else {
                    ForEach(entries) { entry in
                        EntryCardView(entry: entry)
                    }
                }
            }
            .padding(.horizontal, AppTheme.contentPadding)
            .padding(.vertical, 14)
        }
        .appScreenBackground()
        .navigationTitle(formattedDate)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AppTheme.primary, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    private var formattedDate: String {
        date.formatted(date: .abbreviated, time: .omitted)
    }
}

struct DayEntriesView_Previews: PreviewProvider {
    static var previews: some View {
        DayEntriesView(date: Date())
            .environmentObject(AppStore(inMemory: true))
    }
}
