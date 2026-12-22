import Foundation

/// The courier's plane as a model: a cartoon Camel with the duck at the
/// stick. Design units, 24 to the metre: x toward the nose, y up, z toward
/// the camera when the plane flies to the right.
public enum Biplane {
    public static let unitsPerMetre = 24.0
    public static let cameraDistance = 900.0
    /// Nothing of the plane reaches further than this from its origin, drawn.
    public static let reach = 136.0
    static let ink = 1.5

    struct Airframe: Sendable {
        var model: Model
        var fin = 0
        var upperWing = 0
        var lowerWing = 0
    }

    static let turning = airframe(propTurning: true)
    static let stopped = airframe(propTurning: false)

    /// The plane wearing an emblem, its propeller a blur or standing still.
    public static func model(emblem: Livery.Emblem, propTurning: Bool = true) -> Model {
        let frame = propTurning ? turning : stopped
        return frame.model
            .adding(finEmblems(emblem), to: frame.fin)
            .adding(wingEmblems(emblem, wing: upper, z: 70, top: true), to: frame.upperWing)
            .adding(wingEmblems(emblem, wing: lower, z: 58, top: false), to: frame.lowerWing)
    }

    static func airframe(propTurning: Bool) -> Airframe {
        var solids = tail()
        solids.append(fuselage())
        let fin = solids.count
        solids.append(
            .plate(
                [(-66, 4), (-60, 38), (-57, 41), (-52, 40), (-30, 11)], halfThickness: 1.5,
                paint: .body, ink: ink))
        solids += undercarriage()
        let lowerWing = solids.count
        solids.append(lower.solid())
        solids += rigging()
        let upperWing = solids.count
        solids.append(upper.solid())
        solids += gun() + pilot() + propeller(turning: propTurning)
        return Airframe(
            model: Model(solids, tolerance: 6), fin: fin, upperWing: upperWing, lowerWing: lowerWing
        )
    }

    // MARK: Fuselage

    /// Half the fuselage's height at x: the old side view's curve, nose rounded.
    static func halfHeight(_ x: Double) -> Double {
        if x <= 14 {
            let t = (-68 + (4624 + 40 * (x + 64)).squareRoot()) / 20
            return 5 * (1 - t) * (1 - t) + 24 * t * (1 - t) + 15 * t * t
        }
        if x <= 58 { return 15 - 2 * (x - 14) / 44 }
        return 13 * max(0, 1 - pow((x - 58) / 13, 2)).squareRoot()
    }

    /// Half its width: slim at the tail, nearly round from the cockpit on.
    static func halfWidth(_ x: Double) -> Double {
        min(halfHeight(x) * 0.95, 2.4 + (x + 64) * 0.21)
    }

    static func fuselage() -> Solid {
        let stations: [Double] = [
            -64, -54, -44, -34, -24, -12, 0, 14, 30, 48, 58, 63, 67, 70, 70.8,
        ]
        let rings = stations.map { x in
            Solid.ring(
                at: Vec3(x, 0, 0), u: Vec3(0, 0, halfWidth(x)), v: Vec3(0, halfHeight(x), 0),
                sides: 14)
        }
        let cockpit = (0..<18).map { i -> Vec3 in
            let a = 2 * Double.pi * Double(i) / 18
            let x = -18 + 12 * cos(a), z = 0.62 * halfWidth(x) * sin(a)
            let y = halfHeight(x) * (1 - pow(z / halfWidth(x), 2)).squareRoot()
            return Vec3(x, y + 0.3, z)
        }
        return Solid.loft(rings, paint: .body, ink: ink)
            .painting(.trim) { $0.x > 48 }
            .with(decals: [Decal(outline: cockpit, normal: Vec3(0, 1, 0), paint: .ink)])
    }

    /// The fuselage's skin over or under x, z out from the middle.
    static func skin(at x: Double, z: Double, top: Bool) -> Double {
        let y = halfHeight(x) * max(0, 1 - pow(z / halfWidth(x), 2)).squareRoot()
        return top ? y : -y
    }

    static func tail() -> [Solid] {
        let plane = Wing(y: 0, xTE: -74, xLE: -40, thickness: 4, span: 16, bulge: 9)
        return [plane.solid(from: -4.5, side: -1), plane.solid(from: 4.5, side: 1)]
    }

    static func gun() -> [Solid] {
        [
            .box(from: Vec3(4, 15.2, -3), to: Vec3(10, 22.5, 3), paint: .ink),
            .rod(
                from: Vec3(10, 18.2, 0), to: Vec3(42, 18.2, 0), radius: 2.4, sides: 8,
                paint: .gunMetal, ink: 0.7),
            .rod(
                from: Vec3(42, 18.2, 0), to: Vec3(47, 18.2, 0), radius: 1.2, sides: 6, paint: .ink),
            Solid.loft(
                [
                    [Vec3(2, 14.4, -8), Vec3(6, 14.4, -8), Vec3(6, 14.4, 8), Vec3(2, 14.4, 8)],
                    [Vec3(-2, 25, -8), Vec3(1, 25, -8), Vec3(1, 25, 8), Vec3(-2, 25, 8)],
                ], paint: .glass, ink: 0.7, alpha: 0.6),
        ]
    }

