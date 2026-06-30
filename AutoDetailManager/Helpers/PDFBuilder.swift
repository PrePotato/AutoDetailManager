import Foundation
import UIKit

enum PDFBuilder {

    private static let pageSize = CGRect(x: 0, y: 0, width: 595, height: 842) // A4 @ 72dpi
    private static let margin: CGFloat = 48

    // MARK: - Invoice

    static func makeInvoice(appointment: Appointment, settings: BusinessSettings?) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: pageSize)
        let df = DateFormatter()
        df.dateStyle = .medium
        df.locale = .current

        let currency = NumberFormatter()
        currency.numberStyle = .currency
        currency.currencyCode = "EUR"
        currency.locale = .current

        return renderer.pdfData { ctx in
            ctx.beginPage()
            var y = margin

            y = drawTitle(NSLocalizedString("invoice.title", comment: ""), at: y)

            // Business block
            if let s = settings {
                let lines = [s.businessName, s.ownerName, s.addressLine, s.phone, s.email]
                    .filter { !$0.isEmpty }
                y = drawLines(lines, at: y, font: .systemFont(ofSize: 11))
            }
            y += 8

            // Customer block
            if let c = appointment.customer {
                y = drawLines([NSLocalizedString("invoice.billTo", comment: "")],
                              at: y, font: .boldSystemFont(ofSize: 11))
                let lines = [c.name, c.address, c.email].filter { !$0.isEmpty }
                y = drawLines(lines, at: y, font: .systemFont(ofSize: 11))
            }
            if !appointment.vehicleInfo.isEmpty {
                y = drawLines([NSLocalizedString("invoice.vehicle", comment: "") + ": " + appointment.vehicleInfo],
                              at: y, font: .systemFont(ofSize: 11))
            }
            y = drawLines([NSLocalizedString("invoice.date", comment: "") + ": " + df.string(from: appointment.startDate)],
                          at: y, font: .systemFont(ofSize: 11))
            y += 16

            // Line items header
            y = drawRow(left: NSLocalizedString("invoice.service", comment: ""),
                        right: NSLocalizedString("invoice.price", comment: ""),
                        at: y, font: .boldSystemFont(ofSize: 11))
            y = drawDivider(at: y)

            for svc in (appointment.selectedServices ?? []) {
                let priceStr = currency.string(from: NSNumber(value: svc.price)) ?? "\(svc.price)"
                y = drawRow(left: svc.name, right: priceStr, at: y, font: .systemFont(ofSize: 11))
            }

            y = drawDivider(at: y)
            let totalStr = currency.string(from: NSNumber(value: appointment.total)) ?? "\(appointment.total)"
            y = drawRow(left: NSLocalizedString("invoice.total", comment: ""),
                        right: totalStr, at: y, font: .boldSystemFont(ofSize: 13))

            // Footer / tax note
            if let note = settings?.taxNote, !note.isEmpty {
                y += 24
                _ = drawLines([note], at: y, font: .italicSystemFont(ofSize: 9))
            }
        }
    }

    // MARK: - Handover forms (FreshRide Annahme / Übergabe)

    static func makeHandover(_ form: HandoverForm) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: pageSize)
        let df = DateFormatter()
        df.dateStyle = .medium

        let navy = UIColor(red: 0x1B/255, green: 0x2A/255, blue: 0x4A/255, alpha: 1)
        let grey = UIColor(white: 0.4, alpha: 1)

        return renderer.pdfData { ctx in
            ctx.beginPage()

            // Brand header bar
            navy.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: pageSize.width, height: 108))
            ("FRESHRIDE" as NSString).draw(at: CGPoint(x: margin, y: 32),
                withAttributes: [.font: UIFont.boldSystemFont(ofSize: 24), .foregroundColor: UIColor.white])
            ("MOBILE DETAILING" as NSString).draw(at: CGPoint(x: margin, y: 64),
                withAttributes: [.font: UIFont.systemFont(ofSize: 11),
                                 .foregroundColor: UIColor(white: 0.7, alpha: 1)])
            let docTitle = NSLocalizedString(form.type == .annahme
                ? "handover.annahme.title" : "handover.uebergabe.title", comment: "")
            let titleAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 13), .foregroundColor: UIColor.white]
            let tw = (docTitle as NSString).size(withAttributes: titleAttr).width
            (docTitle as NSString).draw(at: CGPoint(x: pageSize.width - margin - tw, y: 40),
                                        withAttributes: titleAttr)

            var y: CGFloat = 150

            // Field with underline
            func fieldLine(_ label: String, value: String, lines: Int = 1) {
                (label.uppercased() as NSString).draw(at: CGPoint(x: margin, y: y),
                    withAttributes: [.font: UIFont.boldSystemFont(ofSize: 9.5), .foregroundColor: grey])
                y += 20
                for i in 0..<lines {
                    let path = UIBezierPath()
                    path.move(to: CGPoint(x: margin, y: y))
                    path.addLine(to: CGPoint(x: pageSize.width - margin, y: y))
                    UIColor(white: 0.78, alpha: 1).setStroke(); path.lineWidth = 0.8; path.stroke()
                    if i == 0 && !value.isEmpty {
                        (value as NSString).draw(at: CGPoint(x: margin + 2, y: y - 16),
                            withAttributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.black])
                    }
                    y += 26
                }
                y += 2
            }

            func paragraph(_ text: String) {
                let attr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10.5)]
                let r = CGRect(x: margin, y: y, width: pageSize.width - margin*2, height: 400)
                let h = (text as NSString).boundingRect(
                    with: CGSize(width: r.width, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin], attributes: attr, context: nil).height
                (text as NSString).draw(in: CGRect(x: margin, y: y, width: r.width, height: h + 4), withAttributes: attr)
                y += h + 10
            }

            fieldLine(NSLocalizedString("customers.name", comment: ""), value: form.customerName)
            fieldLine(NSLocalizedString("appointment.vehicle", comment: ""), value: form.vehicleInfo)
            fieldLine(NSLocalizedString("vehicle.plate", comment: ""), value: form.licensePlate)
            fieldLine(NSLocalizedString("invoice.date", comment: ""), value: df.string(from: form.formDate))
            y += 4

            let body: [String]
            if form.type == .annahme {
                body = [
                    "Ich übergebe mein Fahrzeug freiwillig an FreshRide Mobile Detailing zur Durchführung der vereinbarten Leistungen.",
                    "Ich bestätige die Übergabe des Fahrzeugschlüssels. FreshRide Mobile Detailing darf das Fahrzeug im Rahmen der vereinbarten Leistungen bewegen und auf geeignete Arbeitsflächen stellen.",
                    "Der Zustand des Fahrzeugs wurde vor Beginn der Arbeiten gemeinsam überprüft. Bereits vorhandene Auffälligkeiten oder Vorschäden wurden dokumentiert und können FreshRide Mobile Detailing nicht zugerechnet werden.",
                    "Zusätzliche Leistungen, die aufgrund des tatsächlichen Fahrzeugzustands erforderlich werden (z. B. Tierhaarentfernung oder starke Verschmutzung), werden nur nach vorheriger Rücksprache berechnet."
                ]
            } else {
                body = [
                    "Ich bestätige, dass ich mein Fahrzeug einschließlich des Fahrzeugschlüssels nach Abschluss der vereinbarten Leistungen erhalten habe.",
                    "Ich hatte die Möglichkeit, das Fahrzeug gemeinsam mit FreshRide Mobile Detailing zu überprüfen.",
                    "Mir sind bei der Übergabe keine neuen Schäden aufgefallen, die durch die durchgeführten Arbeiten entstanden sind. Eventuelle Beanstandungen wurden direkt vor Ort angesprochen und dokumentiert.",
                    "Ich bestätige die ordnungsgemäße Durchführung der vereinbarten Leistungen."
                ]
            }
            for p in body { paragraph(p) }

            // Annahme: photo consent checkboxes
            if form.type == .annahme {
                y += 2
                ("VORHER-/NACHHER-AUFNAHMEN" as NSString).draw(at: CGPoint(x: margin, y: y),
                    withAttributes: [.font: UIFont.boldSystemFont(ofSize: 9.5), .foregroundColor: grey])
                y += 20
                for consent in PhotoConsent.allCases {
                    let box = CGRect(x: margin, y: y, width: 12, height: 12)
                    navy.setStroke(); UIBezierPath(rect: box).stroke()
                    if form.photoConsent == consent {
                        navy.setFill(); UIBezierPath(rect: box.insetBy(dx: 2.5, dy: 2.5)).fill()
                    }
                    (NSLocalizedString(consent.labelKey, comment: "") as NSString).draw(
                        at: CGPoint(x: margin + 20, y: y - 1),
                        withAttributes: [.font: UIFont.systemFont(ofSize: 10.5)])
                    y += 22
                }
            }

            // Übergabe: remarks
            if form.type == .uebergabe {
                fieldLine(NSLocalizedString("handover.notes", comment: ""), value: form.notes, lines: 2)
            }

            y += 6
            fieldLine(NSLocalizedString("customers.name", comment: ""), value: form.customerName)

            // Signature
            (NSLocalizedString("waiver.signature", comment: "").uppercased() as NSString).draw(
                at: CGPoint(x: margin, y: y),
                withAttributes: [.font: UIFont.boldSystemFont(ofSize: 9.5), .foregroundColor: grey])
            y += 8
            if let sig = form.signatureData, let img = UIImage(data: sig) {
                let w: CGFloat = 180
                let h = w * (img.size.height / max(img.size.width, 1))
                img.draw(in: CGRect(x: margin, y: y, width: w, height: min(h, 70)))
                y += min(h, 70)
            } else {
                y += 50
            }
            let line = UIBezierPath()
            line.move(to: CGPoint(x: margin, y: y))
            line.addLine(to: CGPoint(x: pageSize.width - margin, y: y))
            UIColor(white: 0.78, alpha: 1).setStroke(); line.lineWidth = 0.8; line.stroke()
            if let signedAt = form.signedAt {
                let f2 = DateFormatter(); f2.dateStyle = .medium; f2.timeStyle = .short
                ((NSLocalizedString("waiver.signedOn", comment: "") + ": " + f2.string(from: signedAt)) as NSString)
                    .draw(at: CGPoint(x: margin, y: y + 4),
                          withAttributes: [.font: UIFont.systemFont(ofSize: 9), .foregroundColor: grey])
            }
        }
    }

    // MARK: - Drawing primitives

    @discardableResult
    private static func drawTitle(_ text: String, at y: CGFloat) -> CGFloat {
        let attr: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 22)]
        text.draw(at: CGPoint(x: margin, y: y), withAttributes: attr)
        return y + 36
    }

    @discardableResult
    private static func drawLines(_ lines: [String], at y: CGFloat, font: UIFont) -> CGFloat {
        var cursor = y
        let attr: [NSAttributedString.Key: Any] = [.font: font]
        for line in lines {
            line.draw(at: CGPoint(x: margin, y: cursor), withAttributes: attr)
            cursor += font.lineHeight + 2
        }
        return cursor
    }

    @discardableResult
    private static func drawRow(left: String, right: String, at y: CGFloat, font: UIFont) -> CGFloat {
        let attr: [NSAttributedString.Key: Any] = [.font: font]
        left.draw(at: CGPoint(x: margin, y: y), withAttributes: attr)
        let rightSize = (right as NSString).size(withAttributes: attr)
        right.draw(at: CGPoint(x: pageSize.width - margin - rightSize.width, y: y), withAttributes: attr)
        return y + font.lineHeight + 6
    }

    @discardableResult
    private static func drawDivider(at y: CGFloat) -> CGFloat {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: margin, y: y))
        path.addLine(to: CGPoint(x: pageSize.width - margin, y: y))
        UIColor.lightGray.setStroke()
        path.lineWidth = 0.5
        path.stroke()
        return y + 8
    }

    @discardableResult
    private static func drawWrapped(_ text: String, at y: CGFloat, font: UIFont) -> CGFloat {
        let attr: [NSAttributedString.Key: Any] = [.font: font]
        let rect = CGRect(x: margin, y: y,
                          width: pageSize.width - margin * 2,
                          height: pageSize.height - y - margin)
        (text as NSString).draw(in: rect, withAttributes: attr)
        let bounding = (text as NSString).boundingRect(
            with: CGSize(width: rect.width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attr, context: nil)
        return y + bounding.height
    }
}
