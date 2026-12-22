import Foundation

/// The smaller things in the air and on the ground, as models.
public enum Props {
    /// A party balloon one unit in radius, its knot underneath.
    public static let balloon: Model = {
        let toLight = Vec3(-0.45, 0.5, 0.74).unit
        let (u, v) = Solid.across(toLight)
        let shine = Decal.disc(
            at: Vec3(toLight.x, toLight.y * 1.15, toLight.z) * 1.01, u: u * 0.7, v: v,
            radius: 0.24, paint: .shine, sides: 14)
        return Model(
            [
                Solid.rod(
                    from: Vec3(0, -1.1, 0), to: Vec3(0, -1.36, 0), radius: 0.05, endRadius: 0.2,
                    sides: 6, paint: .balloon, ink: 0.045),
                Solid.ellipsoid(
                    at: .zero, radii: Vec3(1, 1.15, 1), rings: 12, sides: 24, paint: .balloon,
                    ink: 0.055
                ).with(decals: [shine]),
            ], tolerance: 0.1)
    }()

    /// How far a balloon's drawing reaches from its middle.
    public static let balloonReach = 1.5

    /// An anti-aircraft gun's emplacement, in metres from the ground under
    /// its pivot: a ring of sandbags round a mount.
    public static let emplacement: Model = {
        let bag = Solid.ellipsoid(
            at: .zero, radii: Vec3(0.72, 0.36, 0.44), rings: 4, sides: 10, paint: .sandbag,
            ink: 0.06)
        var solids: [Solid] = (0..<10).map { i in
            let a = 2 * Double.pi * (Double(i) + 0.5) / 10
            return bag.placed(.y(-a + .pi / 2), at: Vec3(cos(a) * 2.3, 0.34, sin(a) * 2.3))
        }
        solids.append(
            .rod(
                from: Vec3(0, 0, 0), to: Vec3(0, 1.0, 0), radius: 0.5, endRadius: 0.4, sides: 10,
                paint: .steel, ink: 0.05))
        return Model(solids, tolerance: 0.2)
    }()

    /// Where the barrel turns, above the ground.
    public static let pivotHeight = 1.1
    public static let emplacementReach = 3.6

    /// The gun's barrel along +x from its pivot, with the breech behind it.
    public static let barrel: Model = Model(
        [
            Solid.ellipsoid(
                at: .zero, radii: Vec3(0.55, 0.5, 0.5), rings: 5, sides: 10, paint: .steel,
                ink: 0.05),
            Solid.rod(
                from: Vec3(0.3, 0, 0), to: Vec3(2.7, 0, 0), radius: 0.2, endRadius: 0.14, sides: 8,
                paint: .steel, ink: 0.05),
        ], tolerance: 0.4)
    public static let barrelReach = 3.0

    /// A prop seen as the plane is: from the camera's height, in the same light.
    public static func pose(cameraDistance: Double) -> Pose {
        Pose(
            rotation: .x(Biplane.elevation), light: Biplane.light, cameraDistance: cameraDistance)
    }
}
