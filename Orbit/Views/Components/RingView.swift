import SwiftUI

/// SwiftUI shape that traces the solid arcs of a ring (i.e. everything that
/// isn't a gap). Used for previews and the "next ring" indicator. The in-game
/// rings are drawn inside the `Canvas` in `GameView` using the same math.
struct RingShape: Shape {
    var rotation: Double
    var gapSize: Double
    var gapCount: Int

    var animatableData: Double {
        get { rotation }
        set { rotation = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let half = gapSize / 2
        let step = (2 * .pi) / Double(max(1, gapCount))
        for i in 0..<max(1, gapCount) {
            let gapCenter = rotation + step * Double(i)
            let solidStart = gapCenter + half
            let solidEnd = gapCenter + step - half
            let startPoint = CGPoint(
                x: center.x + cos(solidStart) * radius,
                y: center.y + sin(solidStart) * radius
            )
            path.move(to: startPoint)
            path.addArc(
                center: center,
                radius: radius,
                startAngle: Angle(radians: solidStart),
                endAngle: Angle(radians: solidEnd),
                clockwise: false
            )
        }
        return path
    }
}

struct RingView: View {
    let ring: Ring

    var body: some View {
        RingShape(rotation: ring.rotation,
                  gapSize: ring.gapSize,
                  gapCount: ring.gapCount)
            .stroke(ring.color,
                    style: StrokeStyle(lineWidth: ring.thickness, lineCap: .round))
            .frame(width: ring.radius * 2, height: ring.radius * 2)
    }
}

#Preview {
    ZStack {
        Color.black
        RingView(ring: Ring(
            y: 0,
            radius: 120,
            thickness: 20,
            rotation: -.pi / 2,
            gapCount: 1,
            gapSize: .pi * 0.55,
            color: .cyan
        ))
    }
}
