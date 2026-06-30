import SwiftUI
import SwiftData

struct CustomersView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Customer.name) private var customers: [Customer]
    @State private var showingNew = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(customers) { c in
                    NavigationLink {
                        CustomerDetailView(customer: c)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(c.name).font(.headline)
                            if !c.phone.isEmpty {
                                Text(c.phone).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .onDelete { offsets in
                    for i in offsets { context.delete(customers[i]) }
                    try? context.save()
                }
            }
            .overlay {
                if customers.isEmpty {
                    ContentUnavailableView(LocalizedStringKey("customers.empty"),
                                           systemImage: "person.crop.circle.badge.plus")
                }
            }
            .navigationTitle(LocalizedStringKey("tab.customers"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingNew = true } label: { Image(systemName: "plus") }
                }
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                }
            }
            .sheet(isPresented: $showingNew) {
                CustomerEditView()
            }
        }
    }
}

struct CustomerDetailView: View {
    @Environment(\.modelContext) private var context
    @Bindable var customer: Customer
    @State private var showingEdit = false
    @State private var showingVehicle = false
    @State private var showingDeleteConfirm = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section(LocalizedStringKey("customers.contact")) {
                if !customer.phone.isEmpty { LabeledContent(LocalizedStringKey("customers.phone"), value: customer.phone) }
                if !customer.email.isEmpty { LabeledContent(LocalizedStringKey("customers.email"), value: customer.email) }
                if !customer.address.isEmpty { LabeledContent(LocalizedStringKey("customers.address"), value: customer.address) }
            }
            Section(LocalizedStringKey("customers.vehicles")) {
                ForEach(customer.vehicles ?? []) { v in
                    Text(v.displayName)
                }
                .onDelete { offsets in
                    let arr = customer.vehicles ?? []
                    for i in offsets { context.delete(arr[i]) }
                    try? context.save()
                }
                Button {
                    showingVehicle = true
                } label: {
                    Label(LocalizedStringKey("customers.addVehicle"), systemImage: "plus.circle")
                }
            }
            Section {
                Button(role: .destructive) {
                    showingDeleteConfirm = true
                } label: {
                    Label(LocalizedStringKey("customers.delete"), systemImage: "trash")
                }
            }
        }
        .navigationTitle(customer.name)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(LocalizedStringKey("common.edit")) { showingEdit = true }
            }
        }
        .sheet(isPresented: $showingEdit) { CustomerEditView(customer: customer) }
        .sheet(isPresented: $showingVehicle) { VehicleEditView(customer: customer) }
        .alert(LocalizedStringKey("customers.deleteConfirm"), isPresented: $showingDeleteConfirm) {
            Button(LocalizedStringKey("common.cancel"), role: .cancel) { }
            Button(LocalizedStringKey("common.delete"), role: .destructive) {
                context.delete(customer)
                try? context.save()
                dismiss()
            }
        }
    }
}

struct CustomerEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    var customer: Customer?

    @State private var name = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var address = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField(LocalizedStringKey("customers.name"), text: $name)
                TextField(LocalizedStringKey("customers.phone"), text: $phone)
                    .keyboardType(.phonePad)
                TextField(LocalizedStringKey("customers.email"), text: $email)
                    .keyboardType(.emailAddress).textInputAutocapitalization(.never)
                TextField(LocalizedStringKey("customers.address"), text: $address, axis: .vertical)
            }
            .navigationTitle(customer == nil
                             ? LocalizedStringKey("customers.new")
                             : LocalizedStringKey("customers.edit"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringKey("common.save")) { save() }.disabled(name.isEmpty)
                }
            }
            .onAppear {
                if let c = customer {
                    name = c.name; phone = c.phone; email = c.email; address = c.address
                }
            }
        }
    }

    private func save() {
        let c = customer ?? Customer()
        c.name = name; c.phone = phone; c.email = email; c.address = address
        if customer == nil { context.insert(c) }
        try? context.save()
        dismiss()
    }
}

struct VehicleEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let customer: Customer

    @State private var make = ""
    @State private var model = ""
    @State private var plate = ""
    @State private var color = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField(LocalizedStringKey("vehicle.make"), text: $make)
                TextField(LocalizedStringKey("vehicle.model"), text: $model)
                TextField(LocalizedStringKey("vehicle.plate"), text: $plate)
                TextField(LocalizedStringKey("vehicle.color"), text: $color)
            }
            .navigationTitle(LocalizedStringKey("customers.addVehicle"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringKey("common.save")) {
                        let v = Vehicle(make: make, model: model, licensePlate: plate, color: color)
                        v.customer = customer
                        context.insert(v)
                        try? context.save()
                        dismiss()
                    }
                }
            }
        }
    }
}
