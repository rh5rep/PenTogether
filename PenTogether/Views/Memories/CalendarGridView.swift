import SwiftUI

struct CalendarGridView: View {
    @Binding var selectedDate: Date
    let entries: [Entry]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Calendar")
                .font(.headline)
                .foregroundStyle(AppTheme.primary)

            DatePicker("Select Date", selection: $selectedDate, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .tint(AppTheme.primary)

            Text("\(entriesOnSelectedDateCount) entr\(entriesOnSelectedDateCount == 1 ? "y" : "ies") on this date")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .brandedCard()
    }

    private var entriesOnSelectedDateCount: Int {
        entries.filter { Calendar.current.isDate($0.createdAt, inSameDayAs: selectedDate) }.count
    }
}

struct CalendarGridView_Previews: PreviewProvider {
    static var previews: some View {
        CalendarGridView(selectedDate: .constant(Date()), entries: [])
    }
}