    // MARK: Wheels, struts, propeller

    static func undercarriage() -> [Solid] {
        var out: [Solid] = [
            .rod(from: Vec3(-58, -5, 0), to: Vec3(-64, -13, 0), radius: 1.6, paint: .ink),
            .rod(from: Vec3(36, -31, -17), to: Vec3(36, -31, 17), radius: 1.2, paint: .ink),
        ]
        for side in [-1.0, 1.0] {
            let hub = { (z: Double, facing: Double) in
                Decal.disc(
                    at: Vec3(36, -32, z), u: Vec3(1, 0, 0), v: Vec3(0, facing, 0), radius: 3.2,
                    paint: .wing, sides: 10)
            }
            // The legs hang from under the lower wing; through it, nothing could order them.
            for x in [28.0, 42.0] {
                let top = Vec3(x, lower.skin(at: x, top: false) - 1.8, side * 11)
                out.append(.rod(from: top, to: Vec3(36, -30, side * 16), radius: 1.5, paint: .ink))
            }
            out.append(
                Solid.rod(
                    from: Vec3(36, -32, side * 17.5), to: Vec3(36, -32, side * 22.5), radius: 9,
                    sides: 16, paint: .ink
                ).with(decals: [hub(side * 22.7, side), hub(side * 17.3, -side)]))
        }
        return out
    }

    /// Interplane struts with their crossed wires out on the wings, and the
    /// cabane struts that carry the upper wing over the fuselage.
    static func rigging() -> [Solid] {
        var out: [Solid] = []
        for side in [-1.0, 1.0] {
            let z = side * 66, c = side * 9
            let strut = { (a: Double, b: Double, z: Double, r: Double) in
                Solid.rod(
                    from: Vec3(a, lower.skin(at: a, top: true) + 0.2, z),
                    to: Vec3(b, upper.skin(at: b, top: false) - 0.2, z), radius: r, paint: .ink)
            }
            out += [strut(4, 18, z, 1.6), strut(34, 48, z, 1.6), strut(4, 48, z, 0.6)]
            out.append(strut(34, 18, z, 0.6))
            for (a, b) in [(12.0, 20.0), (38.0, 44.0)] {
                out.append(
                    .rod(
                        from: Vec3(a, skin(at: a, z: c, top: true) + 0.2, c),
                        to: Vec3(b, upper.skin(at: b, top: false) - 0.2, c), radius: 1.4,
                        paint: .ink))
            }
        }
        return out
    }

    static func propeller(turning: Bool) -> [Solid] {
        let hub: [Solid] = [
            .rod(from: Vec3(70.5, 0, 0), to: Vec3(74.2, 0, 0), radius: 4.5, sides: 10, paint: .ink),
            .rod(
                from: Vec3(75.8, 0, 0), to: Vec3(81, 0, 0), radius: 4.5, endRadius: 1.4, sides: 10,
                paint: .ink),
        ]
        let disc: Solid
        if turning {
            disc = .rod(
                from: Vec3(74.2, 0, 0), to: Vec3(75.8, 0, 0), radius: 24, sides: 24, paint: .blur,
                alpha: 0.26)
        } else {
            let u = Vec3(0, 22, 9), v = Vec3(0, -1.3, 3.2)
            disc = .loft(
                [
                    Solid.ring(at: Vec3(74.2, 0, 0), u: u, v: v, sides: 12),
                    Solid.ring(at: Vec3(75.8, 0, 0), u: u, v: v, sides: 12),
                ], paint: .wood, ink: 0.8)
        }
        return [hub[0], disc, hub[1]]
    }
}

/// How the plane is looked at in the game.
extension Biplane {
    /// The camera stands a little above the strip, so a level plane shows
    /// the top of its wings.
    public static let elevation = 0.14
    /// Toward the sun as the camera sees it: high, ahead, and over the shoulder.
    public static let light = Vec3(0.28, 0.62, 0.73)

    /// The pose of a plane drawn in a sprite that is itself turned to
    /// `heading`: rolled about its long axis (top toward the camera), swung
    /// round on the ground by `swing` (nose toward the camera), seen from the
    /// camera's height. Turning the sprite is all a change of heading needs,
    /// but for the light and the camera's height, which stay with the world.
    public static func pose(heading: Double, roll: Double, swing: Double = 0) -> Pose {
        let turn = Rotation.z(heading)
        let facing: Double = cos(heading) >= 0 ? 1 : -1
        let world = Rotation.x(elevation) * Rotation.y(-swing * facing) * turn * Rotation.x(roll)
        return Pose(
            rotation: turn.transposed * world, light: turn.transposed * light,
            cameraDistance: cameraDistance)
    }

    /// The plane on a stand, turned freely: `yaw` about its upright axis,
    /// then `pitch` tipping the top toward the camera.
    public static func pose(yaw: Double, pitch: Double) -> Pose {
        Pose(
            rotation: Rotation.x(pitch) * Rotation.y(yaw), light: light,
            cameraDistance: cameraDistance)
    }
}
