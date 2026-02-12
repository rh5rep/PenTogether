import SwiftUI
import UIKit

struct MemoriesScreen: View {
    @ObservedObject var viewModel: MemoriesViewModel

    @State private var exportStart = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
    @State private var exportEnd = Date()
    @State private var exportURL: URL?
    @State private var showShare = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                AppHeader(title: "Memories", subtitle: "Private archive by date")

                DatePicker("Select day", selection: $viewModel.selectedDate, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .padding(8)
                    .background(AppTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                Text("Entries on \(viewModel.selectedDate.formatted(date: .abbreviated, time: .omitted))")
                    .font(.headline)
                    .foregroundStyle(AppTheme.primary)

                let dayEntries = viewModel.entriesForSelectedDate
                if dayEntries.isEmpty {
                    Text("No entries for this day.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(dayEntries) { entry in
                        EntryCard(entry: entry)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Export as PDF")
                        .font(.headline)
                        .foregroundStyle(AppTheme.primary)

                    DatePicker("From", selection: $exportStart, displayedComponents: .date)
                    DatePicker("To", selection: $exportEnd, displayedComponents: .date)

                    PrimaryButton(title: "Export and Share") {
                        do {
                            let url = try viewModel.exportDateRange(from: exportStart, to: exportEnd)
                            exportURL = url
                            showShare = true
                        } catch {
                            viewModel.errorMessage = error.localizedDescription
                        }
                    }
                }
                .padding(12)
                .background(AppTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .padding(16)
        }
        .appBackground()
        .navigationTitle("Memories")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel.memories.isEmpty {
                await viewModel.loadMemories(reset: true)
            }
        }
        .sheet(isPresented: $showShare) {
            if let exportURL {
                ShareSheet(items: [exportURL])
            }
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
