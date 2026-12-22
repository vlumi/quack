import Foundation

/// The parts of the plane with a shape of their own: wings, the duck, emblems.
extension Biplane {
    /// A wing or tailplane: one section carried along the span, rounded off at the tips.
    struct Wing: Sendable {
        var y: Double
        var xTE: Double
        var xLE: Double
        var thickness: Double
        var span: Double
        var bulge: Double

        /// The section from the trailing edge over the top to the leading
        /// edge and back underneath: along the chord, and up in thicknesses.
        static let section: [(Double, Double)] = [
            (0, 0), (0.18, 0.34), (0.4, 0.66), (0.62, 0.86), (0.8, 0.9), (0.93, 0.72), (1, 0.2),
            (0.97, -0.22), (0.8, -0.36), (0.5, -0.32), (0.22, -0.17),
        ]
        /// How far into the tip's rounding each ring stands, from the last out.
        static let tip: [Double] = [0.97, 0.85, 0.62, 0.32, 0]

        private func ring(z: Double, scale s: Double) -> [Vec3] {
            let mid = (xTE + xLE) / 2, chord = (xLE - xTE) * s
            return Wing.section.map {
                Vec3(mid + ($0.0 - 0.5) * chord, y + $0.1 * thickness * s, z)
            }
        }

        private func tipRings(side: Double) -> [[Vec3]] {
            Wing.tip.reversed().map {
                ring(z: side * (span + $0 * bulge), scale: (1 - $0 * $0).squareRoot())
            }
        }

        /// The whole wing, tip to tip.
        func solid() -> Solid {
            .loft(tipRings(side: -1).reversed() + tipRings(side: 1), paint: .wing, ink: Biplane.ink)
        }

        /// One half, from a root beside the fuselage out to its tip.
        func solid(from root: Double, side: Double) -> Solid {
            .loft([ring(z: root, scale: 1)] + tipRings(side: side), paint: .wing, ink: Biplane.ink)
        }

        /// The skin's height at x: the top's, or the underside's.
        func skin(at x: Double, top: Bool) -> Double {
            let f = (x - xTE) / (xLE - xTE)
            let pts = top ? Array(Wing.section[0...6]) : [(0, 0)] + Wing.section[7...].reversed()
            for (a, b) in zip(pts, pts.dropFirst()) where f <= b.0 {
                return y + thickness * (a.1 + (b.1 - a.1) * (f - a.0) / (b.0 - a.0))
            }
            return y
        }
    }

    static let upper = Wing(y: 36, xTE: -6, xLE: 60, thickness: 9, span: 82, bulge: 15)
    static let lower = Wing(y: -19, xTE: -14, xLE: 46, thickness: 6, span: 74, bulge: 13.5)

    // MARK: The duck

    static func pilot() -> [Solid] {
        let c = Vec3(-18, 23, 0)
        var eyes: [Decal] = []
        for side in [-1.0, 1.0] {
            let d = Vec3(0.42, 0.2, 0.88 * side).unit
            let (u, v) = Solid.across(d)
            let at = c + d * 10.3
            eyes.append(.disc(at: at, u: u, v: v, radius: 4.4, paint: .ink, sides: 12))
            eyes.append(.disc(at: at + d * 0.1, u: u, v: v, radius: 3.3, paint: .goggle, sides: 12))
            eyes.append(
                .disc(
                    at: at + d * 0.2 + Vec3(0.8, 0, 0), u: u, v: v, radius: 1.3, paint: .ink,
                    sides: 8))
        }
        let head = Solid.ellipsoid(at: c, radii: Vec3(10, 10, 10), paint: .duck, ink: ink)
            .painting(.helmet) { p in
                let r = p - c
                return r.y > 2 || (r.x < -3 && r.y > -7)
            }
            .with(decals: eyes)
        return [head, bill(from: c)]
    }

    /// A duck's bill: broad and flat, widest past the base, round at the
    /// tip, with two nostrils on top. Each ring is how far out from the
    /// head's middle, how far below it, and half its height and width.
    static func bill(from c: Vec3) -> Solid {
        let rings: [[Double]] = [
            [7.5, -3.4, 3.3, 5.5], [11, -3.7, 2.7, 6], [14.5, -4, 2.1, 5.9], [16.5, -4.2, 1.5, 5],
            [17.6, -4.3, 0.8, 3],
        ]
        let nostrils = [-1.0, 1.0].map { side in
            Decal.disc(
                at: c + Vec3(10.5, -0.75, side * 1.7), u: Vec3(0, 0, 1), v: Vec3(1, 0, 0),
                radius: 0.6, paint: .ink, sides: 8)
        }
        return Solid.loft(
            rings.map {
                Solid.ring(
                    at: c + Vec3($0[0], $0[1], 0), u: Vec3(0, 0, $0[3]), v: Vec3(0, $0[2], 0),
                    sides: 12)
            }, paint: .beak, ink: 1
        ).with(decals: nostrils)
    }

    // MARK: Emblems

    /// The company's mark as patches in the plane of u and v, laid on a skin by `lay`.
    static func emblem(
        _ kind: Livery.Emblem, radius r: Double, u: Vec3, v: Vec3,
        lay: @escaping (Double, Double) -> Vec3
    ) -> [Decal] {
        let n = u.cross(v)
        let disc = { (k: Double, paint: Paint) -> Decal in
            let pts = (0..<20).map { i -> Vec3 in
                let a = 2 * Double.pi * Double(i) / 20
                return lay(cos(a) * r * k, sin(a) * r * k)
            }
            return Decal(outline: pts, normal: n, paint: paint)
        }
        switch kind {
        case .roundel:
            return [disc(1, .emblemInk), disc(0.65, .emblemField), disc(0.3, .emblemInk)]
        case .star:
            let pts = (0..<10).map { i -> Vec3 in
                let a = Double.pi / 2 + Double(i) * Double.pi / 5
                let k = i.isMultiple(of: 2) ? r * 0.78 : r * 0.32
                return lay(cos(a) * k, sin(a) * k)
            }
            return [disc(1, .emblemField), Decal(outline: pts, normal: n, paint: .emblemInk)]
        case .checker:
            let h = 0.62 * r
            let square = { (x: Double, y: Double) -> Decal in
                Decal(
                    outline: [lay(x, y), lay(x + h, y), lay(x + h, y + h), lay(x, y + h)],
                    normal: n, paint: .emblemInk)
            }
            return [disc(1, .emblemInk), disc(0.88, .emblemField), square(-h, 0), square(0, -h)]
        }
    }

    static func finEmblems(_ kind: Livery.Emblem) -> [Decal] {
        [-1.0, 1.0].flatMap { side -> [Decal] in
            let u = Vec3(side, 0, 0), v = Vec3(0, 1, 0)
            return emblem(kind, radius: 8, u: u, v: v) { a, b in
                Vec3(-51.5 + side * a, 22 + b, side * 1.7)
            }
        }
    }

    /// A mark near each tip, on the top of a wing or underneath it.
    static func wingEmblems(_ kind: Livery.Emblem, wing: Wing, z: Double, top: Bool) -> [Decal] {
        let mid = (wing.xTE + wing.xLE) / 2
        let up = top ? 1.0 : -1.0
        return [-1.0, 1.0].flatMap { side -> [Decal] in
            emblem(kind, radius: 10, u: Vec3(1, 0, 0), v: Vec3(0, 0, -up)) { a, b in
                Vec3(mid + a, wing.skin(at: mid + a, top: top) + up * 0.3, side * z - up * b)
            }
        }
    }
}
