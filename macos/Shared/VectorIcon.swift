import SwiftUI

/// Minimal SVG path parser for the same `pathData` strings the Android vector drawables use.
/// Supports absolute and relative M, L, H, V, C, S, Q, T, A, Z commands.
enum SVGPath {
    static func path(_ d: String) -> Path {
        var path = Path()
        var lexer = Lexer(d)
        var current = CGPoint.zero
        var start = CGPoint.zero
        var lastCubicControl: CGPoint?
        var lastQuadControl: CGPoint?
        var command: Character?

        func point(_ x: Double, _ y: Double, relative: Bool) -> CGPoint {
            relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
        }

        while true {
            lexer.skipSeparators()
            guard lexer.hasMore else { break }
            if let c = lexer.peek(), lexer.isCommand(c) {
                command = c
                lexer.advance()
            } else if command == nil {
                break
            }
            guard let cmd = command else { break }
            let rel = cmd.isLowercase
            switch Character(cmd.uppercased()) {
            case "M":
                guard let x = lexer.number(), let y = lexer.number() else { return path }
                let p = point(x, y, relative: rel)
                path.move(to: p)
                current = p
                start = p
                command = rel ? "l" : "L"
                lastCubicControl = nil
                lastQuadControl = nil
            case "L":
                guard let x = lexer.number(), let y = lexer.number() else { return path }
                current = point(x, y, relative: rel)
                path.addLine(to: current)
                lastCubicControl = nil
                lastQuadControl = nil
            case "H":
                guard let x = lexer.number() else { return path }
                current = CGPoint(x: rel ? current.x + x : x, y: current.y)
                path.addLine(to: current)
                lastCubicControl = nil
                lastQuadControl = nil
            case "V":
                guard let y = lexer.number() else { return path }
                current = CGPoint(x: current.x, y: rel ? current.y + y : y)
                path.addLine(to: current)
                lastCubicControl = nil
                lastQuadControl = nil
            case "C":
                guard let x1 = lexer.number(), let y1 = lexer.number(),
                      let x2 = lexer.number(), let y2 = lexer.number(),
                      let x = lexer.number(), let y = lexer.number() else { return path }
                let c1 = point(x1, y1, relative: rel)
                let c2 = point(x2, y2, relative: rel)
                current = point(x, y, relative: rel)
                path.addCurve(to: current, control1: c1, control2: c2)
                lastCubicControl = c2
                lastQuadControl = nil
            case "S":
                guard let x2 = lexer.number(), let y2 = lexer.number(),
                      let x = lexer.number(), let y = lexer.number() else { return path }
                let c1 = lastCubicControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                let c2 = point(x2, y2, relative: rel)
                current = point(x, y, relative: rel)
                path.addCurve(to: current, control1: c1, control2: c2)
                lastCubicControl = c2
                lastQuadControl = nil
            case "Q":
                guard let x1 = lexer.number(), let y1 = lexer.number(),
                      let x = lexer.number(), let y = lexer.number() else { return path }
                let c = point(x1, y1, relative: rel)
                current = point(x, y, relative: rel)
                path.addQuadCurve(to: current, control: c)
                lastQuadControl = c
                lastCubicControl = nil
            case "T":
                guard let x = lexer.number(), let y = lexer.number() else { return path }
                let c = lastQuadControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                current = point(x, y, relative: rel)
                path.addQuadCurve(to: current, control: c)
                lastQuadControl = c
                lastCubicControl = nil
            case "A":
                guard let rx = lexer.number(), let ry = lexer.number(),
                      let rotation = lexer.number(), let large = lexer.number(),
                      let sweep = lexer.number(), let x = lexer.number(), let y = lexer.number() else { return path }
                let target = point(x, y, relative: rel)
                addArc(to: &path, from: current, rx: rx, ry: ry, rotation: rotation,
                       large: large != 0, sweep: sweep != 0, to: target)
                current = target
                lastCubicControl = nil
                lastQuadControl = nil
            case "Z":
                path.closeSubpath()
                current = start
                lastCubicControl = nil
                lastQuadControl = nil
            default:
                return path
            }
        }
        return path
    }

