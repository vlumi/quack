import Foundation

/// How a model is looked at: turned by `rotation`, lit from `light` (a unit
/// vector toward the light, in the turned frame), seen from `cameraDistance`
/// along z with a mild perspective.
public struct Pose: Equatable, Sendable {
    public var rotation: Rotation
    public var light: Vec3
    public var cameraDistance: Double

    public init(rotation: Rotation, light: Vec3, cameraDistance: Double) {
        self.rotation = rotation
        self.light = light.unit
        self.cameraDistance = cameraDistance
    }
}

/// A point on the drawing: x right, y up, in model units.
public struct Point2: Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }
}

/// A model as it is seen from one pose: flat shapes, back to front, ready to
/// be filled. No platform type in it, so it is made and tested headless.
public struct Drawing: Equatable, Sendable {
    public struct Face: Equatable, Sendable {
        public var points: [Point2]
        public var paint: Paint
        /// Turned to the light, or in shade.
        public var lit: Bool
    }

    public struct Line: Equatable, Sendable {
        public var a: Point2
        public var b: Point2
    }

    public struct Part: Equatable, Sendable {
        /// Which of the model's solids this is.
        public var solid: Int
        public var ink: Double
        public var alpha: Double
        public var faces: [Face]
        /// The edge of what shows of the solid, for its ink.
        public var outline: [Line]
        /// Where two paints meet on its skin.
        public var seams: [Line]
        public var decals: [Face]
    }

    public var parts: [Part]
}

/// Convex solids that keep their places, and for each pair a plane between
/// them, found once. Whichever of two is on the camera's side of their plane
/// is in front, so the solids are drawn back to front from any angle with no
/// depth buffer.
public struct Model: Sendable {
    /// A plane with `below` on its negative side and `above` on its positive.
    struct Separation: Sendable {
        var below: Int
        var above: Int
        var normal: Vec3
        var offset: Double
    }

    public private(set) var solids: [Solid]
    let separations: [Separation]
    /// `tolerance` is how far two solids may sink into each other and still
    /// be put in order, in the model's units.
    public init(_ solids: [Solid], tolerance: Double) {
        self.solids = solids
        let spans = solids.map(Model.directions)
        var found: [Separation] = []
        for i in solids.indices {
            for j in solids.indices where j > i && !Model.alike(solids[i], solids[j]) {
                if let s = Model.separate(
                    solids, i, j, along: spans[i] + spans[j], tolerance: tolerance)
                {
                    found.append(s)
                }
            }
        }
        separations = found
    }

    /// Two bare solids in one paint look the same whichever is drawn first,
    /// so they need no order: struts and the wires that cross them.
    private static func alike(_ a: Solid, _ b: Solid) -> Bool {
        let plain = { (s: Solid) in s.ink == 0 && s.alpha == 1 && s.decals.isEmpty }
        return plain(a) && plain(b) && Set(a.paints).count == 1 && Set(a.paints) == Set(b.paints)
    }

    /// The same model with decals added to one solid: paint, not shape, so
    /// the planes stand.
    public func adding(_ decals: [Decal], to solid: Int) -> Model {
        var m = self
        m.solids[solid] = m.solids[solid].with(decals: decals)
        return m
    }

    /// The directions worth trying for a plane beside a solid: its faces', coarsely.
    private static func directions(_ s: Solid) -> [Vec3] {
        var seen = Set<[Int]>()
        var out = [Vec3(1, 0, 0), Vec3(0, 1, 0), Vec3(0, 0, 1)]
        for n in s.normals {
            let key = [
                Int((n.x * 8).rounded()), Int((n.y * 8).rounded()), Int((n.z * 8).rounded()),
            ]
            if seen.insert(key).inserted { out.append(n) }
        }
        return out
    }

    private static func separate(
        _ solids: [Solid], _ i: Int, _ j: Int, along: [Vec3], tolerance: Double
    ) -> Separation? {
        var best: Separation?
        var bestGap = -tolerance
        // The widest gap there is, when they stand apart; else the least sunk of the faces' own.
        let apart = widestGap(solids[i], solids[j]).map { [$0] } ?? []
        for n in apart + along {
            let a = extent(solids[i], along: n), b = extent(solids[j], along: n)
            if b.lo - a.hi > bestGap {
                bestGap = b.lo - a.hi
                best = Separation(below: i, above: j, normal: n, offset: (b.lo + a.hi) / 2)
            }
            if a.lo - b.hi > bestGap {
                bestGap = a.lo - b.hi
                best = Separation(below: j, above: i, normal: n, offset: (a.lo + b.hi) / 2)
            }
        }
        return best
    }

