import Foundation
import XCTest

@testable import QuackCore

final class BiplaneTests: XCTestCase {
    private let plane = Biplane.model(emblem: .roundel)

    /// Every corner of a convex solid is behind every one of its faces.
    private func bulge(_ s: Solid) -> Double {
        var worst = 0.0
        for (i, n) in s.normals.enumerated() {
            let on = s.vertices[s.faces[i][0]]
            for v in s.vertices { worst = max(worst, n.dot(v - on)) }
        }
        return worst
    }

    func testEverySolidIsConvex() {
        let models =
            [plane, Biplane.model(emblem: .star, propTurning: false), Props.balloon]
            + [Props.emplacement, Props.barrel]
        for model in models {
            for (i, s) in model.solids.enumerated() {
                let size = s.vertices.map { ($0 - s.centre).length }.max() ?? 1
                XCTAssertLessThan(bulge(s), 0.02 * size, "solid \(i) is dented")
            }
        }
    }

    func testTheFuselageProfileJoinsUp() {
        XCTAssertEqual(Biplane.halfHeight(-64), 5, accuracy: 1e-9)
        XCTAssertEqual(Biplane.halfHeight(14), 15, accuracy: 1e-9)
        XCTAssertEqual(Biplane.halfHeight(58), 13, accuracy: 1e-9)
        XCTAssertEqual(Biplane.halfHeight(71), 0, accuracy: 1e-9)
        XCTAssertLessThan(Biplane.halfWidth(-64), Biplane.halfWidth(14))
    }

    func testAWingsSkinLiesEitherSideOfItsLine() {
        let wing = Biplane.upper
        XCTAssertGreaterThan(wing.skin(at: 27, top: true), wing.y)
        XCTAssertLessThan(wing.skin(at: 27, top: false), wing.y)
        XCTAssertEqual(wing.skin(at: wing.xTE, top: true), wing.y, accuracy: 1e-9)
        XCTAssertEqual(wing.skin(at: wing.xLE + 1, top: true), wing.y)
    }

    func testEachEmblemIsPaintedOnTheFinAndTheWings() {
        let bare = Biplane.turning.model
        for emblem in Livery.Emblem.allCases {
            let model = Biplane.model(emblem: emblem)
            for i in [Biplane.turning.fin, Biplane.turning.upperWing, Biplane.turning.lowerWing] {
                XCTAssertGreaterThan(model.solids[i].decals.count, bare.solids[i].decals.count)
            }
        }
    }

    func testAStoppedPropellerIsBladesNotABlur() {
        let stopped = Biplane.model(emblem: .roundel, propTurning: false)
        XCTAssertTrue(plane.solids.contains { $0.paints.contains(.blur) && $0.alpha < 1 })
        XCTAssertFalse(stopped.solids.contains { $0.paints.contains(.blur) })
        XCTAssertTrue(stopped.solids.contains { $0.paints.contains(.wood) })
    }

    func testNothingIsDrawnBeyondThePlanesReach() {
        for step in 0..<60 {
            let a = Double(step) * 0.37
            let poses = [
                Biplane.pose(heading: a, roll: a * 1.7, swing: a * 0.6),
                Biplane.pose(yaw: a, pitch: a * 1.3),
            ]
            for pose in poses {
                for part in plane.drawing(pose).parts {
                    for p in part.faces.flatMap(\.points) + part.decals.flatMap(\.points) {
                        XCTAssertLessThan((p.x * p.x + p.y * p.y).squareRoot(), Biplane.reach - 2)
                    }
                }
            }
        }
    }

    func testFromTheSideTheFarWheelIsBehindTheNearOneAndTheOtherWayRoundFromBehind() throws {
        let wheels = plane.solids.indices.filter {
            abs(plane.solids[$0].centre.y + 32) < 0.5 && abs(plane.solids[$0].centre.z) > 15
        }
        XCTAssertEqual(wheels.count, 2)
        let near = try XCTUnwrap(wheels.first { plane.solids[$0].centre.z > 0 })
        let far = try XCTUnwrap(wheels.first { plane.solids[$0].centre.z < 0 })
        let order = plane.drawing(Biplane.pose(heading: 0, roll: 0)).parts.map(\.solid)
        let at = { (i: Int, order: [Int]) in order.firstIndex(of: i) ?? -1 }
        XCTAssertLessThan(at(far, order), at(near, order))
        XCTAssertEqual(Set(order).count, plane.solids.count, "every solid drawn once")
        let behind = plane.drawing(Biplane.pose(yaw: .pi, pitch: 0)).parts.map(\.solid)
        XCTAssertLessThan(at(near, behind), at(far, behind))
    }

    func testRolledTopToTheCameraTheUpperWingIsOverEverythingButItsOwn() {
        let order = plane.drawing(Biplane.pose(heading: 0, roll: .pi / 2)).parts.map(\.solid)
        let wing = order.firstIndex(of: Biplane.turning.upperWing) ?? -1
        let fuselage = plane.solids.firstIndex { $0.paints.contains(.trim) } ?? -1
        XCTAssertGreaterThan(wing, order.firstIndex(of: fuselage) ?? .max)
        XCTAssertGreaterThan(wing, order.firstIndex(of: Biplane.turning.lowerWing) ?? .max)
    }

    func testASwingRoundEndsWhereTheFlippedPlaneStands() {
        let swung = Biplane.pose(heading: 0, roll: 0, swing: .pi)
        let flipped = Biplane.pose(heading: .pi, roll: .pi)
        let a = swung.rotation, b = Rotation.z(.pi) * flipped.rotation
        for v in [Vec3(1, 0, 0), Vec3(0, 1, 0), Vec3(0, 0, 1)] {
            XCTAssertEqual((a * v - b * v).length, 0, accuracy: 1e-9)
        }
    }