    private static func addArc(to path: inout Path, from p0: CGPoint,
                               rx rx0: Double, ry ry0: Double, rotation: Double,
                               large: Bool, sweep: Bool, to p1: CGPoint) {
        var rx = abs(rx0)
        var ry = abs(ry0)
        guard rx > 0, ry > 0 else {
            path.addLine(to: p1)
            return
        }
        let phi = rotation * .pi / 180
        let cosPhi = cos(phi)
        let sinPhi = sin(phi)
        let dx = (p0.x - p1.x) / 2
        let dy = (p0.y - p1.y) / 2
        let x1p = cosPhi * dx + sinPhi * dy
        let y1p = -sinPhi * dx + cosPhi * dy
        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1 {
            let l = sqrt(lambda)
            rx *= l
            ry *= l
        }
        let num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
        let den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
        var coef = den == 0 ? 0 : sqrt(max(0, num / den))
        if large == sweep { coef = -coef }
        let cxp = coef * rx * y1p / ry
        let cyp = -coef * ry * x1p / rx
        let cx = cosPhi * cxp - sinPhi * cyp + (p0.x + p1.x) / 2
        let cy = sinPhi * cxp + cosPhi * cyp + (p0.y + p1.y) / 2

        func angle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            let dot = ux * vx + uy * vy
            let len = sqrt((ux * ux + uy * uy) * (vx * vx + vy * vy))
            guard len > 0 else { return 0 }
            var a = acos(min(1, max(-1, dot / len)))
            if ux * vy - uy * vx < 0 { a = -a }
            return a
        }

        let ux = (x1p - cxp) / rx
        let uy = (y1p - cyp) / ry
        let vx = (-x1p - cxp) / rx
        let vy = (-y1p - cyp) / ry
        var theta = angle(1, 0, ux, uy)
        var delta = angle(ux, uy, vx, vy)
        if !sweep && delta > 0 { delta -= 2 * .pi }
        if sweep && delta < 0 { delta += 2 * .pi }

        let segments = max(1, Int(ceil(abs(delta) / (.pi / 2))))
        let step = delta / Double(segments)
        let k = 4.0 / 3.0 * tan(step / 4)

        func map(_ p: CGPoint) -> CGPoint {
            CGPoint(
                x: cx + rx * (cosPhi * p.x) - ry * (sinPhi * p.y),
                y: cy + rx * (sinPhi * p.x) + ry * (cosPhi * p.y)
            )
        }

        for _ in 0..<segments {
            let cos1 = cos(theta), sin1 = sin(theta)
            let theta2 = theta + step
            let cos2 = cos(theta2), sin2 = sin(theta2)
            let c1 = CGPoint(x: cos1 - k * sin1, y: sin1 + k * cos1)
            let c2 = CGPoint(x: cos2 + k * sin2, y: sin2 - k * cos2)
            let end = CGPoint(x: cos2, y: sin2)
            path.addCurve(to: map(end), control1: map(c1), control2: map(c2))
            theta = theta2
        }
    }

    private struct Lexer {
        private let chars: [Character]
        private var index = 0

        init(_ string: String) { chars = Array(string) }

        var hasMore: Bool { index < chars.count }

        func peek() -> Character? { index < chars.count ? chars[index] : nil }

        mutating func advance() { index += 1 }

        mutating func skipSeparators() {
            while index < chars.count, chars[index] == " " || chars[index] == "," || chars[index] == "\n" || chars[index] == "\t" || chars[index] == "\r" {
                index += 1
            }
        }

        func isCommand(_ c: Character) -> Bool {
            "MmLlHhVvCcSsQqTtAaZz".contains(c)
        }

        mutating func number() -> Double? {
            skipSeparators()
            let start = index
            if index < chars.count, chars[index] == "+" || chars[index] == "-" { index += 1 }
            var sawDigit = false
            while index < chars.count, chars[index].isNumber {
                index += 1
                sawDigit = true
            }
            if index < chars.count, chars[index] == "." {
                index += 1
                while index < chars.count, chars[index].isNumber {
                    index += 1
                    sawDigit = true
                }
            }
            if sawDigit, index < chars.count, chars[index] == "e" || chars[index] == "E" {
                index += 1
                if index < chars.count, chars[index] == "+" || chars[index] == "-" { index += 1 }
                while index < chars.count, chars[index].isNumber { index += 1 }
            }
            guard sawDigit else { return nil }
            return Double(String(chars[start..<index]))
        }
    }
}

