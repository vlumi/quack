import SpriteKit
import XCTest

@testable import QuackCore
@testable import QuackKit

@MainActor
final class SolidArtTests: XCTestCase {
    func testALiveryPaintsThePlaneAndShadeIsDarkerThanLight() {
        let colours = Livery.courier.colours
        XCTAssertEqual(colours.of(.body).0, RGB(Livery.courier.body))
        XCTAssertEqual(colours.of(.trim).0, RGB(Livery.courier.trim))
        XCTAssertEqual(
            colours.of(.duck).0, SolidArt.common(.duck).0, "the duck is the same in any paint")
        let lit = colours.fill(.wing, lit: true).components ?? []
        let shade = colours.fill(.wing, lit: false).components ?? []
        XCTAssertGreaterThan(lit[0], shade[0])
        XCTAssertLessThan(colours.fill(.shine, lit: true).alpha, 1)
    }

    func testAModelIsDrawnOnASquareBitmapAtTheAskedScale() throws {
        let drawing = Biplane.model(emblem: .star).drawing(Biplane.pose(heading: 0.3, roll: 1))
        let image = try XCTUnwrap(
            SolidArt.image(drawing, reach: Biplane.reach, unit: 0.5, colours: Livery.duck.colours))
        XCTAssertEqual(image.width, Int(Biplane.reach))
        XCTAssertEqual(image.height, image.width)
    }

    func testAPlaneNodeRollsAfterTheSimsFlipAndSnapsOnTheGround() {
        let node = PlaneNode(livery: .rival, pointsPerMetre: 10)
        var plane = PlaneState(x: 0, y: 0, heading: 0.5, speed: 20)
        node.show(plane, at: 0, rollDuration: 0.4)
        XCTAssertEqual(node.zRotation, 0.5, accuracy: 1e-6)
        XCTAssertEqual(node.rollShown, 0)
        plane.inverted = true
        node.show(plane, at: 1, rollDuration: 0.4)
        node.show(plane, at: 1.2, rollDuration: 0.4)
        XCTAssertEqual(node.rollShown, 0.5, accuracy: 1e-6, "halfway through the roll")
        node.show(plane, at: 1.5, rollDuration: 0.4)
        XCTAssertEqual(node.rollShown, 1)
        node.snap(inverted: false)
        XCTAssertEqual(node.rollShown, 0)
    }
}
