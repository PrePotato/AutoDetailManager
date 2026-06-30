import SwiftUI
import SwiftData

enum CalendarMode: String, CaseIterable, Identifiable {
    case day, week, month
    var id: String { rawValue }
    var labelKey: String { "calendar.mode.\(rawValue)" }
}

struct CalendarView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Appointment.startDate) private var appointments: [Appointment]
    @State private var selectedDate = Date()
    @State private var anchorMonth = Date()
    @State private var mode: CalendarMode = .month
    @State private var showingNew = false

    private let cal = Calendar.current

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $mode) {
                    ForEach(CalendarMode.allCases) { m in
                        Text(LocalizedStringKey(m.labelKey)).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)

                switch mode {
                case .month: monthView
                case .week:  weekView
                case .day:   dayView
                }
            }
            .navigationTitle(LocalizedStringKey("tab.calendar"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingNew = true } label: { Image(systemName: "plus") }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button(LocalizedStringKey("calendar.today")) {
                        let now = Date()
                        selectedDate = now; anchorMonth = now
                    }
                }
            }
            .sheet(isPresented: $showingNew) {
                AppointmentEditView(initialDate: selectedDate)
            }
        }
    }

    private func appointments(on day: Date) -> [Appointment] {
        appointments
            .filter { cal.isDate($0.startDate, inSameDayAs: day) }
            .sorted { $0.startDate < $1.startDate }
    }

    private var timeFmt: DateFormatter {
        let f = DateFormatter(); f.timeStyle = .short; return f
    }

    // MARK: - MONTH

    private var monthView: some View {
        VStack(spacing: 8) {
            HStack {
                Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(monthTitle(anchorMonth)).font(.headline)
                Spacer()
                Button { shiftMonth(1) } label: { Image(systemName: "chevron.right") }
            }
            .padding(.horizontal)

            HStack {
                ForEach(weekdaySymbols, id: \.self) { s in
                    Text(s).font(.caption2).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 4)

            let days = monthGridDays(anchorMonth)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 2) {
                ForEach(days, id: \.self) { day in
                    MonthDayCell(
                        day: day,
                        inMonth: cal.isDate(day, equalTo: anchorMonth, toGranularity: .month),
                        isToday: cal.isDateInToday(day),
                        isSelected: cal.isDate(day, inSameDayAs: selectedDate),
                        appointmentCount: appointments(on: day).count
                    )
                    .onTapGesture {
                        selectedDate = day
                        mode = .day
                    }
                }
            }
            .padding(.horizontal, 4)

            Divider()
            selectedDayList
        }
    }

    private var selectedDayList: some View {
        List {
            let items = appointments(on: selectedDate)
            if items.isEmpty {
                Text(LocalizedStringKey("calendar.empty")).foregroundStyle(.secondary)
            } else {
                ForEach(items) { appt in
                    NavigationLink { AppointmentDetailView(appointment: appt) } label: {
                        AppointmentRow(appointment: appt)
                    }
                }
                .onDelete { offsets in deleteAppointments(items, offsets) }
            }
        }
        .listStyle(.plain)
    }

    // MARK: - WEEK

    private var weekView: some View {
        VStack(spacing: 8) {
            HStack {
                Button { shiftWeek(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(weekTitle).font(.headline)
                Spacer()
                Button { shiftWeek(1) } label: { Image(systemName: "chevron.right") }
            }
            .padding(.horizontal)

            List {
                ForEach(weekDays, id: \.self) { day in
                    Section {
                        let items = appointments(on: day)
                        if items.isEmpty {
                            Text(LocalizedStringKey("calendar.empty"))
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(items) { appt in
                                NavigationLink { AppointmentDetailView(appointment: appt) } label: {
                                    HStack {
                                        Text(timeFmt.string(from: appt.startDate))
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .frame(width: 56, alignment: .leading)
                                        AppointmentRow(appointment: appt)
                                    }
                                }
                            }
                            .onDelete { offsets in deleteAppointments(items, offsets) }
                        }
                    } header: {
                        HStack {
                            Text(dayHeader(day))
                            if cal.isDateInToday(day) {
                                Text(LocalizedStringKey("calendar.today"))
                                    .font(.caption2).foregroundStyle(.blue)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
    }

    // MARK: - DAY

    private var dayView: some View {
        VStack(spacing: 8) {
            HStack {
                Button { shiftDay(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(dayTitle(selectedDate)).font(.headline)
                Spacer()
                Button { shiftDay(1) } label: { Image(systemName: "chevron.right") }
            }
            .padding(.horizontal)

            List {
                let items = appointments(on: selectedDate)
                if items.isEmpty {
                    ContentUnavailableView(
                        LocalizedStringKey("calendar.empty"),
                        systemImage: "calendar.badge.plus")
                } else {
                    ForEach(items) { appt in
                        NavigationLink { AppointmentDetailView(appointment: appt) } label: {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading) {
                                    Text(timeFmt.string(from: appt.startDate))
                                        .font(.subheadline.monospacedDigit().bold())
                                    Text(timeFmt.string(from: appt.endDate))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                .frame(width: 64, alignment: .leading)
                                Divider()
                                AppointmentRow(appointment: appt)
                            }
                        }
                    }
                    .onDelete { offsets in deleteAppointments(items, offsets) }
                }
            }
            .listStyle(.plain)
        }
    }

    // MARK: - Delete

    private func deleteAppointments(_ items: [Appointment], _ offsets: IndexSet) {
        for i in offsets {
            NotificationManager.cancel(for: items[i])
            context.delete(items[i])
        }
        try? context.save()
    }

    // MARK: - Date math

    private func shiftMonth(_ n: Int) {
        if let d = cal.date(byAdding: .month, value: n, to: anchorMonth) { anchorMonth = d }
    }
    private func shiftWeek(_ n: Int) {
        if let d = cal.date(byAdding: .weekOfYear, value: n, to: selectedDate) { selectedDate = d }
    }
    private func shiftDay(_ n: Int) {
        if let d = cal.date(byAdding: .day, value: n, to: selectedDate) { selectedDate = d }
    }

    private var weekDays: [Date] {
        guard let interval = cal.dateInterval(of: .weekOfYear, for: selectedDate) else { return [] }
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: interval.start) }
    }

    private func monthGridDays(_ month: Date) -> [Date] {
        guard let monthInterval = cal.dateInterval(of: .month, for: month),
              let firstWeek = cal.dateInterval(of: .weekOfYear, for: monthInterval.start)
        else { return [] }
        var days: [Date] = []
        var d = firstWeek.start
        for _ in 0..<42 {
            days.append(d)
            d = cal.date(byAdding: .day, value: 1, to: d)!
        }
        return days
    }

    private var weekdaySymbols: [String] {
        let f = DateFormatter()
        f.locale = .current
        let syms = f.shortWeekdaySymbols ?? ["S","M","T","W","T","F","S"]
        let first = cal.firstWeekday - 1
        return Array(syms[first...] + syms[..<first])
    }

    private func monthTitle(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = .current; f.dateFormat = "LLLL yyyy"
        return f.string(from: d)
    }
    private var weekTitle: String {
        guard let interval = cal.dateInterval(of: .weekOfYear, for: selectedDate) else { return "" }
        let f = DateFormatter(); f.locale = .current; f.dateFormat = "d MMM"
        let end = cal.date(byAdding: .day, value: 6, to: interval.start)!
        return "\(f.string(from: interval.start)) - \(f.string(from: end))"
    }
    private func dayTitle(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = .current; f.dateStyle = .full
        return f.string(from: d)
    }
    private func dayHeader(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = .current; f.dateFormat = "EEEE, d MMM"
        return f.string(from: d)
    }
}

struct MonthDayCell: View {
    let day: Date
    let inMonth: Bool
    let isToday: Bool
    let isSelected: Bool
    let appointmentCount: Int

    private var dayNumber: String {
        let f = DateFormatter(); f.dateFormat = "d"; return f.string(from: day)
    }

    var body: some View {
        VStack(spacing: 3) {
            Text(dayNumber)
                .font(.callout)
                .fontWeight(isToday ? .bold : .regular)
                .foregroundStyle(textColor)
                .frame(width: 30, height: 30)
                .background(
                    Circle().fill(isToday ? Color.blue : (isSelected ? Color.blue.opacity(0.2) : .clear))
                )
            HStack(spacing: 2) {
                if appointmentCount > 0 {
                    ForEach(0..<min(appointmentCount, 3), id: \.self) { _ in
                        Circle().fill(Color.orange).frame(width: 5, height: 5)
                    }
                    if appointmentCount > 3 {
                        Text("+").font(.system(size: 8)).foregroundStyle(.orange)
                    }
                } else {
                    Circle().fill(.clear).frame(width: 5, height: 5)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 46)
        .opacity(inMonth ? 1 : 0.3)
        .contentShape(Rectangle())
    }

    private var textColor: Color {
        if isToday { return .white }
        return .primary
    }
}

struct AppointmentRow: View {
    let appointment: Appointment
    private var timeFormatter: DateFormatter {
        let f = DateFormatter(); f.timeStyle = .short; return f
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(appointment.title.isEmpty
                     ? (appointment.customer?.name ?? NSLocalizedString("appointment.untitled", comment: ""))
                     : appointment.title)
                    .font(.headline)
                if let c = appointment.customer {
                    Text(c.name).font(.subheadline).foregroundStyle(.secondary)
                }
                if !appointment.vehicleInfo.isEmpty {
                    Text(appointment.vehicleInfo).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            StatusBadge(status: appointment.status)
        }
    }
}

struct StatusBadge: View {
    let status: AppointmentStatus
    var body: some View {
        Text(LocalizedStringKey("status.\(status.rawValue)"))
            .font(.caption2).bold()
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(color.opacity(0.18), in: Capsule())
            .foregroundStyle(color)
    }
    private var color: Color {
        switch status {
        case .scheduled: return .blue
        case .inProgress: return .orange
        case .completed: return .green
        case .cancelled: return .red
        }
    }
}
