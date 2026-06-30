import SwiftUI
import SwiftData

struct HandoverFormView: View {
    @Environment(\.modelContext) private var context
    @Bindable var appointment: Appointment
    let type: HandoverType

    @State private var customerName = ""
    @State private var vehicleInfo = ""
    @State private var licensePlate = ""
    @State private var formDate = Date()
    @State private var notes = ""
    @State private var consent: PhotoConsent? = .documentation
    @State private var strokes: [[CGPoint]] = []
    @State private var showingShare = false
    @State private var showingAnnotate = false
    @State private var annotateData: Data?
    @State private var pdfURL: URL?

    private var existing: HandoverForm? { appointment.form(ofType: type) }

    var body: some View {
        Form {
            Section(LocalizedStringKey("handover.vehicleData")) {
                TextField(LocalizedStringKey("customers.name"), text: $customerName)
                TextField(LocalizedStringKey("appointment.vehicle"), text: $vehicleInfo)
                TextField(LocalizedStringKey("vehicle.plate"), text: $licensePlate)
                DatePicker(LocalizedStringKey("invoice.date"), selection: $formDate, displayedComponents: .date)
            }

            Section(LocalizedStringKey("handover.declaration")) {
                ForEach(declarationParagraphs, id: \.self) { p in
                    Text(p).font(.footnote).foregroundStyle(.secondary)
                }
            }

            if type == .annahme {
                Section(LocalizedStringKey("handover.consentTitle")) {
                    Picker(LocalizedStringKey("handover.consentTitle"), selection: $consent) {
                        ForEach(PhotoConsent.allCases) { c in
                            Text(LocalizedStringKey(c.labelKey)).tag(PhotoConsent?.some(c))
                        }
                    }
                    .pickerStyle(.inline)
                }
            }

            if type == .uebergabe {
                Section(LocalizedStringKey("handover.notes")) {
                    TextField(LocalizedStringKey("handover.notes"), text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }

            Section(LocalizedStringKey("waiver.signature")) {
                SignatureCanvas(paths: $strokes)
                    .frame(height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                Button(LocalizedStringKey("waiver.clear"), role: .destructive) { strokes = [] }
            }

            Section {
                Button(LocalizedStringKey("waiver.save")) { save() }
                    .disabled(strokes.isEmpty || customerName.isEmpty)
                if existing?.isSigned == true {
                    Button(LocalizedStringKey("waiver.export")) { exportPDF() }
                    Button {
                        annotateData = PDFBuilder.makeHandover(existing!)
                        showingAnnotate = true
                    } label: {
                        Label(LocalizedStringKey("annotate.open"), systemImage: "pencil.tip.crop.circle")
                    }
                }
            }
        }
        .navigationTitle(LocalizedStringKey(type.titleKey))
        .onAppear(perform: load)
        .sheet(isPresented: $showingShare) {
            if let url = pdfURL { ShareSheet(items: [url]) }
        }
        .fullScreenCover(isPresented: $showingAnnotate) {
            if let data = annotateData {
                PDFAnnotationEditor(
                    basePDF: data,
                    fileName: type == .annahme ? "FreshRide_Annahme.pdf" : "FreshRide_Uebergabe.pdf",
                    recipientEmail: appointment.customer?.email ?? "")
            }
        }
    }

    private var declarationParagraphs: [String] {
        if type == .annahme {
            return [
                "Ich übergebe mein Fahrzeug freiwillig an FreshRide Mobile Detailing zur Durchführung der vereinbarten Leistungen.",
                "Ich bestätige die Übergabe des Fahrzeugschlüssels. FreshRide Mobile Detailing darf das Fahrzeug im Rahmen der vereinbarten Leistungen bewegen und auf geeignete Arbeitsflächen stellen.",
                "Der Zustand des Fahrzeugs wurde vor Beginn der Arbeiten gemeinsam überprüft. Bereits vorhandene Auffälligkeiten oder Vorschäden wurden dokumentiert und können FreshRide Mobile Detailing nicht zugerechnet werden.",
                "Zusätzliche Leistungen, die aufgrund des tatsächlichen Fahrzeugzustands erforderlich werden, werden nur nach vorheriger Rücksprache berechnet."
            ]
        } else {
            return [
                "Ich bestätige, dass ich mein Fahrzeug einschließlich des Fahrzeugschlüssels nach Abschluss der vereinbarten Leistungen erhalten habe.",
                "Ich hatte die Möglichkeit, das Fahrzeug gemeinsam mit FreshRide Mobile Detailing zu überprüfen.",
                "Mir sind bei der Übergabe keine neuen Schäden aufgefallen, die durch die durchgeführten Arbeiten entstanden sind.",
                "Ich bestätige die ordnungsgemäße Durchführung der vereinbarten Leistungen."
            ]
        }
    }

    private func load() {
        if let f = existing {
            customerName = f.customerName
            vehicleInfo = f.vehicleInfo
            licensePlate = f.licensePlate
            formDate = f.formDate
            notes = f.notes
            consent = f.photoConsent ?? .documentation
        } else {
            customerName = appointment.customer?.name ?? ""
            vehicleInfo = appointment.vehicleInfo
            formDate = appointment.startDate
            // Pull the license plate from the customer's matching saved vehicle.
            if let vehicles = appointment.customer?.vehicles {
                if let match = vehicles.first(where: { $0.displayName == appointment.vehicleInfo }) {
                    licensePlate = match.licensePlate
                } else if let first = vehicles.first, appointment.vehicleInfo.isEmpty {
                    licensePlate = first.licensePlate
                    vehicleInfo = first.displayName
                }
            }
        }
    }

    private func save() {
        let f = existing ?? HandoverForm(type: type)
        f.customerName = customerName
        f.vehicleInfo = vehicleInfo
        f.licensePlate = licensePlate
        f.formDate = formDate
        f.notes = notes
        if type == .annahme { f.photoConsent = consent }
        f.signatureData = SignatureCanvas.image(from: strokes, size: CGSize(width: 400, height: 150))
        f.signedAt = Date()
        if existing == nil {
            f.appointment = appointment
            context.insert(f)
        }
        try? context.save()
    }

    private func exportPDF() {
        guard let f = existing else { return }
        let data = PDFBuilder.makeHandover(f)
        let name = type == .annahme ? "FreshRide_Annahme.pdf" : "FreshRide_Uebergabe.pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? data.write(to: url)
        pdfURL = url
        showingShare = true
    }
}
