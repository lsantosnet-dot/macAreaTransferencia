import AppKit

extension AnnotationColor {
    var nsColor: NSColor {
        switch self {
        case .red: .systemRed
        case .yellow: .systemYellow
        case .green: .systemGreen
        case .blue: .systemBlue
        case .black: .black
        case .white: .white
        }
    }
}

/// Desenha no contexto atual, que deve ter a origem no canto superior esquerdo.
/// O mesmo código serve para a tela e para a imagem final.
@MainActor
enum AnnotationRenderer {
    static func font(width: CGFloat) -> NSFont {
        .boldSystemFont(ofSize: 12 + width * 2)
    }

    static func draw(_ annotation: Annotation) {
        guard let first = annotation.points.first, let last = annotation.points.last else { return }
        var color = annotation.color.nsColor
        var width = annotation.width
        if annotation.tool == .highlighter {
            color = color.withAlphaComponent(0.35)
            width *= 5
        }
        color.set()

        let path = NSBezierPath()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        let shape = NSRect(
            x: min(first.x, last.x), y: min(first.y, last.y),
            width: abs(first.x - last.x), height: abs(first.y - last.y)
        )

        switch annotation.tool {
        case .pen, .highlighter:
            path.move(to: first)
            annotation.points.dropFirst().forEach { path.line(to: $0) }
        case .line:
            path.move(to: first)
            path.line(to: last)
        case .arrow:
            let length = 10 + width * 3
            let (left, right) = ScreenshotGeometry.arrowHead(from: first, to: last, length: length)
            path.move(to: first)
            // A haste para antes da ponta, para o bico ficar afiado.
            path.line(to: NSPoint(x: (left.x + right.x) / 2, y: (left.y + right.y) / 2))
            let head = NSBezierPath()
            head.move(to: last)
            head.line(to: left)
            head.line(to: right)
            head.close()
            head.fill()
        case .rectangle:
            path.appendRect(shape)
        case .ellipse:
            path.appendOval(in: shape)
        case .text:
            (annotation.text as NSString).draw(at: first, withAttributes: [
                .font: font(width: annotation.width),
                .foregroundColor: color,
            ])
            return
        }
        path.stroke()
    }
}
