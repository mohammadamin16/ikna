import SwiftUI

enum Ink {
    static let night = Color(red: 0.105, green: 0.096, blue: 0.16)
    static let paper = Color(red: 0.975, green: 0.966, blue: 0.94)
    static let muted = Color(red: 0.35, green: 0.34, blue: 0.40)
    static let lilac = Color(red: 0.83, green: 0.79, blue: 0.98)
    static let amber = Color(red: 0.96, green: 0.76, blue: 0.46)
    static let line = night.opacity(0.16)
    static func serif(_ size: CGFloat) -> Font { .system(size: size, weight: .regular, design: .serif) }
}

struct Caption: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text.uppercased()).font(.system(size: 10, weight: .semibold, design: .monospaced)).tracking(1.4) }
}

struct InkButton: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 14, weight: .semibold)).padding(.horizontal, 17).padding(.vertical, 12)
            .foregroundStyle(Ink.paper).background(Ink.night, in: RoundedRectangle(cornerRadius: 10))
            .opacity(configuration.isPressed ? 0.8 : 1).scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
    }
}

/// An original, deterministic field plate: orbital tracks, star points and registration marks.
struct FieldPlate: View {
    let index: Int
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let tones = [Color(red: 0.21, green: 0.18, blue: 0.32), Color(red: 0.13, green: 0.27, blue: 0.25), Color(red: 0.32, green: 0.20, blue: 0.22)]
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(tones[index % 3]))
            for i in 0..<64 {
                let x = CGFloat((i * 337 + 97 * index + 43) % 997) / 997 * w
                let seed: Int = i * i * 31 + i * 17 + 19
                let y: CGFloat = CGFloat(seed % 499) * h / 499
                let r: CGFloat = i.isMultiple(of: 7) ? 2.4 : 1.1
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(0.65)))
            }
            var orbit = ctx
            orbit.translateBy(x: w * 0.68, y: h * 0.47); orbit.rotate(by: .degrees(-23 + Double(index % 3) * 12))
            let radii: [CGFloat] = [0.22, 0.41, 0.57, 0.75, 0.96, 1.18]
            for (i, r) in radii.enumerated() {
                let a = h * r * 1.8, b = h * r * 0.68
                orbit.stroke(Path(ellipseIn: CGRect(x: -a, y: -b, width: a * 2, height: b * 2)), with: .color(Ink.lilac.opacity(i == 2 ? 0.85 : 0.40)), lineWidth: i == 2 ? 1.5 : 0.8)
                let angle = Double(i * 51 + 40 + index * 21) * .pi / 180
                let d: CGFloat = i == 2 ? 12 : 5
                orbit.fill(Path(ellipseIn: CGRect(x: a * cos(angle) - d/2, y: b * sin(angle) - d/2, width: d, height: d)), with: .color(i == 2 ? Ink.amber : Ink.lilac))
            }
            let s = h * 0.14
            var star = Path(); star.move(to: CGPoint(x: 0, y: -s)); star.addQuadCurve(to: CGPoint(x: s * 0.65, y: 0), control: .zero); star.addQuadCurve(to: CGPoint(x: 0, y: s), control: .zero); star.addQuadCurve(to: CGPoint(x: -s * 0.65, y: 0), control: .zero); star.addQuadCurve(to: CGPoint(x: 0, y: -s), control: .zero)
            orbit.fill(star, with: .color(Ink.amber))
        }.accessibilityHidden(true)
    }
}
