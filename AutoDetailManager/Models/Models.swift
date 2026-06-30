import Foundation
import SwiftData

// MARK: - Customer

@Model
final class Customer {
    var name: String = ""
    var phone: String = ""
    var email: String = ""
    var address: String = ""
    var createdAt: Date = Date()

    // CloudKit requires all relationships to be optional with no inverse-required defaults.
    @Relationship(deleteRule: .cascade, inverse: \Vehicle.customer)
    var vehicles: [Vehicle]? = []

    @Relationship(deleteRule: .cascade, inverse: \Appointment.customer)
    var appointments: [Appointment]? = []

    init(name: String = "", phone: String = "", email: String = "", address: String = "") {
        self.name = name
        self.phone = phone
        self.email = email
        self.address = address
        self.createdAt = Date()
    }
}

// MARK: - Vehicle

@Model
final class Vehicle {
    var make: String = ""
    var model: String = ""
    var licensePlate: String = ""
    var color: String = ""
    var customer: Customer?

    init(make: String = "", model: String = "", licensePlate: String = "", color: String = "") {
        self.make = make
        self.model = model
        self.licensePlate = licensePlate
        self.color = color
    }

    var displayName: String {
        let base = [make, model].filter { !$0.isEmpty }.joined(separator: " ")
        if base.isEmpty { return licensePlate.isEmpty ? "—" : licensePlate }
        return licensePlate.isEmpty ? base : "\(base) · \(licensePlate)"
    }
}

// MARK: - Detailing Plan

@Model
final class DetailingPlan {
    var name: String = ""
    var planDescription: String = ""
    var price: Double = 0
    var isAddOn: Bool = false
    var sortOrder: Int = 0

    init(name: String = "", planDescription: String = "", price: Double = 0, isAddOn: Bool = false, sortOrder: Int = 0) {
        self.name = name
        self.planDescription = planDescription
        self.price = price
        self.isAddOn = isAddOn
        self.sortOrder = sortOrder
    }
}

// MARK: - Appointment

enum AppointmentStatus: String, Codable, CaseIterable {
    case scheduled
    case inProgress
    case completed
    case cancelled
}

@Model
final class Appointment {
    var title: String = ""
    var startDate: Date = Date()
    var endDate: Date = Date().addingTimeInterval(3600)
    var notes: String = ""
    var statusRaw: String = AppointmentStatus.scheduled.rawValue

    /// Minutes before start to fire a reminder. nil = no reminder.
    var reminderMinutesBefore: Int? = 60

    var customer: Customer?

    // Snapshot of the chosen vehicle text (kept simple; vehicle can also be linked separately).
    var vehicleInfo: String = ""

    // Chosen plans/add-ons captured as snapshots so the invoice stays correct even if plans change later.
    @Relationship(deleteRule: .cascade, inverse: \SelectedService.appointment)
    var selectedServices: [SelectedService]? = []

    @Relationship(deleteRule: .cascade, inverse: \CarPhoto.appointment)
    var photos: [CarPhoto]? = []

    @Relationship(deleteRule: .cascade, inverse: \HandoverForm.appointment)
    var handoverForms: [HandoverForm]? = []

    init(title: String = "", startDate: Date = Date(), endDate: Date = Date().addingTimeInterval(3600)) {
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
    }

    var status: AppointmentStatus {
        get { AppointmentStatus(rawValue: statusRaw) ?? .scheduled }
        set { statusRaw = newValue.rawValue }
    }

    var total: Double {
        (selectedServices ?? []).reduce(0) { $0 + $1.price }
    }

    func form(ofType type: HandoverType) -> HandoverForm? {
        (handoverForms ?? []).first { $0.type == type }
    }
}

// MARK: - Selected Service (snapshot of a plan on an appointment)

@Model
final class SelectedService {
    var name: String = ""
    var price: Double = 0
    var isAddOn: Bool = false
    var appointment: Appointment?

    init(name: String = "", price: Double = 0, isAddOn: Bool = false) {
        self.name = name
        self.price = price
        self.isAddOn = isAddOn
    }
}

// MARK: - Car Photo

