import SwiftUI
import SwiftData

struct PlansView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \DetailingPlan.sortOrder) private var plans: [DetailingPlan]
    @State private var editing: DetailingPlan?
    @State private var showingNew = false

    private var currency: NumberFormatter {
        let f = NumberFormatter(); f.numberStyle = .currency; f.currencyCode = "EUR"; return f
    }

    var body: some View {
        NavigationStack {
            List {
                Section(LocalizedStringKey("plans.main")) {
                    ForEach(plans.filter { !$0.isAddOn }) { row($0) }
                        .onDelete { delete($0, addOn: false) }
                }
                Section(LocalizedStringKey("plans.addons")) {
                    ForEach(plans.filter { $0.isAddOn }) { row($0) }
                        .onDelete { delete($0, addOn: true) }
                }
            }
            .navigationTitle(LocalizedStringKey("tab.plans"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingNew = true } label: { Image(systemName: "plus") }
                }
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                }
            }
            .sheet(item: $editing) { PlanEditView(plan: $0) }
            .sheet(isPresented: $showingNew) { PlanEditView(plan: nil) }
        }
    }

    private func row(_ plan: DetailingPlan) -> some View {
        Button { editing = plan } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text(plan.name)
                    if !plan.planDescription.isEmpty {
                        Text(plan.planDescription).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(currency.string(from: NSNumber(value: plan.price)) ?? "")
            }
        }.tint(.primary)
    }

    private func delete(_ offsets: IndexSet, addOn: Bool) {
        let filtered = plans.filter { $0.isAddOn == addOn }
        for i in offsets { context.delete(filtered[i]) }
        try? context.save()
    }
}

struct PlanEditView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    var plan: DetailingPlan?

    @State private var name = ""
    @State private var desc = ""
    @State private var price = ""
    @State private var isAddOn = false

    var body: some View {
        NavigationStack {
            Form {
                TextField(LocalizedStringKey("plans.name"), text: $name)
                TextField(LocalizedStringKey("plans.description"), text: $desc, axis: .vertical)
                TextField(LocalizedStringKey("plans.price"), text: $price)
                    .keyboardType(.decimalPad)
                Toggle(LocalizedStringKey("plans.isAddOn"), isOn: $isAddOn)
            }
            .navigationTitle(plan == nil ? LocalizedStringKey("plans.new") : LocalizedStringKey("plans.edit"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringKey("common.save")) { save() }.disabled(name.isEmpty)
                }
            }
            .onAppear {
                if let p = plan {
                    name = p.name; desc = p.planDescription
                    price = String(p.price); isAddOn = p.isAddOn
                }
            }
        }
    }

    private func save() {
        let p = plan ?? DetailingPlan()
        p.name = name; p.planDescription = desc
        p.price = Double(price.replacingOccurrences(of: ",", with: ".")) ?? 0
        p.isAddOn = isAddOn
        if plan == nil { context.insert(p) }
        try? context.save()
        dismiss()
    }
}

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [BusinessSettings]

    var body: some View {
        NavigationStack {
            Form {
                if let s = settingsList.first {
                    SettingsForm(settings: s)
                } else {
                    Button(LocalizedStringKey("settings.create")) {
                        context.insert(BusinessSettings())
                        try? context.save()
                    }
                }
                Section {
                    Text(LocalizedStringKey("settings.syncNote"))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(LocalizedStringKey("tab.settings"))
        }
    }
}

struct SettingsForm: View {
    @Environment(\.modelContext) private var context
    @Bindable var settings: BusinessSettings

    var body: some View {
        Section(LocalizedStringKey("settings.business")) {
            TextField(LocalizedStringKey("settings.businessName"), text: $settings.businessName)
            TextField(LocalizedStringKey("settings.owner"), text: $settings.ownerName)
            TextField(LocalizedStringKey("settings.address"), text: $settings.addressLine, axis: .vertical)
            TextField(LocalizedStringKey("settings.phone"), text: $settings.phone)
            TextField(LocalizedStringKey("settings.email"), text: $settings.email)
        }
        Section(LocalizedStringKey("settings.invoiceFooter")) {
            TextField(LocalizedStringKey("settings.taxNote"), text: $settings.taxNote, axis: .vertical)
        }
    }
}
