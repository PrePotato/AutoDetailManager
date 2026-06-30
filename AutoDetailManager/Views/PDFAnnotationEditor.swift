import SwiftUI
import PencilKit
import PDFKit
import UIKit

/// A full-screen editor that renders a PDF page as the background and lets the user
/// draw on top of it with Apple Pencil (or finger). On export, the ink is flattened
/// onto the PDF so the annotations become part of the document.
struct PDFAnnotationEditor: View {
    /// The source PDF (e.g. a freshly generated handover form).
    let basePDF: Data
    /// File name used when sharing/saving/emailing.
    let fileName: String
    /// Optional recipient for the email path.
    let recipientEmail: String

    @Environment(\.dismiss) private var dismiss
    @State private var canvasView = PKCanvasView()
    @State private var toolPicker = PKToolPicker()
    @State private var pageImage: UIImage?
    @State private var pageSize: CGSize = .zero

    @State private var showingShare = false
    @State private var showingMail = false
    @State private var exportURL: URL?
    @State private var exportData: Data?

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ScrollView([.vertical, .horizontal]) {
                    ZStack(alignment: .topLeading) {
                        if let img = pageImage {
                            Image(uiImage: img)
                                .resizable()
                                .frame(width: displaySize(in: geo.size).width,
                                       height: displaySize(in: geo.size).height)
                        }
                        PencilCanvas(canvasView: $canvasView, toolPicker: $toolPicker)
                            .frame(width: displaySize(in: geo.size).width,
                                   height: displaySize(in: geo.size).height)
                    }
                }
            }
            .navigationTitle(LocalizedStringKey("annotate.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        canvasView.drawing = PKDrawing()
                    } label: { Image(systemName: "trash") }
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button {
                        prepareExport()
                        showingShare = true
                    } label: { Label(LocalizedStringKey("annotate.save"), systemImage: "square.and.arrow.down") }
                    Spacer()
                    Button {
                        prepareExport()
                        showingMail = true
                    } label: { Label(LocalizedStringKey("annotate.email"), systemImage: "envelope") }
                }
            }
            .onAppear(perform: loadPage)
            .sheet(isPresented: $showingShare) {
                if let url = exportURL { ShareSheet(items: [url]) }
            }
            .sheet(isPresented: $showingMail) {
                if let data = exportData {
                    if MailView.canSendMail {
                        MailView(recipient: recipientEmail,
                                 subject: NSLocalizedString("handover.emailSubject", comment: ""),
                                 body: NSLocalizedString("handover.emailBody", comment: ""),
                                 attachments: [MailAttachment(data: data, mimeType: "application/pdf", fileName: fileName)])
                    } else if let url = exportURL {
                        ShareSheet(items: [url])
                    }
                }
            }
        }
    }

    // MARK: - Layout

    private func displaySize(in available: CGSize) -> CGSize {
        guard pageSize.width > 0 else { return available }
        let scale = available.width / pageSize.width
        return CGSize(width: pageSize.width * scale, height: pageSize.height * scale)
    }

    // MARK: - Rendering the base page

    private func loadPage() {
        guard let doc = PDFDocument(data: basePDF), let page = doc.page(at: 0) else { return }
        let bounds = page.bounds(for: .mediaBox)
        pageSize = bounds.size
        // Render at 2x for crisp on-screen display.
        let scale: CGFloat = 2
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: bounds.width * scale, height: bounds.height * scale))
        pageImage = renderer.image { ctx in
            UIColor.white.set()
            ctx.fill(CGRect(origin: .zero, size: CGSize(width: bounds.width * scale, height: bounds.height * scale)))
            ctx.cgContext.translateBy(x: 0, y: bounds.height * scale)
            ctx.cgContext.scaleBy(x: scale, y: -scale)
            page.draw(with: .mediaBox, to: ctx.cgContext)
        }
    }

    // MARK: - Flatten ink onto the PDF

    private func prepareExport() {
        let data = flattenedPDF()
        exportData = data
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try? data.write(to: url)
        exportURL = url
    }

    private func flattenedPDF() -> Data {
        guard let doc = PDFDocument(data: basePDF), let page = doc.page(at: 0) else { return basePDF }
        let bounds = page.bounds(for: .mediaBox)

        // Render the Pencil drawing to an image at the PDF's coordinate size.
        let inkImage = canvasView.drawing.image(from: CGRect(origin: .zero, size: displayContentSize()),
                                                scale: UIScreen.main.scale)

        let format = UIGraphicsPDFRendererFormat()
        let renderer = UIGraphicsPDFRenderer(bounds: bounds, format: format)
        return renderer.pdfData { ctx in
            ctx.beginPage()
            let cg = ctx.cgContext
            // Draw original PDF page.
            cg.saveGState()
            cg.translateBy(x: 0, y: bounds.height)
            cg.scaleBy(x: 1, y: -1)
            page.draw(with: .mediaBox, to: cg)
            cg.restoreGState()
            // Draw ink scaled to the page.
            inkImage.draw(in: bounds)
        }
    }

    /// The canvas content size in points; mirrors the displayed page aspect.
    private func displayContentSize() -> CGSize {
        // The canvas was shown at displaySize; PKDrawing.image takes a rect in canvas
        // coordinates. We use the page's own size so ink maps 1:1 to the PDF.
        return pageSize == .zero ? CGSize(width: 595, height: 842) : pageSize
    }
}

/// UIViewRepresentable wrapper around PKCanvasView with the system tool picker.
struct PencilCanvas: UIViewRepresentable {
    @Binding var canvasView: PKCanvasView
    @Binding var toolPicker: PKToolPicker

    func makeUIView(context: Context) -> PKCanvasView {
        canvasView.backgroundColor = .clear
        canvasView.isOpaque = false
        // Allow both finger and Pencil so it works on iPhone too.
        canvasView.drawingPolicy = .anyInput
        toolPicker.setVisible(true, forFirstResponder: canvasView)
        toolPicker.addObserver(canvasView)
        DispatchQueue.main.async { canvasView.becomeFirstResponder() }
        return canvasView
    }

    func updateUIView(_ uiView: PKCanvasView, context: Context) {}
}
