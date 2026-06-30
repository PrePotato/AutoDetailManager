import SwiftUI
import SwiftData

struct AppointmentDetailView: View {
    @Environment(\.modelContext) private var context
    @Bindable var appointment: Appointment
    @Query private var settingsList: [BusinessSettings]
    @Query(sort: \DetailingPlan.sortOrder) private var plans: [DetailingPlan]

    @State private var showingEdit = false
    @State private var showingPlanPicker = false
    @State private var showingShare = false
    @State private var showingMail = false
    @State private var showingFormsMail = false
    @State private var formsAttachments: [MailAttachment] = []
    @State private var invoiceData: Data?
    @State private var showingDeleteConfirm = false
    @Environment(\.dismiss) private var dismiss

    private var settings: BusinessSettings? { settingsList.first }

    private var currencyFormatter: NumberFormatter {
        let f = NumberFormatter(); f.numberStyle = .currency; f.currencyCode = "EUR"; return f
    }

    var body: some View {
        List {
            // Services
            Section(LocalizedStringKey("appointment.services")) {
                ForEach(appointment.selectedServices ?? []) { svc in
                    HStack {
                        Text(svc.name)
                        Spacer()
                        Text(currencyFormatter.string(from: NSNumber(value: svc.price)) ?? "")
                            .foregroundStyle(.secondary)
                    }
                }
                .onDelete { offsets in
                    let arr = appointment.selectedServices ?? []
                    for i in offsets { context.delete(arr[i]) }
                    try? context.save()
                }
                Button {
                    showingPlanPicker = true
                } label: {
                    Label(LocalizedStringKey("appointment.addService"), systemImage: "plus.circle")
                }
                HStack {
                    Text(LocalizedStringKey("invoice.total")).bold()
                    Spacer()
                    Text(currencyFormatter.string(from: NSNumber(value: appointment.total)) ?? "").bold()
                }
            }

            // Photo coverage
            Section(LocalizedStringKey("photos.title")) {
                NavigationLink {
                    PhotoCoverageView(appointment: appointment)
                } label: {
                    let frac = PhotoCoverageCalculator.completionFraction(for: appointment)
                    VStack(alignment: .leading, spacing: 6) {
                        Label(LocalizedStringKey("photos.manage"), systemImage: "camera")
                        ProgressView(value: frac)
                        Text(String(format: NSLocalizedString("photos.percent", comment: ""), Int(frac * 100)))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

            // Handover forms (FreshRide Annahme / Übergabe)
            Section(LocalizedStringKey("handover.section")) {
                NavigationLink {
                    HandoverFormView(appointment: appointment, type: .annahme)
                } label: {
                    handoverLabel(.annahme)
                }
                NavigationLink {
                    HandoverFormView(appointment: appointment, type: .uebergabe)
                } label: {
                    handoverLabel(.uebergabe)
                }
                Button {
                    sendSignedForms()
                } label: {
                    Label(LocalizedStringKey("handover.emailBoth"), systemImage: "envelope.badge")
                }
                .disabled(signedForms.isEmpty)
            }

            // Invoice
            Section(LocalizedStringKey("invoice.title")) {
                Button {
                    invoiceData = PDFBuilder.makeInvoice(appointment: appointment, settings: settings)
                    showingShare = true
                } label: {
                    Label(LocalizedStringKey("invoice.preview"), systemImage: "doc.text")
                }
                Button {
                    invoiceData = PDFBuilder.makeInvoice(appointment: appointment, settings: settings)
                    showingMail = true
                } label: {
                    Label(LocalizedStringKey("invoice.email"), systemImage: "envelope")
                }
                .disabled((appointment.selectedServices ?? []).isEmpty)
            }

            Section {
                Button(role: .destructive) {
                    showingDeleteConfirm = true
                } label: {
                    Label(LocalizedStringKey("appointment.delete"), systemImage: "trash")
                }
            }
        }
        .navigationTitle(appointment.customer?.name ?? NSLocalizedString("appointment.untitled", comment: ""))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(LocalizedStringKey("common.edit")) { showingEdit = true }
            }
        }
        .alert(LocalizedStringKey("appointment.deleteConfirm"), isPresented: $showingDeleteConfirm) {
            Button(LocalizedStringKey("common.cancel"), role: .cancel) { }
            Button(LocalizedStringKey("common.delete"), role: .destructive) {
                NotificationManager.cancel(for: appointment)
                context.delete(appointment)
                try? context.save()
                dismiss()
            }
        }
        .sheet(isPresented: $showingEdit) {
            AppointmentEditView(appointment: appointment)
        }
        .sheet(isPresented: $showingPlanPicker) {
            PlanPickerSheet(plans: plans) { plan in
                let svc = SelectedService(name: plan.name, price: plan.price, isAddOn: plan.isAddOn)
                svc.appointment = appointment
                context.insert(svc)
                try? context.save()
            }
        }
        .sheet(isPresented: $showingShare) {
            if let data = invoiceData, let url = writeTemp(data, name: "Rechnung.pdf") {
                ShareSheet(items: [url])
            }
        }
        .sheet(isPresented: $showingMail) {
            if let data = invoiceData {
                if MailView.canSendMail {
                    MailView(recipient: appointment.customer?.email ?? "",
                             subject: NSLocalizedString("invoice.emailSubject", comment: ""),
                             body: NSLocalizedString("invoice.emailBody", comment: ""),
                             attachmentData: data,
                             attachmentName: "Rechnung.pdf")
                } else if let url = writeTemp(data, name: "Rechnung.pdf") {
                    ShareSheet(items: [url])
                }
            }
        }
        .sheet(isPresented: $showingFormsMail) {
            if MailView.canSendMail {
                MailView(recipient: appointment.customer?.email ?? "",
                         subject: NSLocalizedString("handover.emailSubject", comment: ""),
                         body: NSLocalizedString("handover.emailBody", comment: ""),
                         attachments: formsAttachments)
            } else {
                // Fallback: share the PDFs via the share sheet.
                let urls = formsAttachments.compactMap { writeTemp($0.data, name: $0.fileName) }
                ShareSheet(items: urls)
            }
        }
    }

    private func writeTemp(_ data: Data, name: String) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try data.write(to: url); return url } catch { return nil }
    }

    @ViewBuilder
    private func handoverLabel(_ type: HandoverType) -> some View {
        let signed = appointment.form(ofType: type)?.isSigned == true
        HStack {
            Label(LocalizedStringKey(type.titleKey),
                  systemImage: type == .annahme ? "tray.and.arrow.down" : "tray.and.arrow.up")
            Spacer()
            if signed {
                Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
            } else {
                Image(systemName: "signature").foregroundStyle(.secondary)
            }
        }
    }

    /// All handover forms that have been signed, for bundling into one email.
    private var signedForms: [HandoverForm] {
        (appointment.handoverForms ?? []).filter { $0.isSigned }
    }

    private func sendSignedForms() {
        formsAttachments = signedForms.map { form in
            let name = form.type == .annahme ? "FreshRide_Annahme.pdf" : "FreshRide_Uebergabe.pdf"
            return MailAttachment(data: PDFBuilder.makeHandover(form),
                                  mimeType: "application/pdf", fileName: name)
        }
        showingFormsMail = true
    }
}

struct PlanPickerSheet: View {
    let plans: [DetailingPlan]
    let onSelect: (DetailingPlan) -> Void
    @Environment(\.dismiss) private var dismiss
    private var currency: NumberFormatter {
        let f = NumberFormatter(); f.numberStyle = .currency; f.currencyCode = "EUR"; return f
    }

    var body: some View {
        NavigationStack {
            List {
                Section(LocalizedStringKey("plans.main")) {
                    ForEach(plans.filter { !$0.isAddOn }) { plan in
                        row(plan)
                    }
                }
                Section(LocalizedStringKey("plans.addons")) {
                    ForEach(plans.filter { $0.isAddOn }) { plan in
                        row(plan)
                    }
                }
            }
            .navigationTitle(LocalizedStringKey("appointment.addService"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("common.done")) { dismiss() }
                }
            }
        }
    }

    private func row(_ plan: DetailingPlan) -> some View {
        Button {
            onSelect(plan); dismiss()
        } label: {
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
        }
        .tint(.primary)
    }
}
