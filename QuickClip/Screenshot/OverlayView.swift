import AppKit
import SwiftUI

/// A tela congelada, a área selecionada e os desenhos.
final class OverlayView: NSView, NSTextFieldDelegate {
    private enum Drag {
        case selecting(anchor: NSPoint)
        case moving(offset: NSSize)
        case drawing
    }

    private let background: NSImage
    private let scale: CGFloat
    private let state = EditorState()
    private var selection = NSRect.zero
    private var annotations: [Annotation] = []
    private var current: Annotation?
    private var drag: Drag?
    private var textField: NSTextField?
    private var toolbar: NSView?

    /// Entrega a imagem final (PNG) ou pede para fechar.
    var onFinish: ((EditorAction, Data?) -> Void)?

    init(image: CGImage, size: NSSize, scale: CGFloat) {
        background = NSImage(cgImage: image, size: size)
        self.scale = scale
        super.init(frame: NSRect(origin: .zero, size: size))

        let hosting = NSHostingView(rootView: EditorToolbar(
            state: state,
            changed: { [weak self] in self?.toolChanged() },
            perform: { [weak self] in self?.perform($0) }
        ))
        hosting.frame.size = hosting.fittingSize
        hosting.isHidden = true
        addSubview(hosting)
        toolbar = hosting
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    // MARK: - Desenho

    override func draw(_ dirtyRect: NSRect) {
        drawBackground()

        let shade = NSBezierPath(rect: bounds)
        if !selection.isEmpty {
            shade.appendRect(selection)
            shade.windingRule = .evenOdd
        }
        NSColor.black.withAlphaComponent(0.45).setFill()
        shade.fill()

        guard !selection.isEmpty else {
            drawHint()
            return
        }

        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: selection).addClip()
        for annotation in annotations { AnnotationRenderer.draw(annotation) }
        if let current { AnnotationRenderer.draw(current) }
        NSGraphicsContext.restoreGraphicsState()

        NSColor.white.setStroke()
        NSBezierPath(rect: selection).stroke()
        NSColor.white.setFill()
        for corner in corners {
            NSBezierPath(ovalIn: NSRect(x: corner.x - 4, y: corner.y - 4, width: 8, height: 8)).fill()
        }
    }

