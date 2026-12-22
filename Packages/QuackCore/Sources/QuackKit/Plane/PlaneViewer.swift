import QuackCore
import SwiftUI

/// The plane on a stand: it turns slowly by itself, and a drag turns it by
/// hand to be looked at from any side.
struct PlaneViewer: View {
    let livery: Livery
    /// 1 fits the plane from every side; more is bigger, and a wingtip may leave the frame.
    var zoom = 1.0
    @State private var yaw = -0.6
    @State private var pitch = 0.3
    /// The pose when the drag began, while one is on.
    @State private var grabbed: (yaw: Double, pitch: Double)?
    /// Left alone, the plane turns; a touch stops it for good.
    @State private var touched = false

    var body: some View {
        TimelineView(.animation(paused: touched)) { timeline in
            let drift = touched ? 0 : timeline.date.timeIntervalSinceReferenceDate * 0.35
            Canvas { context, size in
                let model = Biplane.model(emblem: livery.emblem, propTurning: false)
                let drawing = model.drawing(Biplane.pose(yaw: yaw + drift, pitch: pitch))
                let unit = min(size.width, size.height) / 205 * zoom
                context.withCGContext { cg in
                    cg.translateBy(x: size.width / 2, y: size.height / 2)
                    cg.scaleBy(x: unit, y: -unit)
                    SolidArt.draw(drawing, in: cg, colours: livery.colours)
                }
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    if grabbed == nil {
                        if !touched {
                            yaw += Date().timeIntervalSinceReferenceDate * 0.35
                            touched = true
                        }
                        grabbed = (yaw, pitch)
                    }
                    guard let from = grabbed else { return }
                    yaw = from.yaw + drag.translation.width * 0.012
                    pitch = from.pitch + drag.translation.height * 0.012
                }
                .onEnded { _ in grabbed = nil }
        )
        .accessibilityLabel(Text("Your plane. Drag to turn it.", bundle: .module))
    }
}
