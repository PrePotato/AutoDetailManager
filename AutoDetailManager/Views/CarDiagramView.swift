import SwiftUI

/// A top-down car diagram where each photographable zone is a tappable region.
/// Zones missing a photo (for the selected stage) are highlighted yellow, like the
/// guided sneaker-photo flow. Tapping a zone triggers capture for that zone.
struct CarDiagramView: View {
    /// Which zones are already covered for the currently selected stage.
    let coveredZones: Set<CarZone>
    /// The stage (before/after) currently being captured — affects the legend text.
    let stage: PhotoStage
    /// Called when the user taps a zone region.
    let onTapZone: (CarZone) -> Void

    // Zones shown on the diagram. Interior/engine/trunk are shown as labeled
    // chips below the car body since they aren't visible from a top-down outline.
    private let bodyZones: [CarZone] = [
        .frontExterior, .rearExterior, .leftSide, .rightSide, .roof, .wheels
    ]
    private let extraZones: [CarZone] = [
        .engineBay, .trunk, .interiorFront, .interiorRear, .dashboard
    ]

    private func color(for zone: CarZone) -> Color {
        coveredZones.contains(zone) ? Color.green.opacity(0.35) : Color.yellow.opacity(0.85)
    }
    private func stroke(for zone: CarZone) -> Color {
        coveredZones.contains(zone) ? .green : .orange
    }

    var body: some View {
        VStack(spacing: 14) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack {
                    // Car body outline (top-down view).
                    carBody(w: w, h: h)

                    // Roof (center).
                    zoneRegion(.frontExterior, rect: CGRect(x: w*0.30, y: h*0.04, width: w*0.40, height: h*0.16), w: w, h: h, label: "F")
                    zoneRegion(.rearExterior,  rect: CGRect(x: w*0.30, y: h*0.80, width: w*0.40, height: h*0.16), w: w, h: h, label: "H")
                    zoneRegion(.leftSide,      rect: CGRect(x: w*0.06, y: h*0.30, width: w*0.20, height: h*0.40), w: w, h: h, label: "L")
                    zoneRegion(.rightSide,     rect: CGRect(x: w*0.74, y: h*0.30, width: w*0.20, height: h*0.40), w: w, h: h, label: "R")
                    zoneRegion(.roof,          rect: CGRect(x: w*0.34, y: h*0.36, width: w*0.32, height: h*0.28), w: w, h: h, label: "D")
                    // Wheels as four small markers (single zone).
                    wheelMarkers(w: w, h: h)
                }
            }
            .frame(height: 320)
            .padding(.horizontal)

            // Extra (non-outline) zones as tappable chips.
            FlowChips(zones: extraZones, covered: coveredZones, onTap: onTapZone)
                .padding(.horizontal)

            // Legend.
            HStack(spacing: 16) {
                legendDot(.yellow, text: NSLocalizedString("diagram.missing", comment: ""))
                legendDot(.green, text: NSLocalizedString("diagram.done", comment: ""))
            }
            .font(.caption)
        }
    }

    // MARK: - Car body shape

    private func carBody(w: CGFloat, h: CGFloat) -> some View {
        let body = RoundedRectangle(cornerRadius: w * 0.18)
            .inset(by: 2)
        return body
            .fill(Color(.secondarySystemBackground))
            .overlay(body.stroke(Color.gray.opacity(0.4), lineWidth: 1.5))
            .frame(width: w * 0.62, height: h * 0.92)
    }

    private func zoneRegion(_ zone: CarZone, rect: CGRect, w: CGFloat, h: CGFloat, label: String) -> some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(color(for: zone))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(stroke(for: zone), lineWidth: 2))
            .overlay(
                Text(LocalizedStringKey(zone.localizationKey))
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .padding(2)
            )
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
            .onTapGesture { onTapZone(zone) }
    }

    private func wheelMarkers(w: CGFloat, h: CGFloat) -> some View {
        let covered = coveredZones.contains(.wheels)
        let c = covered ? Color.green.opacity(0.5) : Color.yellow
        let positions = [
            CGPoint(x: w*0.24, y: h*0.26), CGPoint(x: w*0.76, y: h*0.26),
            CGPoint(x: w*0.24, y: h*0.74), CGPoint(x: w*0.76, y: h*0.74)
        ]
        return ZStack {
            ForEach(0..<positions.count, id: \.self) { i in
                Circle()
                    .fill(c)
                    .overlay(Circle().stroke(covered ? .green : .orange, lineWidth: 2))
                    .frame(width: w*0.10, height: w*0.10)
                    .position(positions[i])
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { onTapZone(.wheels) }
    }

    private func legendDot(_ color: Color, text: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 12, height: 12)
            Text(text).foregroundStyle(.secondary)
        }
    }
}

/// Wrapping row of tappable zone chips for zones not shown on the car outline.
struct FlowChips: View {
    let zones: [CarZone]
    let covered: Set<CarZone>
    let onTap: (CarZone) -> Void

    var body: some View {
        // Simple two-column grid keeps layout predictable on small screens.
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach(zones) { zone in
                let isCovered = covered.contains(zone)
                Button { onTap(zone) } label: {
                    HStack {
                        Image(systemName: isCovered ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(isCovered ? .green : .orange)
                        Text(LocalizedStringKey(zone.localizationKey))
                            .font(.caption)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background((isCovered ? Color.green : Color.yellow).opacity(0.18),
                                in: RoundedRectangle(cornerRadius: 8))
                }
                .tint(.primary)
            }
        }
    }
}
