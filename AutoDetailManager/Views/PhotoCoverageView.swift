import SwiftUI
import SwiftData

struct PhotoCoverageView: View {
    @Environment(\.modelContext) private var context
    @Bindable var appointment: Appointment

    @State private var pickerZone: CarZone?
    @State private var pickerStage: PhotoStage = .before
    @State private var showingCamera = false
    @State private var showingLibrary = false
    @State private var showingSourceDialog = false
    @State private var pendingZone: CarZone?
    @State private var pendingStage: PhotoStage = .before
    @State private var diagramStage: PhotoStage = .before

    private var coverage: [PhotoCoverage] {
        PhotoCoverageCalculator.coverage(for: appointment)
    }

    /// Zones that have at least one photo for the currently selected diagram stage.
    private var coveredForStage: Set<CarZone> {
        let photos = (appointment.photos ?? []).filter { $0.stage == diagramStage }
        return Set(photos.map { $0.zone })
    }

    var body: some View {
        List {
            // 3D car: tap a part to capture its photo; yellow = missing, green = done.
            Section {
                Picker(LocalizedStringKey("photos.stage"), selection: $diagramStage) {
                    Text(LocalizedStringKey("photos.before")).tag(PhotoStage.before)
                    Text(LocalizedStringKey("photos.after")).tag(PhotoStage.after)
                }
                .pickerStyle(.segmented)

                CarSceneView(coveredZones: coveredForStage) { zone in
                    pendingStage = diagramStage
                    beginCapture(zone, diagramStage)
                }
                .frame(height: 280)
                .listRowInsets(EdgeInsets())
                .background(Color(.secondarySystemBackground))

                Text(LocalizedStringKey("photos.tapHint"))
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Text(LocalizedStringKey("photos.carModel"))
            }

            let missing = coverage.filter { !$0.isComplete }
            if !missing.isEmpty {
                Section {
                    ForEach(missing, id: \.zone) { c in
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text(LocalizedStringKey(c.zone.localizationKey))
                            Spacer()
                            if !c.hasBefore {
                                Text(LocalizedStringKey("photos.before")).font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            if !c.hasAfter {
                                Text(LocalizedStringKey("photos.after")).font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text(LocalizedStringKey("photos.missing"))
                }
            }

            Section(LocalizedStringKey("photos.allZones")) {
                ForEach(CarZone.allCases) { zone in
                    let c = coverage.first { $0.zone == zone }!
                    ZoneRow(zone: zone, coverage: c,
                            onCapture: { stage in beginCapture(zone, stage) },
                            photos: (appointment.photos ?? []).filter { $0.zone == zone },
                            onDeletePhoto: deletePhoto)
                }
            }
        }
        .navigationTitle(LocalizedStringKey("photos.title"))
        .confirmationDialog(LocalizedStringKey("photos.source"),
                            isPresented: $showingSourceDialog) {
            Button(LocalizedStringKey("photos.camera")) { showingCamera = true }
            Button(LocalizedStringKey("photos.library")) { showingLibrary = true }
            Button(LocalizedStringKey("common.cancel"), role: .cancel) { }
        }
        .sheet(isPresented: $showingCamera) {
            ImagePicker(sourceType: .camera) { data in savePhoto(data) }
        }
        .sheet(isPresented: $showingLibrary) {
            ImagePicker(sourceType: .photoLibrary) { data in savePhoto(data) }
        }
    }

    private func beginCapture(_ zone: CarZone, _ stage: PhotoStage) {
        pendingZone = zone
        pendingStage = stage
        showingSourceDialog = true
    }

    private func savePhoto(_ data: Data?) {
        guard let data, let zone = pendingZone else { return }
        let photo = CarPhoto(zone: zone, stage: pendingStage, imageData: data)
        photo.appointment = appointment
        context.insert(photo)
        // Append to the relationship so the @Bindable appointment refreshes the UI.
        if appointment.photos == nil { appointment.photos = [] }
        appointment.photos?.append(photo)
        try? context.save()
        pendingZone = nil
    }

    private func deletePhoto(_ photo: CarPhoto) {
        appointment.photos?.removeAll { $0 === photo }
        context.delete(photo)
        try? context.save()
    }
}

struct ZoneRow: View {
    let zone: CarZone
    let coverage: PhotoCoverage
    let onCapture: (PhotoStage) -> Void
    let photos: [CarPhoto]
    var onDeletePhoto: (CarPhoto) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(LocalizedStringKey(zone.localizationKey)).font(.headline)
                Spacer()
                if coverage.isComplete {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
            }
            HStack(spacing: 12) {
                stageButton(.before, done: coverage.hasBefore)
                stageButton(.after, done: coverage.hasAfter)
            }
            if !photos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(photos) { p in
                            if let d = p.imageData, let ui = UIImage(data: d) {
                                VStack(spacing: 2) {
                                    Image(uiImage: ui)
                                        .resizable().scaledToFill()
                                        .frame(width: 64, height: 64)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                    Text(LocalizedStringKey("photos.\(p.stage.rawValue)"))
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                .contextMenu {
                                    Button(role: .destructive) {
                                        onDeletePhoto(p)
                                    } label: {
                                        Label(LocalizedStringKey("common.delete"), systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func stageButton(_ stage: PhotoStage, done: Bool) -> some View {
        Button {
            onCapture(stage)
        } label: {
            Label(LocalizedStringKey("photos.\(stage.rawValue)"),
                  systemImage: done ? "checkmark" : "camera")
                .font(.caption)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background((done ? Color.green : Color.blue).opacity(0.15), in: Capsule())
                .foregroundStyle(done ? .green : .blue)
        }
        .buttonStyle(.plain)
    }
}
