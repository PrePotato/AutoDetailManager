import Foundation

/// Computes which car zones still need before/after photos for an appointment.
struct PhotoCoverage {
    let zone: CarZone
    let hasBefore: Bool
    let hasAfter: Bool

    var isComplete: Bool { hasBefore && hasAfter }
}

enum PhotoCoverageCalculator {
    static func coverage(for appointment: Appointment) -> [PhotoCoverage] {
        let photos = appointment.photos ?? []
        return CarZone.allCases.map { zone in
            let zonePhotos = photos.filter { $0.zone == zone }
            let hasBefore = zonePhotos.contains { $0.stage == .before }
            let hasAfter = zonePhotos.contains { $0.stage == .after }
            return PhotoCoverage(zone: zone, hasBefore: hasBefore, hasAfter: hasAfter)
        }
    }

    /// Zones missing at least one of before/after.
    static func missingZones(for appointment: Appointment) -> [PhotoCoverage] {
        coverage(for: appointment).filter { !$0.isComplete }
    }

    static func completionFraction(for appointment: Appointment) -> Double {
        let all = coverage(for: appointment)
        guard !all.isEmpty else { return 0 }
        let slots = all.count * 2
        let filled = all.reduce(0) { $0 + ($1.hasBefore ? 1 : 0) + ($1.hasAfter ? 1 : 0) }
        return Double(filled) / Double(slots)
    }
}
