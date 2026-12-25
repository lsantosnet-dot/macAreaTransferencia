import Foundation

public enum AnnotationTool: String, CaseIterable, Sendable {
    case pen, line, arrow, rectangle, ellipse, highlighter, text
}

public enum AnnotationColor: CaseIterable, Sendable {
    case red, yellow, green, blue, black, white
}

/// Um desenho sobre a captura, em coordenadas com origem no canto superior esquerdo.
public struct Annotation: Sendable {
    public var tool: AnnotationTool
    public var color: AnnotationColor
    public var width: CGFloat
    /// Caneta e marca-texto usam todos os pontos; as formas, o primeiro e o último.
    public var points: [CGPoint]
    public var text: String

    public init(tool: AnnotationTool, color: AnnotationColor, width: CGFloat, points: [CGPoint], text: String = "") {
        self.tool = tool
        self.color = color
        self.width = width
        self.points = points
        self.text = text
    }

    public mutating func drag(to point: CGPoint) {
        switch tool {
        case .pen, .highlighter:
            points.append(point)
        default:
            points = [points.first ?? point, point]
        }
    }
}

public enum ScreenshotGeometry {
    /// Retângulo entre dois cantos quaisquer, limitado a `bounds`.
    public static func rect(from a: CGPoint, to b: CGPoint, in bounds: CGRect) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
            .intersection(bounds)
    }

    /// Os dois vértices traseiros da ponta de uma seta que termina em `end`.
    public static func arrowHead(from start: CGPoint, to end: CGPoint, length: CGFloat) -> (CGPoint, CGPoint) {
        let angle = atan2(end.y - start.y, end.x - start.x)
        let spread = CGFloat.pi / 7
        func point(_ a: CGFloat) -> CGPoint {
            CGPoint(x: end.x - length * cos(a), y: end.y - length * sin(a))
        }
        return (point(angle - spread), point(angle + spread))
    }
}