    func testHalfwayRoundASwingTheNoseIsTowardTheCameraWhicheverWayItFaced() {
        for heading in [0.0, Double.pi] {
            let pose = Biplane.pose(heading: heading, roll: heading, swing: .pi / 2)
            let nose = Rotation.z(heading) * (pose.rotation * Vec3(1, 0, 0))
            XCTAssertGreaterThan(nose.z, 0.9)
        }
    }

    func testTheLightStaysWithTheWorldAsThePlaneTurns() {
        let pose = Biplane.pose(heading: 1.2, roll: 0)
        let world = Rotation.z(1.2) * pose.light
        XCTAssertEqual((world - Biplane.light.unit).length, 0, accuracy: 1e-9)
        XCTAssertEqual(Props.pose(cameraDistance: 40).light, Biplane.light.unit)
    }

    func testThePropsAreWhatTheyAre() {
        XCTAssertEqual(Props.balloon.solids.count, 2)
        XCTAssertEqual(Props.balloon.solids[1].decals.count, 1, "the shine")
        XCTAssertEqual(Props.emplacement.solids.filter { $0.paints.contains(.sandbag) }.count, 10)
        XCTAssertEqual(Props.barrel.solids.count, 2)
        let drawn = Props.balloon.drawing(Props.pose(cameraDistance: 40))
        for p in drawn.parts.flatMap(\.faces).flatMap(\.points) {
            XCTAssertLessThan(max(abs(p.x), abs(p.y)), Props.balloonReach)
        }
    }

    // MARK: Against a ray

    /// How far along a ray it enters a convex solid, if it does.
    private func enter(_ s: Solid, from o: Vec3, along d: Vec3) -> Double? {
        var t0 = -Double.infinity, t1 = Double.infinity
        for (i, n) in s.normals.enumerated() {
            let dn = n.dot(d), dist = n.dot(s.vertices[s.faces[i][0]] - o)
            if abs(dn) < 1e-12 {
                if dist < 0 { return nil }
                continue
            }
            if dn < 0 { t0 = max(t0, dist / dn) } else { t1 = min(t1, dist / dn) }
            if t0 > t1 { return nil }
        }
        return t0
    }

    private func inside(_ p: Point2, _ poly: [Point2]) -> Bool {
        var odd = false
        var j = poly.count - 1
        for i in poly.indices {
            let a = poly[i], b = poly[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x {
                odd.toggle()
            }
            j = i
        }
        return odd
    }

    /// The share of the drawing where what is on top is not what a ray from
    /// the camera meets first, by more than the solids sink into each other.
    private func wrong(_ model: Model, _ pose: Pose) -> Double {
        let drawing = model.drawing(pose)
        let back = pose.rotation.transposed
        let eye = back * Vec3(0, 0, pose.cameraDistance)
        var bad = 0, covered = 0
        let boxes = drawing.parts.map { part -> (Point2, Point2) in
            let pts = part.faces.flatMap(\.points)
            return (
                Point2(pts.map(\.x).min() ?? 0, pts.map(\.y).min() ?? 0),
                Point2(pts.map(\.x).max() ?? 0, pts.map(\.y).max() ?? 0)
            )
        }
        for x in stride(from: -128.0, to: 128, by: 7) {
            for y in stride(from: -128.0, to: 128, by: 7) {
                let at = Point2(x, y)
                // Only what is drawn over this point can be met by its ray.
                let over = drawing.parts.indices.filter {
                    x >= boxes[$0].0.x && x <= boxes[$0].1.x && y >= boxes[$0].0.y
                        && y <= boxes[$0].1.y
                        && drawing.parts[$0].faces.contains { inside(at, $0.points) }
                }.map { drawing.parts[$0] }
                guard let top = over.last?.solid else { continue }
                let ray = (back * Vec3(x, y, 0) - eye).unit
                let hits = over.compactMap { part in
                    enter(model.solids[part.solid], from: eye, along: ray).map { (part.solid, $0) }
                }
                guard let first = hits.min(by: { $0.1 < $1.1 }) else { continue }
                covered += 1
                let mine = hits.first { $0.0 == top }?.1 ?? first.1
                let sameInk =
                    model.solids[first.0].ink == 0 && model.solids[top].ink == 0
                    && model.solids[first.0].paints == model.solids[top].paints
                if first.0 != top && mine - first.1 > 4 && !sameInk { bad += 1 }
            }
        }
        return covered == 0 ? 0 : Double(bad) / Double(covered)
    }

    func testFromEverySideWhatIsDrawnOnTopIsWhatIsNearest() {
        for turn in 0..<8 {
            for tip in -2...2 {
                let pose = Biplane.pose(yaw: Double(turn) * .pi / 4 + 0.1, pitch: Double(tip) * 0.6)
                XCTAssertLessThan(wrong(plane, pose), 0.01, "turn \(turn) tip \(tip)")
            }
        }
        let stopped = Biplane.model(emblem: .roundel, propTurning: false)
        for turn in 0..<8 {
            let pose = Biplane.pose(yaw: Double(turn) * .pi / 4 + 0.4, pitch: 0.35)
            XCTAssertLessThan(wrong(stopped, pose), 0.01, "stopped, turn \(turn)")
        }
        for step in 0..<12 {
            let a = Double(step) * .pi / 6
            XCTAssertLessThan(wrong(plane, Biplane.pose(heading: a, roll: a * 2, swing: a)), 0.01)
        }
    }
}