enum CarZone: String, Codable, CaseIterable, Identifiable {
    case frontExterior
    case rearExterior
    case leftSide
    case rightSide
    case roof
    case wheels
    case engineBay
    case trunk
    case interiorFront
    case interiorRear
    case dashboard

    var id: String { rawValue }

    /// Localization key; resolved through Localizable.strings.
    var localizationKey: String { "zone.\(rawValue)" }

    /// The node name(s) in the 3D car model (CarModel.usdc) that correspond to this
    /// zone. Used to recolor the matching part and to map taps back to a zone.
    /// Only the 7 zones present in the model have node names; the rest are nil.
    var modelNodeNames: [String] {
        switch self {
        case .frontExterior:  return ["Car_Front"]
        case .rearExterior:   return ["Car_Back"]
        case .leftSide:       return ["LeftDoor"]
        case .rightSide:      return ["RightDoor"]
        case .roof:           return ["Car_Roof"]
        case .interiorFront:  return ["FrontInterior"]
        case .interiorRear:   return ["BackInterior"]
        default:              return []
        }
    }

    /// The 7 zones represented in the 3D model, in display order.
    static var modelZones: [CarZone] {
        [.frontExterior, .rearExterior, .leftSide, .rightSide, .roof, .interiorFront, .interiorRear]
    }

    /// Resolve a model node name back to its zone (for tap handling).
    static func zone(forNodeName name: String) -> CarZone? {
        modelZones.first { $0.modelNodeNames.contains(where: { name.contains($0) }) }
    }
}

enum PhotoStage: String, Codable, CaseIterable {
    case before
    case after
}

@Model
final class CarPhoto {
    var zoneRaw: String = CarZone.frontExterior.rawValue
    var stageRaw: String = PhotoStage.before.rawValue
    var imageData: Data? = nil
    var capturedAt: Date = Date()
    var appointment: Appointment?

    init(zone: CarZone, stage: PhotoStage, imageData: Data?) {
        self.zoneRaw = zone.rawValue
        self.stageRaw = stage.rawValue
        self.imageData = imageData
        self.capturedAt = Date()
    }

    var zone: CarZone { CarZone(rawValue: zoneRaw) ?? .frontExterior }
    var stage: PhotoStage { PhotoStage(rawValue: stageRaw) ?? .before }
}

// MARK: - Handover Forms (FreshRide Annahme / Übergabe)

enum HandoverType: String, Codable, CaseIterable, Identifiable {
    case annahme   // check-in / Fahrzeugannahme
    case uebergabe // check-out / Fahrzeugübergabe
    var id: String { rawValue }
    var titleKey: String { "handover.\(rawValue).title" }
}

/// Photo-publishing consent (only relevant for the Annahme form).
enum PhotoConsent: String, Codable, CaseIterable, Identifiable {
    case publish      // Veröffentlichung erlaubt
    case documentation // Nur zur Dokumentation
    case none         // Keine Aufnahmen
    var id: String { rawValue }
    var labelKey: String { "handover.consent.\(rawValue)" }
}

@Model
final class HandoverForm {
    var typeRaw: String = HandoverType.annahme.rawValue
    var customerName: String = ""
    var vehicleInfo: String = ""
    var licensePlate: String = ""
    var formDate: Date = Date()
    var notes: String = ""                 // Anmerkungen (Übergabe)
    var photoConsentRaw: String? = nil     // only for Annahme
    var signatureData: Data? = nil
    var signedAt: Date? = nil
    var appointment: Appointment?

    init(type: HandoverType) {
        self.typeRaw = type.rawValue
        self.formDate = Date()
    }

    var type: HandoverType { HandoverType(rawValue: typeRaw) ?? .annahme }
    var photoConsent: PhotoConsent? {
        get { photoConsentRaw.flatMap { PhotoConsent(rawValue: $0) } }
        set { photoConsentRaw = newValue?.rawValue }
    }
    var isSigned: Bool { signatureData != nil && signedAt != nil }
}

// MARK: - Business Settings (single record)

@Model
final class BusinessSettings {
    var businessName: String = ""
    var ownerName: String = ""
    var addressLine: String = ""
    var phone: String = ""
    var email: String = ""
    var taxNote: String = ""        // free-text footer for invoices, e.g. Kleinunternehmer note

    init() {}
}