struct VectorArt {
    struct Shape {
        let path: Path
        let fill: Color?
        let stroke: Color?
        let width: Double
    }

    let viewBox: CGSize
    let shapes: [Shape]

    static func stroke(_ d: String, color: Color = .white, width: Double = 1.8, box: CGFloat = 24) -> VectorArt {
        VectorArt(viewBox: CGSize(width: box, height: box), shapes: [
            Shape(path: SVGPath.path(d), fill: nil, stroke: color, width: width)
        ])
    }
}

struct VectorIcon: View {
    let art: VectorArt
    /// Overrides stroke colour (used for the prayer icons' tint / dimming).
    var tint: Color? = nil

    var body: some View {
        GeometryReader { geo in
            let sx = geo.size.width / art.viewBox.width
            let sy = geo.size.height / art.viewBox.height
            ZStack {
                ForEach(art.shapes.indices, id: \.self) { index in
                    let shape = art.shapes[index]
                    let path = shape.path.applying(CGAffineTransform(scaleX: sx, y: sy))
                    if let fill = shape.fill {
                        path.fill(fill)
                    }
                    if let stroke = tint ?? shape.stroke, shape.width > 0 {
                        path.stroke(
                            stroke,
                            style: StrokeStyle(
                                lineWidth: shape.width * min(sx, sy),
                                lineCap: .round,
                                lineJoin: .round
                            )
                        )
                    }
                }
            }
        }
    }
}

/// The exact vector artwork from app/src/main/res/drawable.
enum Icons {
    static let fajr = VectorArt.stroke("M2,18H22 M8,18A4,4 0,0 1,16 18 M12,10V12 M6.5,12.5L7.5,13.5 M17.5,12.5L16.5,13.5 M16,3.5A3,3 0,1 0,19.5 7.5A2.4,2.4 0,0 1,16 3.5Z")
    static let sunrise = VectorArt.stroke("M7,18A5,5 0,0 1,17 18 M2,18H22 M4.2,11.5L5.6,12.9 M19.8,11.5L18.4,12.9 M12,8V2 M9.5,4.5L12,2L14.5,4.5")
    static let dhuhr = VectorArt.stroke("M8,12A4,4 0,1 0,16 12A4,4 0,1 0,8 12Z M12,2V4 M12,20V22 M2,12H4 M20,12H22 M4.9,4.9L6.3,6.3 M17.7,17.7L19.1,19.1 M4.9,19.1L6.3,17.7 M17.7,6.3L19.1,4.9")
    static let sunset = VectorArt.stroke("M7,18A5,5 0,0 1,17 18 M2,18H22 M4.2,11.5L5.6,12.9 M19.8,11.5L18.4,12.9 M12,2V8 M9.5,5.5L12,8L14.5,5.5")
    static let maghrib = VectorArt.stroke("M2,19H22 M16.5,15A6,6 0,1 1,11 5A4.6,4.6 0,0 0,16.5 15Z")
    static let midnight = VectorArt.stroke("M20,14.5A8,8 0,1 1,9.5 4A6.2,6.2 0,0 0,20 14.5Z M17,3V6 M15.5,4.5H18.5 M20.5,8V10 M19.5,9H21.5")

