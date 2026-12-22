import QuackCore
import SpriteKit

/// The biplane on screen: the `Biplane` model in a livery, drawn afresh
/// whenever it is seen from a new side. The sprite turns to the heading, so
/// flying straight costs nothing; a roll, a swing on the ground, or the light
/// moving round the plane in a loop draws it again. The sim's `inverted` flips
/// at once, and the node rolls after it, easing, top toward the camera.
public final class PlaneNode: SKNode {
    private let sprite = SKSpriteNode()
    private let livery: Livery
    private let pointsPerUnit: CGFloat
    private var drawn: Drawn?

    /// The roll shown, 0 upright to 1 inverted, chasing the sim's flip.
    private(set) var rollShown: CGFloat = 0
    private var rollFrom: CGFloat = 0
    private var rollStart: TimeInterval?

    private struct Drawn: Equatable {
        var heading: CGFloat
        var roll: CGFloat
        var swing: CGFloat
        var propTurning: Bool
        var pixelScale: CGFloat
    }

    public init(livery: Livery, pointsPerMetre: CGFloat) {
        self.livery = livery
        pointsPerUnit = pointsPerMetre / CGFloat(Biplane.unitsPerMetre)
        super.init()
        let side = 2 * CGFloat(Biplane.reach) * pointsPerUnit
        sprite.size = CGSize(width: side, height: side)
        addChild(sprite)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    /// Stand upright or inverted at once, with no roll between.
    public func snap(inverted: Bool) {
        rollShown = inverted ? 1 : 0
        rollStart = nil
    }

    /// The roll in radians for this frame, easing toward the sim's `inverted`
    /// over `duration`, and back the same way in reverse.
    private func roll(toward inverted: Bool, at now: TimeInterval, over duration: TimeInterval)
        -> CGFloat
    {
        let target: CGFloat = inverted ? 1 : 0
        if rollShown != target && rollStart == nil {
            rollStart = now
            rollFrom = rollShown
        }
        if let start = rollStart {
            let t = min(1, (now - start) / max(0.01, duration))
            let eased = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
            rollShown = rollFrom + (target - rollFrom) * CGFloat(eased)
            if t >= 1 {
                rollShown = target
                rollStart = nil
            }
        }
        return rollShown * .pi
    }

    /// Show the plane as the sim has it. `swing` is how far round a plane
    /// turning on the ground has come, in radians.
    public func show(
        _ plane: PlaneState, swing: CGFloat = 0, propTurning: Bool = true, at now: TimeInterval,
        rollDuration: TimeInterval
    ) {
        zRotation = CGFloat(plane.heading)
        let roll = roll(toward: plane.inverted, at: now, over: rollDuration)
        let want = Drawn(
            heading: zRotation, roll: roll, swing: swing, propTurning: propTurning,
            pixelScale: SolidArt.pixelScale)
        if let drawn, drawn.roll == roll, drawn.swing == swing, drawn.propTurning == propTurning,
            drawn.pixelScale == want.pixelScale, abs(drawn.heading - want.heading) < 0.02
        {
            return
        }
        drawn = want
        let model = Biplane.model(emblem: livery.emblem, propTurning: propTurning)
        let pose = Biplane.pose(
            heading: Double(want.heading), roll: Double(roll), swing: Double(swing))
        let image = SolidArt.image(
            model.drawing(pose), reach: Biplane.reach,
            unit: pointsPerUnit * SolidArt.pixelScale, colours: livery.colours)
        if let image { sprite.texture = SKTexture(cgImage: image) }
    }
}
