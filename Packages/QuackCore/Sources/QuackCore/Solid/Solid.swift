import Foundation

/// What a face is painted with. The kit turns a paint into a colour: the
/// livery's for a plane, the palette's for the rest.
public enum Paint: Hashable, Sendable {
    case body, wing, trim, emblemInk, emblemField
    case ink, duck, beak, helmet, goggle, gunMetal, wood, glass, blur
    case balloon, shine, sandbag, steel
}

/// A flat patch painted on a solid's skin, seen only from its own side:
/// an emblem, a cockpit, an eye.
public struct Decal: Equatable, Sendable {
    public var outline: [Vec3]
    public var normal: Vec3
    public var paint: Paint

    public init(outline: [Vec3], normal: Vec3, paint: Paint) {
        self.outline = outline
        self.normal = normal.unit
        self.paint = paint
    }

    /// A disc, or with `sides` few enough a polygon, lying in the plane of u and v.
    public static func disc(
        at centre: Vec3, u: Vec3, v: Vec3, radius: Double, paint: Paint, sides: Int = 20
    ) -> Decal {
        let pts = (0..<sides).map { i -> Vec3 in
            let a = 2 * Double.pi * Double(i) / Double(sides)
            return centre + u * (cos(a) * radius) + v * (sin(a) * radius)
        }
        return Decal(outline: pts, normal: u.cross(v), paint: paint)
    }
}

/// One convex piece of a model: corners, the faces between them, a paint per
/// face and an ink outline. Convex, so the faces turned toward the camera are
/// exactly what shows of it, and two pieces can be put in order by a plane
/// between them.
public struct Solid: Equatable, Sendable {
    /// An edge and the two faces that meet along it.
    public struct Edge: Equatable, Sendable {
        public var a: Int
        public var b: Int
        public var left: Int
        public var right: Int
    }

    public private(set) var vertices: [Vec3]
    /// Each face's corners, anticlockwise seen from outside.
    public private(set) var faces: [[Int]]
    public private(set) var normals: [Vec3]
    public private(set) var paints: [Paint]
    public private(set) var edges: [Edge] = []
    /// The outline's width in model units; none at zero.
    public var ink: Double
    public var alpha: Double
    public var decals: [Decal] = []

    public init(
        vertices: [Vec3], faces: [[Int]], paint: Paint, ink: Double = 0, alpha: Double = 1
    ) {
        self.vertices = vertices
        self.ink = ink
        self.alpha = alpha
        let centre = vertices.reduce(Vec3.zero, +) * (1 / Double(max(1, vertices.count)))
        var turned: [[Int]] = []
        var normals: [Vec3] = []
        for face in faces {
            let n = Solid.normal(of: face.map { vertices[$0] })
            guard n.length > 1e-9 else { continue }
            let outward = n.dot(vertices[face[0]] - centre) >= 0
            turned.append(outward ? face : face.reversed())
            normals.append(outward ? n.unit : n.unit * -1)
        }
        self.faces = turned
        self.normals = normals
        paints = Array(repeating: paint, count: turned.count)
        findEdges()
    }

    public var centre: Vec3 {
        vertices.reduce(Vec3.zero, +) * (1 / Double(max(1, vertices.count)))
    }

    func centroid(ofFace i: Int) -> Vec3 {
        faces[i].reduce(Vec3.zero) { $0 + vertices[$1] } * (1 / Double(faces[i].count))
    }

    /// The same solid with `paint` on every face whose middle passes the test.
    public func painting(_ paint: Paint, where test: (Vec3) -> Bool) -> Solid {
        var s = self
        for i in s.faces.indices where test(centroid(ofFace: i)) { s.paints[i] = paint }
        return s
    }

    /// The same solid turned and then moved.
    public func placed(_ turn: Rotation, at offset: Vec3) -> Solid {
        var s = self
        s.vertices = vertices.map { turn * $0 + offset }
        s.normals = normals.map { turn * $0 }
        s.decals = decals.map {
            Decal(
                outline: $0.outline.map { turn * $0 + offset }, normal: turn * $0.normal,
                paint: $0.paint)
        }
        return s
    }

    public func with(decals: [Decal]) -> Solid {
        var s = self
        s.decals += decals
        return s
    }

    private mutating func findEdges() {
        var first: [[Int]: Int] = [:]
        for (f, face) in faces.enumerated() {
            for (i, a) in face.enumerated() {
                let b = face[(i + 1) % face.count]
                let key = [min(a, b), max(a, b)]
                if let other = first[key] {
                    edges.append(Edge(a: a, b: b, left: other, right: f))
                } else {
                    first[key] = f
                }
            }
        }
    }

    /// Newell's normal: sound for a face that is not quite flat.
    static func normal(of pts: [Vec3]) -> Vec3 {
        var n = Vec3.zero
        for (i, p) in pts.enumerated() {
            let q = pts[(i + 1) % pts.count]
            n.x += (p.y - q.y) * (p.z + q.z)
            n.y += (p.z - q.z) * (p.x + q.x)
            n.z += (p.x - q.x) * (p.y + q.y)
        }
        return n
    }
}
