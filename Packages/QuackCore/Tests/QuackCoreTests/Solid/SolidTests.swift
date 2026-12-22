import Foundation
import XCTest

@testable import QuackCore

final class SolidTests: XCTestCase {
    private func assertClose(
        _ a: Vec3, _ b: Vec3, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertEqual((a - b).length, 0, accuracy: 1e-9, file: file, line: line)
    }

    private let front = Pose(rotation: .identity, light: Vec3(0, 0, 1), cameraDistance: 100)
    private let cube = Solid.box(from: Vec3(-1, -1, -1), to: Vec3(1, 1, 1), paint: .body, ink: 0.1)

    func testARollBringsTheTopTowardTheCamera() {
        assertClose(Rotation.x(.pi / 2) * Vec3(0, 1, 0), Vec3(0, 0, 1))
        assertClose(Rotation.y(.pi / 2) * Vec3(1, 0, 0), Vec3(0, 0, -1))
        assertClose(Rotation.z(.pi / 2) * Vec3(1, 0, 0), Vec3(0, 1, 0))
    }

    func testTurnsComposeAndUndo() {
        let r = Rotation.x(0.4) * Rotation.y(-1.1) * Rotation.z(2)
        let v = Vec3(1, 2, 3)
        assertClose(r * v, Rotation.x(0.4) * (Rotation.y(-1.1) * (Rotation.z(2) * v)))
        assertClose(r.transposed * (r * v), v)
        XCTAssertEqual((r * v).length, v.length, accuracy: 1e-9)
        assertClose(Vec3.zero.unit, .zero)
        assertClose(Vec3(1, 0, 0).cross(Vec3(0, 1, 0)), Vec3(0, 0, 1))
    }

    func testABoxHasSixFacesTurnedOutward() {
        XCTAssertEqual(cube.faces.count, 6)
        XCTAssertEqual(cube.edges.count, 12)
        for (i, n) in cube.normals.enumerated() {
            XCTAssertGreaterThan(n.dot(cube.centroid(ofFace: i) - cube.centre), 0)
            XCTAssertEqual(n.length, 1, accuracy: 1e-9)
        }
    }

    func testAFaceWithNoAreaIsLeftOut() {
        let s = Solid(
            vertices: [Vec3(0, 0, 0), Vec3(1, 0, 0), Vec3(0, 1, 0), Vec3(0, 0, 1)],
            faces: [[0, 1, 2], [0, 1, 3], [0, 2, 3], [1, 2, 3], [0, 0, 1]], paint: .ink)
        XCTAssertEqual(s.faces.count, 4)
        XCTAssertEqual(s.paints.count, 4)
    }

    func testFacingTheCameraOneFaceOfABoxShowsAndIsLit() {
        let part = Model([cube], tolerance: 0.5).drawing(front).parts[0]
        XCTAssertEqual(part.faces.count, 1)
        XCTAssertTrue(part.faces[0].lit)
        XCTAssertEqual(part.outline.count, 4, "the face's four edges are the silhouette")
        XCTAssertTrue(part.seams.isEmpty)
        XCTAssertEqual(part.ink, 0.1)
        // Nearer than the middle, so a little bigger than life.
        XCTAssertGreaterThan(part.faces[0].points.map(\.x).max() ?? 0, 1)
    }

    func testTurnedACornerShowsThreeFacesSomeInShade() {
        let pose = Pose(
            rotation: .x(0.6) * .y(0.7), light: Vec3(0, 1, 0), cameraDistance: 100)
        let part = Model([cube], tolerance: 0.5).drawing(pose).parts[0]
        XCTAssertEqual(part.faces.count, 3)
        XCTAssertEqual(part.faces.filter(\.lit).count, 1, "only the top is turned to a light above")
        XCTAssertEqual(part.outline.count, 6)
    }

    func testPaintsMeetInASeamOnlyWhereBothShow() {
        let painted = cube.painting(.trim) { $0.y > 0.5 }
        XCTAssertEqual(painted.paints.filter { $0 == .trim }.count, 1)
        let tipped = Pose(rotation: .x(0.6), light: Vec3(0, 0, 1), cameraDistance: 100)
        XCTAssertEqual(Model([painted], tolerance: 0.5).drawing(tipped).parts[0].seams.count, 1)
        XCTAssertTrue(Model([painted], tolerance: 0.5).drawing(front).parts[0].seams.isEmpty)
    }

    func testADecalShowsOnlyFromItsOwnSide() {
        let mark = Decal.disc(
            at: Vec3(0, 0, 1.01), u: Vec3(1, 0, 0), v: Vec3(0, 1, 0), radius: 0.5, paint: .ink)
        assertClose(mark.normal, Vec3(0, 0, 1))
        let model = Model([cube], tolerance: 0.5).adding([mark], to: 0)
        XCTAssertEqual(model.drawing(front).parts[0].decals.count, 1)
        let behind = Pose(rotation: .y(.pi), light: Vec3(0, 0, 1), cameraDistance: 100)
        XCTAssertTrue(model.drawing(behind).parts[0].decals.isEmpty)
    }

    func testPlacingASolidMovesItsDecalsWithIt() {
        let mark = Decal.disc(
            at: Vec3(0, 1.01, 0), u: Vec3(0, 0, 1), v: Vec3(1, 0, 0), radius: 0.5, paint: .ink)
        let moved = cube.with(decals: [mark]).placed(.x(.pi / 2), at: Vec3(5, 0, 0))
        assertClose(moved.centre, Vec3(5, 0, 0))
        assertClose(moved.decals[0].normal, Vec3(0, 0, 1))
        XCTAssertEqual(moved.decals[0].outline[0].x, 5, accuracy: 0.6)
    }