    private func drawBackground() {
        background.draw(in: bounds, from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
    }

    private func drawHint() {
        let text = "Arraste para marcar a área · esc cancela" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: 18),
            .foregroundColor: NSColor.white,
        ]
        let size = text.size(withAttributes: attributes)
        text.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: 80), withAttributes: attributes)
    }

    // MARK: - Mouse

    private var corners: [NSPoint] {
        [
            NSPoint(x: selection.minX, y: selection.minY), NSPoint(x: selection.maxX, y: selection.minY),
            NSPoint(x: selection.maxX, y: selection.maxY), NSPoint(x: selection.minX, y: selection.maxY),
        ]
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        commitText()
        window?.makeFirstResponder(self)

        if let index = corners.firstIndex(where: { hypot($0.x - point.x, $0.y - point.y) < 10 }), !selection.isEmpty {
            // Redimensiona a partir do canto oposto.
            drag = .selecting(anchor: corners[(index + 2) % 4])
        } else if !selection.contains(point) {
            drag = .selecting(anchor: point)
            selection = .zero
            annotations = []
        } else if state.tool == .text {
            startText(at: point)
            return
        } else if let tool = state.tool {
            drag = .drawing
            current = Annotation(tool: tool, color: state.color, width: state.width, points: [point])
        } else {
            drag = .moving(offset: NSSize(width: point.x - selection.minX, height: point.y - selection.minY))
        }
        toolbar?.isHidden = true
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        switch drag {
        case .selecting(let anchor):
            selection = ScreenshotGeometry.rect(from: anchor, to: point, in: bounds)
        case .moving(let offset):
            selection.origin.x = max(0, min(point.x - offset.width, bounds.width - selection.width))
            selection.origin.y = max(0, min(point.y - offset.height, bounds.height - selection.height))
        case .drawing:
            current?.drag(to: point)
        case nil:
            return
        }
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard drag != nil else { return }
        drag = nil
        if let current, current.points.count > 1 {
            annotations.append(current)
        }
        current = nil
        if selection.width < 5 || selection.height < 5 {
            selection = .zero
        }
        placeToolbar()
        needsDisplay = true
    }

    /// Abaixo da área; se não couber, acima; em último caso, dentro dela.
    private func placeToolbar() {
        guard let toolbar else { return }
        toolbar.isHidden = selection.isEmpty
        let size = toolbar.frame.size
        var y = selection.maxY + 8
        if y + size.height > bounds.maxY { y = selection.minY - size.height - 8 }
        if y < 0 { y = selection.maxY - size.height - 8 }
        let x = max(8, min(selection.maxX - size.width, bounds.maxX - size.width - 8))
        toolbar.setFrameOrigin(NSPoint(x: x, y: max(8, y)))
    }

    // MARK: - Texto

    private func startText(at point: NSPoint) {
        let font = AnnotationRenderer.font(width: state.width)
        let height = ceil(font.ascender - font.descender) + 4
        let field = NSTextField(frame: NSRect(
            x: point.x - 2, y: point.y, width: max(120, selection.maxX - point.x), height: height
        ))
        field.font = font
        field.textColor = state.color.nsColor
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.delegate = self
        addSubview(field)
        textField = field
        window?.makeFirstResponder(field)
    }

    private func commitText() {
        guard let field = textField else { return }
        textField = nil
        let text = field.stringValue
        if !text.isEmpty {
            annotations.append(Annotation(
                tool: .text, color: state.color, width: state.width,
                points: [NSPoint(x: field.frame.minX + 2, y: field.frame.minY)], text: text
            ))
        }
        field.removeFromSuperview()
        needsDisplay = true
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            commitText()
        } else if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            textField?.removeFromSuperview()
            textField = nil
        } else {
            return false
        }
        window?.makeFirstResponder(self)
        return true
    }

    /// Cor e espessura valem também para o texto que está sendo digitado.
    private func toolChanged() {
        if state.tool != .text {
            commitText()
            window?.makeFirstResponder(self)
        } else if let field = textField {
            field.font = AnnotationRenderer.font(width: state.width)
            field.textColor = state.color.nsColor
        }
    }

    // MARK: - Teclado e ações

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53: perform(.cancel)
        case 36, 76: perform(.copy)
        default: super.keyDown(with: event)
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Durante a digitação, ⌘C e ⌘Z pertencem ao campo de texto.
        if textField == nil, event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command {
            switch event.charactersIgnoringModifiers {
            case "z": perform(.undo); return true
            case "c": perform(.copy); return true
            case "s": perform(.save); return true
            default: break
            }
        }
        return super.performKeyEquivalent(with: event)
    }

    private func perform(_ action: EditorAction) {
        commitText()
        switch action {
        case .undo:
            _ = annotations.popLast()
            needsDisplay = true
        case .copy, .save:
            guard !selection.isEmpty, let data = renderPNG() else { return }
            onFinish?(action, data)
        case .cancel:
            onFinish?(action, nil)
        }
    }

    /// A área selecionada, na resolução real da tela.
    private func renderPNG() -> Data? {
        let width = Int((selection.width * scale).rounded())
        let height = Int((selection.height * scale).rounded())
        guard width > 0, height > 0,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else { return nil }

        // Passa para as mesmas coordenadas da view (origem no topo).
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: -selection.minX, y: -selection.minY)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        drawBackground()
        for annotation in annotations { AnnotationRenderer.draw(annotation) }
        NSGraphicsContext.restoreGraphicsState()

        guard let image = context.makeImage() else { return nil }
        let bitmap = NSBitmapImageRep(cgImage: image)
        // Tamanho em pontos, para colar no tamanho certo em telas Retina.
        bitmap.size = selection.size
        return bitmap.representation(using: .png, properties: [:])
    }
}