    static let pin = VectorArt.stroke("M12,21C12,21 5,14.8 5,9.5A7,7 0,0 1,19 9.5C19,14.8 12,21 12,21Z M9.5,9.5A2.5,2.5 0,1 0,14.5 9.5A2.5,2.5 0,1 0,9.5 9.5Z", width: 2)

    static let drop = VectorArt(viewBox: CGSize(width: 24, height: 24), shapes: [
        .init(path: SVGPath.path("M12,2C12,2 5,10 5,14.5A7,7 0,0 0,19 14.5C19,10 12,2 12,2Z"),
              fill: Color(argb: 0xFF93C5FD), stroke: nil, width: 0)
    ])

    static let sunny = VectorArt(viewBox: CGSize(width: 56, height: 56), shapes: [
        .init(path: SVGPath.path("M18,28A10,10 0,1 0,38 28A10,10 0,1 0,18 28Z"),
              fill: Color(argb: 0xFFFBBF24), stroke: nil, width: 0),
        .init(path: SVGPath.path("M28,5V11 M28,45V51 M5,28H11 M45,28H51 M11.7,11.7L16,16 M40,40L44.3,44.3 M11.7,44.3L16,40 M40,16L44.3,11.7"),
              fill: nil, stroke: Color(argb: 0xFFFBBF24), width: 3)
    ])

    static let cloudy = VectorArt(viewBox: CGSize(width: 56, height: 56), shapes: [
        .init(path: SVGPath.path("M17,40H41A9,9 0,0 0,41 22A13,13 0,0 0,16 25A7.5,7.5 0,0 0,17 40Z"),
              fill: Color(argb: 0xF2E2E8F0), stroke: nil, width: 0)
    ])

    static let rainy = VectorArt(viewBox: CGSize(width: 56, height: 56), shapes: [
        .init(path: SVGPath.path("M17,33H41A9,9 0,0 0,41 15A13,13 0,0 0,16 18A7.5,7.5 0,0 0,17 33Z"),
              fill: Color(argb: 0xF2CBD5E1), stroke: nil, width: 0),
        .init(path: SVGPath.path("M20,39L17,47 M29,39L26,47 M38,39L35,47"),
              fill: nil, stroke: Color(argb: 0xFF60A5FA), width: 3)
    ])

    static let snowy = VectorArt(viewBox: CGSize(width: 56, height: 56), shapes: [
        .init(path: SVGPath.path("M17,33H41A9,9 0,0 0,41 15A13,13 0,0 0,16 18A7.5,7.5 0,0 0,17 33Z"),
              fill: Color(argb: 0xF2E2E8F0), stroke: nil, width: 0),
        .init(path: SVGPath.path("M16.4,42A2.6,2.6 0,1 0,21.6 42A2.6,2.6 0,1 0,16.4 42Z M25.4,47A2.6,2.6 0,1 0,30.6 47A2.6,2.6 0,1 0,25.4 47Z M34.4,42A2.6,2.6 0,1 0,39.6 42A2.6,2.6 0,1 0,34.4 42Z"),
              fill: Color(argb: 0xFFE0F2FE), stroke: nil, width: 0)
    ])

    static func weather(code: Int) -> VectorArt {
        switch code {
        case 0, 1: return sunny
        case 51...67, 80...82, 95...99: return rainy
        case 71...77, 85, 86: return snowy
        default: return cloudy
        }
    }

    static let prayer = [fajr, sunrise, dhuhr, sunset, maghrib, midnight]
    static let prayerColors: [Color] = [
        Color(argb: 0xFF93C5FD), Color(argb: 0xFFFCD34D), Color(argb: 0xFFFBBF24),
        Color(argb: 0xFFFB923C), Color(argb: 0xFFF9A8D4), Color(argb: 0xFFC4B5FD),
    ]
}
