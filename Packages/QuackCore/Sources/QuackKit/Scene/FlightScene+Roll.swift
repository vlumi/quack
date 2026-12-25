import QuackCore
import SpriteKit

/// What the plane's drawing is told, and the fields' places.
extension FlightScene {
    /// A seat's plane as the sim has it. On the ground a plane never rolls:
    /// it swings round, so its drawing stands upright or inverted at once.
    func show(_ pilot: Pilot, seat: Int, on node: PlaneNode, at now: TimeInterval) {
        if pilot.phase.isOnGround { node.snap(inverted: pilot.plane.inverted) }
        node.show(
            pilot.plane, swing: swing(of: pilot), propTurning: propTurning(pilot, seat: seat),
            at: now, rollDuration: rollDuration)
    }

    /// How far round a plane swinging on the ground has come, in radians: a
    /// yaw, nose toward the camera. The sim flips its facing at the end,
    /// where half a turn and a flipped plane look the same.
    func swing(of pilot: Pilot) -> CGFloat {
        guard case .taxiing(let steps, _) = pilot.phase, case .turn(let elapsed) = steps.first
        else { return 0 }
        let t = min(1, elapsed / max(0.01, tuning.landing.turnTime))
        return CGFloat(.pi * (t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2))
    }

    /// The propeller stands still when the engine does: parked, wrecked, out
    /// of fuel, shot out, or falling.
    func propTurning(_ pilot: Pilot, seat: Int) -> Bool {
        switch pilot.phase {
        case .parked, .wrecked: return false
        default: break
        }
        return run.engineRunning(at: seat) && !run.engineShotOut(at: seat) && !pilot.falling
    }

    /// Each field at its lap nearest the plane. The approach guides are for
    /// the air: they fade out while the plane is on the ground or wrecked, and
    /// back in once it flies.
    func placeFields(near: (Double) -> CGFloat) {
        let inTheAir: CGFloat
        switch me.phase {
        case .flying, .approach, .goAround, .climbOut: inTheAir = 1
        default: inTheAir = 0
        }
        for (node, field) in zip(fieldNodes, run.model.strip.airfields) {
            node.position = CGPoint(x: near(field.start), y: field.elevation * scale)
            if let cones = node.childNode(withName: "cones") {
                cones.alpha += (inTheAir - cones.alpha) * 0.08
            }
        }
    }
}
