import SwiftUI
import UIKit
import MessageUI

// MARK: - Signature capture

struct SignatureCanvas: View {
    @Binding var paths: [[CGPoint]]
    @State private var current: [CGPoint] = []

    var body: some View {
        Canvas { ctx, _ in
            for stroke in paths + [current] {
                guard stroke.count > 1 else { continue }
                var p = Path()
                p.move(to: stroke[0])
                for pt in stroke.dropFirst() { p.addLine(to: pt) }
                ctx.stroke(p, with: .color(.primary), lineWidth: 2.5)
            }
        }
        .background(Color(.secondarySystemBackground))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in current.append(v.location) }
                .onEnded { _ in paths.append(current); current = [] }
        )
    }

    /// Renders the strokes into a PNG at the given size.
    static func image(from paths: [[CGPoint]], size: CGSize) -> Data? {
        guard !paths.isEmpty else { return nil }
        let renderer = UIGraphicsImageRenderer(size: size)
        let img = renderer.image { c in
            UIColor.clear.setFill()
            c.fill(CGRect(origin: .zero, size: size))
            UIColor.label.setStroke()
            for stroke in paths {
                guard stroke.count > 1 else { continue }
                let path = UIBezierPath()
                path.move(to: stroke[0])
                for pt in stroke.dropFirst() { path.addLine(to: pt) }
                path.lineWidth = 2.5
                path.stroke()
            }
        }
        return img.pngData()
    }
}

// MARK: - Share sheet (fallback for emailing PDFs)

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

// MARK: - Mail composer

struct MailAttachment {
    let data: Data
    let mimeType: String
    let fileName: String
}

struct MailView: UIViewControllerRepresentable {
    let recipient: String
    let subject: String
    let body: String
    var attachments: [MailAttachment] = []
    @Environment(\.dismiss) private var dismiss

    static var canSendMail: Bool { MFMailComposeViewController.canSendMail() }

    /// Convenience for a single attachment (keeps older call sites working).
    init(recipient: String, subject: String, body: String,
         attachmentData: Data, attachmentName: String) {
        self.recipient = recipient
        self.subject = subject
        self.body = body
        self.attachments = [MailAttachment(data: attachmentData,
                                           mimeType: "application/pdf",
                                           fileName: attachmentName)]
    }

    init(recipient: String, subject: String, body: String, attachments: [MailAttachment]) {
        self.recipient = recipient
        self.subject = subject
        self.body = body
        self.attachments = attachments
    }

    func makeCoordinator() -> Coordinator { Coordinator(dismiss: dismiss) }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let vc = MFMailComposeViewController()
        vc.mailComposeDelegate = context.coordinator
        if !recipient.isEmpty { vc.setToRecipients([recipient]) }
        vc.setSubject(subject)
        vc.setMessageBody(body, isHTML: false)
        for a in attachments {
            vc.addAttachmentData(a.data, mimeType: a.mimeType, fileName: a.fileName)
        }
        return vc
    }

    func updateUIViewController(_ vc: MFMailComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let dismiss: DismissAction
        init(dismiss: DismissAction) { self.dismiss = dismiss }
        func mailComposeController(_ controller: MFMailComposeViewController,
                                   didFinishWith result: MFMailComposeResult,
                                   error: Error?) {
            dismiss()
        }
    }
}

// MARK: - Image picker (camera or library)

struct ImagePicker: UIViewControllerRepresentable {
    let sourceType: UIImagePickerController.SourceType
    let onPick: (Data?) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = UIImagePickerController.isSourceTypeAvailable(sourceType) ? sourceType : .photoLibrary
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        init(_ parent: ImagePicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            let img = info[.originalImage] as? UIImage
            // Downscale to keep CloudKit/SwiftData payloads reasonable.
            let data = img?.jpegData(compressionQuality: 0.6)
            parent.onPick(data)
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onPick(nil)
            parent.dismiss()
        }
    }
}
