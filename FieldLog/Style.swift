import SwiftUI

extension Color {
    static let pine = Color(red: 0.025, green: 0.33, blue: 0.25)
    static let ink = Color(red: 0.05, green: 0.19, blue: 0.16)
    static let paper = Color(red: 0.96, green: 0.97, blue: 0.95)
    static let fog = Color(red: 0.33, green: 0.40, blue: 0.38)
    static let amber = Color(red: 0.61, green: 0.30, blue: 0.01)
}

extension Outcome {
    var icon: String {
        switch self {
        case .order: "bag.fill"
        case .followUp: "calendar.badge.clock"
        case .noOrder: "minus.circle.fill"
        case .closed: "lock.fill"
        }
    }

    var tint: Color {
        switch self {
        case .order: .pine
        case .followUp: Color(red: 0.25, green: 0.31, blue: 0.68)
        case .noOrder: .amber
        case .closed: .fog
        }
    }
}

struct ActionBar: View {
    let title: String
    let icon: String
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(.white)
                .background(enabled ? Color.pine : Color.fog.opacity(0.75), in: RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .disabled(!enabled)
        .padding(.horizontal, 20).padding(.vertical, 10)
        .background(Color.paper)
    }
}

// Vector artwork scales with the width of the phone.
struct HighStreet: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 390, y: size.height / 146)
            func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color, _ r: CGFloat = 0) {
                context.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), with: .color(color))
            }
            func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
            }
            let leaf = Color(red: 0.25, green: 0.58, blue: 0.42)
            let gold = Color(red: 1, green: 0.73, blue: 0.28)
            let cream = Color(red: 1, green: 0.95, blue: 0.81)
            oval(318, 8, 47, 47, gold)
            rect(295, 36, 50, 6, .white, 3)
            rect(308, 30, 21, 10, .white, 5)
            oval(-100, 68, 360, 144, Color(red: 0.68, green: 0.84, blue: 0.73))
            oval(125, 55, 395, 168, Color(red: 0.52, green: 0.76, blue: 0.61))
            oval(-130, 96, 510, 120, leaf)
            oval(146, 96, 360, 120, .pine)
            for (x, h) in [(25, 45), (52, 33), (188, 65), (212, 44), (347, 58), (374, 36)] {
                let x = CGFloat(x), h = CGFloat(h)
                oval(x - 12, 110 - h, 24, h * 0.8, x < 200 ? .pine : leaf)
                rect(x - 1, 110 - h / 2, 3, h / 2, .ink, 2)
            }
            var road = Path()
            road.move(to: CGPoint(x: 279, y: 110))
            road.addCurve(to: CGPoint(x: 61, y: 148), control1: CGPoint(x: 267, y: 130), control2: CGPoint(x: 107, y: 108))
            road.addLine(to: CGPoint(x: 164, y: 148))
            road.addCurve(to: CGPoint(x: 295, y: 110), control1: CGPoint(x: 187, y: 128), control2: CGPoint(x: 302, y: 135))
            context.fill(road, with: .color(cream))
            rect(232, 49, 94, 64, cream, 3)
            rect(228, 42, 102, 13, .ink, 4)
            rect(241, 78, 40, 28, .pine, 2)
            rect(244, 81, 34, 22, .mint.opacity(0.65))
            rect(260, 80, 2, 24, .pine)
            rect(289, 78, 26, 35, .ink, 2)
            rect(293, 82, 18, 17, leaf, 1)
            oval(292, 101, 3, 3, gold)
            for i in 0..<9 {
                let x = CGFloat(225 + i * 12)
                let color = i.isMultiple(of: 2) ? gold : .white
                rect(x, 53, 12, 13, color)
                oval(x, 60, 12, 12, color)
            }
            for x in [100, 119, 157] {
                let y: CGFloat = x == 119 ? 27 : 41
                var bird = Path()
                bird.move(to: CGPoint(x: CGFloat(x) - 6, y: y))
                bird.addLine(to: CGPoint(x: CGFloat(x), y: y + 3))
                bird.addLine(to: CGPoint(x: CGFloat(x) + 6, y: y - 1))
                context.stroke(bird, with: .color(.pine), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}