    /// The direction from a to b across the widest gap between them: the
    /// point nearest the origin of all the differences b - a, closed in on
    /// by stepping toward the corner furthest back (Gilbert's algorithm).
    /// Nil when they touch or sink into each other.
    static func widestGap(_ a: Solid, _ b: Solid) -> Vec3? {
        let corner = { (d: Vec3) -> Vec3 in
            let far = a.vertices.max { d.dot($0) < d.dot($1) } ?? .zero
            let near = b.vertices.min { d.dot($0) < d.dot($1) } ?? .zero
            return near - far
        }
        var p = corner(b.centre - a.centre)
        for _ in 0..<200 {
            let s = corner(p)
            let step = p - s
            let ahead = p.dot(step)
            if ahead <= 1e-9 * max(1, p.dot(p)) { break }
            p -= step * min(1, ahead / step.dot(step))
        }
        return p.length > 1e-6 ? p.unit : nil
    }

    private static func extent(_ s: Solid, along n: Vec3) -> (lo: Double, hi: Double) {
        var lo = Double.infinity, hi = -Double.infinity
        for v in s.vertices {
            let d = n.dot(v)
            lo = min(lo, d)
            hi = max(hi, d)
        }
        return (lo, hi)
    }

    /// The solids back to front for a camera at `eye` (in the model's own
    /// frame). Only two solids with some `overlap` on the drawing need an
    /// order; the rest keep the one they were listed in, as do pairs with no
    /// plane between them. Three or more can each be behind the next in a
    /// ring; the ring is broken where the overlap is least.
    func order(from eye: Vec3, overlap: (Int, Int) -> Double = { _, _ in 1 }) -> [Int] {
        let n = solids.count
        var behind = Array(repeating: [(Int, Double)](), count: n)
        for s in separations {
            let side = s.normal.dot(eye) - s.offset
            guard abs(side) > 1e-9 else { continue }
            let shared = overlap(s.below, s.above)
            guard shared > 0 else { continue }
            let (back, front) = side > 0 ? (s.below, s.above) : (s.above, s.below)
            behind[front].append((back, shared))
        }
        var left = Array(0..<n)
        var done = Array(repeating: false, count: n)
        var out: [Int] = []
        while !left.isEmpty {
            // What is still to be drawn behind each, by how much it would be wronged.
            let owed = left.map { i in
                behind[i].reduce(0.0) { $0 + (done[$1.0] ? 0 : $1.1) }
            }
            let at = owed.firstIndex(of: 0) ?? owed.indices.min { owed[$0] < owed[$1] } ?? 0
            let next = left.remove(at: at)
            done[next] = true
            out.append(next)
        }
        return out
    }

    public func drawing(_ pose: Pose) -> Drawing {
        let d = pose.cameraDistance
        let points = solids.map { s in
            s.vertices.map { v -> Point2 in
                let p = pose.rotation * v
                let k = d / (d - p.z)
                return Point2(p.x * k, p.y * k)
            }
        }
        let hulls = points.map(Model.hull)
        let eye = pose.rotation.transposed * Vec3(0, 0, d)
        let boxes = hulls.map(Model.box)
        let order = order(from: eye) { a, b in
            let apart =
                boxes[a].lo.x >= boxes[b].hi.x || boxes[b].lo.x >= boxes[a].hi.x
                || boxes[a].lo.y >= boxes[b].hi.y || boxes[b].lo.y >= boxes[a].hi.y
            return apart ? 0 : Model.overlap(hulls[a], hulls[b])
        }
        return Drawing(parts: order.map { part($0, points[$0], pose) })
    }

    /// The corners of the smallest upright box round some points.
    private static func box(_ pts: [Point2]) -> (lo: Point2, hi: Point2) {
        var lo = Point2(.infinity, .infinity), hi = Point2(-.infinity, -.infinity)
        for p in pts {
            lo = Point2(min(lo.x, p.x), min(lo.y, p.y))
            hi = Point2(max(hi.x, p.x), max(hi.y, p.y))
        }
        return (lo, hi)
    }

