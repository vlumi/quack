import Foundation

/// The ways a solid is made: a skin over rings, and what follows from it.
extension Solid {
    /// A skin stretched over rings of corners, each ring with as many corners
    /// as the last, closed at both ends.
    public static func loft(
        _ rings: [[Vec3]], paint: Paint, ink: Double = 0, alpha: Double = 1
    ) -> Solid {
        let n = rings[0].count
        var faces: [[Int]] = [Array(0..<n)]
        for r in 0..<(rings.count - 1) {
            for i in 0..<n {
                let j = (i + 1) % n
                faces.append([r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i])
            }
        }
        faces.append((0..<n).map { (rings.count - 1) * n + $0 })
        return Solid(
            vertices: rings.flatMap { $0 }, faces: faces, paint: paint, ink: ink, alpha: alpha)
    }

    /// An ellipse of corners round a centre, in the plane of u and v.
    public static func ring(
        at centre: Vec3, u: Vec3, v: Vec3, sides: Int
    ) -> [Vec3] {
        (0..<sides).map { i in
            let a = 2 * Double.pi * (Double(i) + 0.5) / Double(sides)
            return centre + u * cos(a) + v * sin(a)
        }
    }

    /// Two unit vectors square to an axis and to each other.
    static func across(_ axis: Vec3) -> (Vec3, Vec3) {
        let d = axis.unit
        let helper = abs(d.y) < 0.9 ? Vec3(0, 1, 0) : Vec3(1, 0, 0)
        let u = helper.cross(d).unit
        return (u, d.cross(u))
    }

    /// A round bar from a to b; four sides make a strut, many a barrel. A
    /// different `endRadius` tapers it.
    public static func rod(
        from a: Vec3, to b: Vec3, radius: Double, endRadius: Double? = nil, sides: Int = 4,
        paint: Paint, ink: Double = 0, alpha: Double = 1
    ) -> Solid {
        let (u, v) = across(b - a)
        let r2 = endRadius ?? radius
        return loft(
            [
                ring(at: a, u: u * radius, v: v * radius, sides: sides),
                ring(at: b, u: u * r2, v: v * r2, sides: sides),
            ], paint: paint, ink: ink, alpha: alpha)
    }

    public static func box(
        from lo: Vec3, to hi: Vec3, paint: Paint, ink: Double = 0, alpha: Double = 1
    ) -> Solid {
        let ring = { (x: Double) in
            [Vec3(x, lo.y, lo.z), Vec3(x, hi.y, lo.z), Vec3(x, hi.y, hi.z), Vec3(x, lo.y, hi.z)]
        }
        return loft([ring(lo.x), ring(hi.x)], paint: paint, ink: ink, alpha: alpha)
    }

    /// An egg: rings stacked along y, pole to pole.
    public static func ellipsoid(
        at centre: Vec3, radii: Vec3, rings: Int = 7, sides: Int = 14, paint: Paint,
        ink: Double = 0
    ) -> Solid {
        let stack = (0...rings).map { i -> [Vec3] in
            let a = Double.pi * (Double(i) + 0.35) / (Double(rings) + 0.7)
            let r = sin(a)
            return ring(
                at: centre + Vec3(0, -cos(a) * radii.y, 0), u: Vec3(radii.x * r, 0, 0),
                v: Vec3(0, 0, radii.z * r), sides: sides)
        }
        return loft(stack, paint: paint, ink: ink)
    }

    /// A flat outline in the xy plane, given thickness either side of z = 0.
    public static func plate(
        _ outline: [(Double, Double)], halfThickness t: Double, paint: Paint, ink: Double = 0
    ) -> Solid {
        loft(
            [outline.map { Vec3($0.0, $0.1, -t) }, outline.map { Vec3($0.0, $0.1, t) }],
            paint: paint, ink: ink)
    }
}
