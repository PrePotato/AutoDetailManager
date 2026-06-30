import SwiftUI
import SwiftData

struct AppointmentEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var customers: [Customer]

    var appointment: Appointment?
    var initialDate: Date = Date()

    @State private var title = ""
    @State private var start = Date()
    @State private var end = Date().addingTimeInterval(3600)
    @State private var notes = ""
    @State private var vehicleInfo = ""
    @State private var selectedCustomer: Customer?
    @State private var status: AppointmentStatus = .scheduled
    @State private var reminderMinutes: Int? = 60

    var body: some View {
        NavigationStack {
            Form {
                Section(LocalizedStringKey("appointment.details")) {
                    TextField(LocalizedStringKey("appointment.title"), text: $title)
                    DatePicker(LocalizedStringKey("appointment.start"), selection: $start)
                    DatePicker(LocalizedStringKey("appointment.end"), selection: $end)
                    Picker(LocalizedStringKey("appointment.status"), selection: $status) {
                        ForEach(AppointmentStatus.allCases, id: \.self) { s in
                            Text(LocalizedStringKey("status.\(s.rawValue)")).tag(s)
                        }
                    }
                }
                Section(LocalizedStringKey("appointment.customer")) {
                    Picker(LocalizedStringKey("appointment.customer"), selection: $selectedCustomer) {
                        Text(LocalizedStringKey("common.none")).tag(Customer?.none)
                        ForEach(customers) { c in
                            Text(c.name).tag(Customer?.some(c))
                        }
                    }
                    .onChange(of: selectedCustomer) { _, newCustomer in
                        autofillVehicle(for: newCustomer)
                    }

                    // If the chosen customer has saved vehicles, offer them for quick pick.
                    if let vehicles = selectedCustomer?.vehicles, !vehicles.isEmpty {
                        Picker(LocalizedStringKey("appointment.vehicle"), selection: $vehicleInfo) {
                            ForEach(vehicles) { v in
                                Text(v.displayName).tag(v.displayName)
                            }
                            // Allow a free-text/other choice too.
                            if !vehicles.contains(where: { $0.displayName == vehicleInfo }) && !vehicleInfo.isEmpty {
                                Text(vehicleInfo).tag(vehicleInfo)
                            }
                        }
                    }
                    TextField(LocalizedStringKey("appointment.vehicle"), text: $vehicleInfo)
                }
                Section(LocalizedStringKey("appointment.notes")) {
                    TextField(LocalizedStringKey("appointment.notes"), text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section(LocalizedStringKey("reminder.title")) {
                    Picker(LocalizedStringKey("reminder.title"), selection: $reminderMinutes) {
                        Text(LocalizedStringKey("reminder.none")).tag(Int?.none)
                        ForEach(NotificationManager.reminderOptions, id: \.self) { m in
                            Text(LocalizedStringKey("reminder.\(m)")).tag(Int?.some(m))
                        }
                    }
                }
            }
            .navigationTitle(appointment == nil
                             ? LocalizedStringKey("appointment.new")
                             : LocalizedStringKey("appointment.edit"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringKey("common.save")) { save() }
                }
            }
            .onAppear(perform: load)
        }
    }

    /// When a customer is chosen, fill the vehicle field from their first saved
    /// vehicle — but only if the field is empty, so manual entries aren't overwritten.
    private func autofillVehicle(for customer: Customer?) {
        guard let customer else { return }
        let vehicles = customer.vehicles ?? []
        if vehicleInfo.isEmpty, let first = vehicles.first {
            vehicleInfo = first.displayName
        }
    }

    private func load() {
        if let a = appointment {
            title = a.title; start = a.startDate; end = a.endDate
            notes = a.notes; vehicleInfo = a.vehicleInfo
            selectedCustomer = a.customer; status = a.status
            reminderMinutes = a.reminderMinutesBefore
        } else {
            start = initialDate
            end = initialDate.addingTimeInterval(3600)
        }
    }

    private func save() {
        let a = appointment ?? Appointment()
        a.title = title; a.startDate = start; a.endDate = end
        a.notes = notes; a.vehicleInfo = vehicleInfo
        a.customer = selectedCustomer; a.status = status
        a.reminderMinutesBefore = reminderMinutes
        if appointment == nil { context.insert(a) }
        try? context.save()
        // (Re)schedule the local reminder to match the saved appointment.
        NotificationManager.reschedule(for: a, minutesBefore: reminderMinutes)
        dismiss()
    }
}