    /// A convex solid's silhouette: the hull of its corners on the drawing,
    /// anticlockwise (Andrew's chain).
    static func hull(_ pts: [Point2]) -> [Point2] {
        let sorted = pts.sorted { $0.x < $1.x || ($0.x == $1.x && $0.y < $1.y) }
        guard sorted.count > 2 else { return sorted }
        let turn = { (o: Point2, a: Point2, b: Point2) in
            (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }
        var chain: [Point2] = []
        for half in [sorted, sorted.reversed()] {
            let base = chain.count
            for p in half {
                while chain.count >= base + 2
                    && turn(chain[chain.count - 2], chain[chain.count - 1], p) <= 0
                {
                    chain.removeLast()
                }
                chain.append(p)
            }
            chain.removeLast()
        }
        return chain
    }

    /// The ground two silhouettes share on the drawing: the first clipped
    /// by each edge of the second, and the area of what is left.
    static func overlap(_ a: [Point2], _ b: [Point2]) -> Double {
        var poly = a
        for (i, p) in b.enumerated() where poly.count > 2 {
            let q = b[(i + 1) % b.count]
            let side = { (v: Point2) in (q.x - p.x) * (v.y - p.y) - (q.y - p.y) * (v.x - p.x) }
            var kept: [Point2] = []
            for (j, v) in poly.enumerated() {
                let w = poly[(j + 1) % poly.count]
                let sv = side(v), sw = side(w)
                if sv >= 0 { kept.append(v) }
                if (sv > 0 && sw < 0) || (sv < 0 && sw > 0) {
                    let t = sv / (sv - sw)
                    kept.append(Point2(v.x + (w.x - v.x) * t, v.y + (w.y - v.y) * t))
                }
            }
            poly = kept
        }
        return poly.count > 2 ? max(0, area(poly)) / 2 : 0
    }

    private func part(_ index: Int, _ pts: [Point2], _ pose: Pose) -> Drawing.Part {
        let s = solids[index]
        var facing = Array(repeating: false, count: s.faces.count)
        var faces: [Drawing.Face] = []
        for (i, face) in s.faces.enumerated() {
            let outline = face.map { pts[$0] }
            guard Model.area(outline) > 0 else { continue }
            facing[i] = true
            let lit = (pose.rotation * s.normals[i]).dot(pose.light) > Model.shadeBelow
            faces.append(Drawing.Face(points: outline, paint: s.paints[i], lit: lit))
        }
        var outline: [Drawing.Line] = []
        var seams: [Drawing.Line] = []
        for e in s.edges {
            let line = Drawing.Line(a: pts[e.a], b: pts[e.b])
            if facing[e.left] != facing[e.right] {
                outline.append(line)
            } else if facing[e.left] && s.paints[e.left] != s.paints[e.right] {
                seams.append(line)
            }
        }
        return Drawing.Part(
            solid: index, ink: s.ink, alpha: s.alpha, faces: faces, outline: outline, seams: seams,
            decals: decals(of: s, pose))
    }

    private func decals(of s: Solid, _ pose: Pose) -> [Drawing.Face] {
        let d = pose.cameraDistance
        let eye = Vec3(0, 0, d)
        return s.decals.compactMap { decal -> Drawing.Face? in
            let n = pose.rotation * decal.normal
            guard n.dot(eye - pose.rotation * decal.outline[0]) > 0 else { return nil }
            let points = decal.outline.map { v -> Point2 in
                let p = pose.rotation * v
                let k = d / (d - p.z)
                return Point2(p.x * k, p.y * k)
            }
            return Drawing.Face(
                points: points, paint: decal.paint, lit: n.dot(pose.light) > Model.shadeBelow)
        }
    }

    /// A face is lit when it is turned at least this much toward the light.
    static let shadeBelow = 0.12

    /// Twice the signed area: positive for corners that run anticlockwise.
    static func area(_ pts: [Point2]) -> Double {
        var a = 0.0
        for (i, p) in pts.enumerated() {
            let q = pts[(i + 1) % pts.count]
            a += p.x * q.y - q.x * p.y
        }
        return a
    }
}
