import QuackCore
import SpriteKit

/// The guns and their shells on screen: a sandbag ring with a barrel that
/// tracks the plane, a flash when it fires, a wreck when it is knocked out;
/// shells as dark rounds with a short trail, and a burst where one hits.
enum HazardArt {
    static let barrelName = "barrel"

    static func gunNode(scale: CGFloat, palette: Palette) -> SKNode {
        let n = SKNode()
        let colours = SolidArt.Colours(of: { paint in
            let (c, alpha) = SolidArt.common(paint)
            return (palette.lit(c), alpha)
        })
        let pose = Props.pose(cameraDistance: 60)
        n.addChild(
            SolidArt.sprite(
                Props.emplacement, pose: pose, reach: Props.emplacementReach,
                pointsPerUnit: scale, colours: colours))
        // The barrel turns in the screen's plane, so its sprite does the turning.
        let barrel = SolidArt.sprite(
            Props.barrel, pose: pose, reach: Props.barrelReach, pointsPerUnit: scale,
            colours: colours)
        barrel.name = barrelName
        barrel.position = CGPoint(x: 0, y: CGFloat(Props.pivotHeight) * scale)
        barrel.zRotation = .pi / 3
        n.addChild(barrel)
        return n
    }

    /// Point the barrel at the plane, or leave it drooping on a dead gun.
    static func aim(_ gun: SKNode, at target: CGPoint, alive: Bool) {
        guard let barrel = gun.childNode(withName: barrelName) else { return }
        if alive {
            let dx = target.x - gun.position.x, dy = target.y - (gun.position.y + barrel.position.y)
            barrel.zRotation = atan2(dy, dx)
        } else {
            barrel.zRotation = -0.3
            gun.alpha = 0.55
        }
    }

    static func shellNode(scale: CGFloat) -> SKNode {
        let n = SKNode()
        let trail = SKShapeNode(
            rect: CGRect(
                x: -2.2 * scale, y: -0.12 * scale, width: 2.2 * scale, height: 0.24 * scale))
        trail.fillColor = SKColor(white: 0.2, alpha: 0.35)
        trail.strokeColor = .clear
        n.addChild(trail)
        let round = SKShapeNode(circleOfRadius: 0.3 * scale)
        round.fillColor = SKColor(white: 0.15, alpha: 1)
        round.strokeColor = .clear
        n.addChild(round)
        return n
    }

    /// A puff of smoke that grows and fades, at a hit or a muzzle.
    static func burst(at point: CGPoint, scale: CGFloat, in layer: SKNode, size: CGFloat = 3) {
        let puff = SKShapeNode(circleOfRadius: size * scale * 0.4)
        puff.fillColor = SKColor(white: 0.25, alpha: 0.7)
        puff.strokeColor = .clear
        puff.position = point
        layer.addChild(puff)
        puff.run(
            .sequence([
                .group([.scale(to: 2.5, duration: 0.6), .fadeOut(withDuration: 0.6)]),
                .removeFromParent(),
            ]))
    }
}