    func testTheNearerOfTwoSolidsIsDrawnLastFromEitherSide() {
        let near = cube.placed(.identity, at: Vec3(0.5, 0, 3))
        let model = Model([near, cube], tolerance: 0.5)
        XCTAssertEqual(model.drawing(front).parts.map(\.solid), [1, 0])
        let behind = Pose(rotation: .y(.pi), light: Vec3(0, 0, 1), cameraDistance: 100)
        XCTAssertEqual(model.drawing(behind).parts.map(\.solid), [0, 1])
    }

    func testSolidsSunkDeepInEachOtherKeepTheirListedOrder() {
        let model = Model([cube, cube.placed(.identity, at: Vec3(0.2, 0, 0))], tolerance: 0.5)
        XCTAssertTrue(model.separations.isEmpty)
        XCTAssertEqual(model.order(from: Vec3(0, 0, 100)), [0, 1])
    }

    func testEdgeOnToTheirPlaneTwoSolidsKeepTheirListedOrder() {
        let model = Model([cube, cube.placed(.identity, at: Vec3(3, 0, 0))], tolerance: 0.5)
        XCTAssertEqual(
            model.order(from: Vec3(0, 0, 100)), [1, 0], "seen from between, nearer the first")
        XCTAssertEqual(model.order(from: Vec3(2, 0, 100)), [0, 1], "the eye in their plane")
    }

    func testSolidsThatDoNotOverlapOnTheDrawingNeedNoOrder() {
        let model = Model([cube.placed(.identity, at: Vec3(0, 0, 5)), cube], tolerance: 0.5)
        XCTAssertEqual(model.order(from: Vec3(0, 0, 100)), [1, 0])
        XCTAssertEqual(model.order(from: Vec3(0, 0, 100)) { _, _ in 0 }, [0, 1])
        let apart = Model([cube.placed(.identity, at: Vec3(9, 0, 5)), cube], tolerance: 0.5)
        XCTAssertEqual(apart.drawing(front).parts.map(\.solid), [0, 1])
    }

    func testARingOfThreeIsStillDrawnOnceEach() {
        var model = Model([cube, cube, cube], tolerance: 0.5)
        XCTAssertTrue(model.separations.isEmpty)
        model = Model(
            [
                cube, cube.placed(.identity, at: Vec3(3, 0, 0)),
                cube.placed(.identity, at: Vec3(0, 3, 0)),
            ],
            tolerance: 0.5)
        XCTAssertEqual(Set(model.order(from: Vec3(50, 50, 50))).count, 3)
    }

    func testARingIsBrokenWhereTheOverlapIsLeast() {
        // 0 behind 1 behind 2 behind 0, by planes along x, y and a diagonal.
        let model = Model(
            [
                cube, cube.placed(.identity, at: Vec3(3, 0, 0)),
                cube.placed(.identity, at: Vec3(0, 3, 0)),
            ], tolerance: 0.5)
        let eye = Vec3(50, 50, 50)
        let fair = model.order(from: eye)
        for weak in [(0, 1), (0, 2), (1, 2)] {
            let order = model.order(from: eye) { a, b in (a, b) == weak ? 0.01 : 5 }
            XCTAssertEqual(Set(order).count, 3)
            if order != fair { return }
        }
        XCTAssertEqual(fair.count, 3)
    }

    func testSilhouettesShareTheGroundTheyBothCover() {
        let square = [Point2(0, 0), Point2(2, 0), Point2(2, 2), Point2(0, 2)]
        let shifted = square.map { Point2($0.x + 1, $0.y + 1) }
        XCTAssertEqual(Model.overlap(square, shifted), 1, accuracy: 1e-9)
        XCTAssertEqual(Model.overlap(square, square.map { Point2($0.x + 5, $0.y) }), 0)
        let hull = Model.hull(square + [Point2(1, 1), Point2(1, 0)])
        XCTAssertEqual(hull.count, 4, "inner and edge points are not corners")
        XCTAssertEqual(Model.area(hull), 8, accuracy: 1e-9)
        XCTAssertEqual(Model.hull([Point2(0, 0), Point2(1, 1)]).count, 2)
    }

    func testTheWidestGapPointsFromOneSolidToTheOther() throws {
        let far = cube.placed(.y(0.5), at: Vec3(6, 6, 0))
        let n = try XCTUnwrap(Model.widestGap(cube, far))
        XCTAssertGreaterThan(n.x, 0.5)
        XCTAssertGreaterThan(n.y, 0.5)
        XCTAssertNil(Model.widestGap(cube, cube.placed(.identity, at: Vec3(0.5, 0, 0))))
    }

    func testARodAnEggAndAPlateAreClosed() {
        let rod = Solid.rod(from: .zero, to: Vec3(0, 5, 0), radius: 1, sides: 8, paint: .ink)
        XCTAssertEqual(rod.faces.count, 10)
        let egg = Solid.ellipsoid(at: .zero, radii: Vec3(1, 2, 1), paint: .balloon)
        let plate = Solid.plate([(0, 0), (4, 0), (2, 3)], halfThickness: 0.5, paint: .body)
        for s in [rod, egg, plate] {
            XCTAssertEqual(
                s.edges.count * 2, s.faces.reduce(0) { $0 + $1.count }, "every edge shared")
        }
    }
}
