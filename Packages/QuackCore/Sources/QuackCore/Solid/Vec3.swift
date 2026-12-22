import Foundation

/// A point or direction in a model's space: x forward, y up, z toward the camera.
public struct Vec3: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var z: Double

    public init(_ x: Double, _ y: Double, _ z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    public static let zero = Vec3(0, 0, 0)

    public static func + (a: Vec3, b: Vec3) -> Vec3 { Vec3(a.x + b.x, a.y + b.y, a.z + b.z) }
    public static func - (a: Vec3, b: Vec3) -> Vec3 { Vec3(a.x - b.x, a.y - b.y, a.z - b.z) }
    public static func * (a: Vec3, k: Double) -> Vec3 { Vec3(a.x * k, a.y * k, a.z * k) }
    public static func -= (a: inout Vec3, b: Vec3) { a = Vec3(a.x - b.x, a.y - b.y, a.z - b.z) }

    public func dot(_ o: Vec3) -> Double { x * o.x + y * o.y + z * o.z }

    public func cross(_ o: Vec3) -> Vec3 {
        Vec3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x)
    }

    public var length: Double { dot(self).squareRoot() }

    /// The same direction at length one; zero stays zero.
    public var unit: Vec3 {
        let l = length
        return l > 1e-12 ? self * (1 / l) : .zero
    }
}

/// A rotation as three rows, so `r * v` turns a vector and `a * b` is b then a.
public struct Rotation: Equatable, Sendable {
    public var r0: Vec3
    public var r1: Vec3
    public var r2: Vec3

    public static let identity = Rotation(r0: Vec3(1, 0, 0), r1: Vec3(0, 1, 0), r2: Vec3(0, 0, 1))

    /// About the long axis: positive brings the top toward the camera.
    public static func x(_ a: Double) -> Rotation {
        let c = cos(a), s = sin(a)
        return Rotation(r0: Vec3(1, 0, 0), r1: Vec3(0, c, -s), r2: Vec3(0, s, c))
    }

    /// About the upright axis: positive swings the nose away from the camera.
    public static func y(_ a: Double) -> Rotation {
        let c = cos(a), s = sin(a)
        return Rotation(r0: Vec3(c, 0, s), r1: Vec3(0, 1, 0), r2: Vec3(-s, 0, c))
    }

    /// About the line of sight: anticlockwise on screen, as a heading is.
    public static func z(_ a: Double) -> Rotation {
        let c = cos(a), s = sin(a)
        return Rotation(r0: Vec3(c, -s, 0), r1: Vec3(s, c, 0), r2: Vec3(0, 0, 1))
    }

    public static func * (r: Rotation, v: Vec3) -> Vec3 {
        Vec3(r.r0.dot(v), r.r1.dot(v), r.r2.dot(v))
    }

    public static func * (a: Rotation, b: Rotation) -> Rotation {
        let t = b.transposed
        return Rotation(
            r0: Vec3(a.r0.dot(t.r0), a.r0.dot(t.r1), a.r0.dot(t.r2)),
            r1: Vec3(a.r1.dot(t.r0), a.r1.dot(t.r1), a.r1.dot(t.r2)),
            r2: Vec3(a.r2.dot(t.r0), a.r2.dot(t.r1), a.r2.dot(t.r2)))
    }

    /// The inverse turn.
    public var transposed: Rotation {
        Rotation(
            r0: Vec3(r0.x, r1.x, r2.x), r1: Vec3(r0.y, r1.y, r2.y), r2: Vec3(r0.z, r1.z, r2.z))
    }
}
