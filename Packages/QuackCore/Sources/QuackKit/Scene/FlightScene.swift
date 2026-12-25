import QuackCore
import SpriteKit
import SwiftUI

/// The run on screen. The scene only draws the sim's state and turns touches
/// and keys into `PlaneInput`; the sim steps at its own fixed rate, decoupled
/// from the frame rate, so feel does not change with the display.
///
/// Everyone sees the same world: a fixed 16:9 box, `worldHeight` metres tall,
/// letterboxed on any screen of another shape. Seeing further sideways would
/// be an advantage, so nobody gets to.
public final class FlightScene: SKScene {
    /// The box, in scene units; 16:9, the iPhone SE's shape, the narrowest phone.
    public static let boxSize = CGSize(width: 1280, height: 720)
    /// Metres of world visible top to bottom.
    public static let worldHeight: CGFloat = 70

    var run = Run(seed: 1)
    var nextSeed: UInt64 = 1
    /// The seat this screen flies and reads out. Seat 0 in single player; in
    /// a fight, whichever the session gave this device.
    public internal(set) var localSeat = 0
    var me: Pilot { run.pilots[min(localSeat, run.pilots.count - 1)] }
    /// The fight this scene is in, if it is: drives the sim on the host and
    /// draws snapshots on a guest.
    var session: FightSession?
    var fightTick = 0
    var lastSeats: [FightSnapshot.Seat] = []
    /// What the runs are for; the title screen sets it.
    public internal(set) var mode = Run.Mode.courier
    /// The company a courier run flies for. Set before `start`.
    public var career = Career()
    /// Told the till's money whenever it changes while parked, so the company keeps it.
    public var onMoneyChange: ((Double) -> Void)?
    /// What the SwiftUI layer shows over the scene: the parked panel's state.
    public let hud = HUDState()
    /// A takeoff asked for by the panel, handed to the next step.
    var takeOffRequest: Double = 0
    var moneyTold: Double?
    /// Behind the title screen the world runs but nobody is flying: inputs
    /// are ignored and the readouts are off.
    public var attract = false {
        didSet { setHUDHidden(attract) }
    }
    var input = PlaneInput.idle
    var accumulator: TimeInterval = 0
    private var lastTime: TimeInterval?

    let world = SKNode()
    let planeNode: PlaneNode
    /// The sky, the backdrop, the ground and the scenery, for the run's hour.
    let look = StripLook()
    /// Readout ink for the hour: dark by day, pale at night.
    var hudInk = SKColor(white: 0.12, alpha: 1)
    /// One node per field, each holding its strip and its two approach cones,
    /// placed every frame at the field's lap nearest the plane.
    private let fieldLayer = SKNode()
    var fieldNodes: [SKNode] = []
    private let balloonLayer = SKNode()
    private let bulletLayer = SKNode()
    /// The guns on the ground and their shells in the air.
    let hazardLayer = SKNode()
    var gunNodes: [SKNode] = []
    var shellNodes: [SKNode] = []
    var engineWasShotOut = false
    /// Every other seat's plane, its rounds, and the chevron pointing at it, by seat.
    var seatNodes: [Int: PlaneNode] = [:]
    var seatBulletNodes: [Int: [SKNode]] = [:]
    var seatMarkers: [Int: SKShapeNode] = [:]
    private var balloonNodes: [SKNode] = []
    private var bulletNodes: [SKNode] = []
    /// One chevron per balloon, and one for the field, on the edge of the box
    /// when what they point at is off it.
    let markerLayer = SKNode()
    var markerNodes: [SKShapeNode] = []
    let fieldMarker: SKShapeNode
    /// The whole world, tiny, under the status line.
    let minimap = Minimap(size: CGSize(width: 400, height: 64))
    /// One balloon per balloon, one round per round, under the readouts.
    let balloonTally = Tally(icon: .balloon, pitch: 17)
    let roundTally = Tally(icon: .round, pitch: 7)
    let countLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
    let clockLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
    /// Rounds left, and whether they are being loaded.
    let ammoLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
    /// What the plane is doing, or what just happened to it.
    let statusLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
    var flash: (text: String, until: TimeInterval)?
    /// Cockpit gauges, top right: airspeed with the stall range in red, and
    /// altitude above sea level with the thin air in red.
    let speedDial: Dial
    let altitudeDial = Dial(radius: 44, maximum: 300, majorEvery: 100)
    /// The tank as a share, the last fifth in red.
    let fuelDial = Dial(radius: 44, maximum: 1, majorEvery: 0.25, redBelow: 0.2)
    let fuelLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
    var engineWasRunning = true
    let speedLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
    let altitudeLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
    let controls: ThumbControls
    var cameraY: CGFloat = 0
    var wasFiring = false

    /// How long the plane takes to roll when it rights itself.
    var rollDuration: TimeInterval = 0.35

    /// The dials in force. Set by the tuning panel; applied at once, and again
    /// to every new run.
    public var tuning = Tuning() {
        didSet { applyTuning() }
    }
    /// Freezes the flight while the tuning panel is open; the clock does not run.
    public var simulationPaused = false

    /// Scene units per metre.
    let scale: CGFloat = FlightScene.boxSize.height / FlightScene.worldHeight
    /// The thumb overlay draws from `overlay`, which the controls keep current.
    public init(overlay: ThumbOverlayState) {
        planeNode = PlaneNode(livery: .courier, pointsPerMetre: scale)
        controls = ThumbControls(overlay: overlay)
        speedDial = Dial(radius: 44, maximum: 240, majorEvery: 60)
        fieldMarker = SceneArt.markerNode(scale: scale, colour: .white)
        super.init(size: FlightScene.boxSize)
        scaleMode = .aspectFit
        anchorPoint = CGPoint(x: 0.5, y: 0.3)
        addChild(look.sky)
        addChild(look.backdrop)
        addChild(world)
        // Scenery stands behind the ground's edge; the fields go over the
        // ground, since their bands sit just under its line.
        world.addChild(look.scenery)
        world.addChild(look.ground)
        world.addChild(look.groundShade)
        world.addChild(fieldLayer)
        world.addChild(hazardLayer)
        world.addChild(balloonLayer)
        world.addChild(bulletLayer)
        world.addChild(planeNode)
        world.addChild(look.clouds)
        markerLayer.zPosition = 50
        markerLayer.addChild(fieldMarker)
        addChild(markerLayer)
        setUpHUD()
        startRun()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    public override func didMove(to view: SKView) {
        #if os(iOS)
        // A UIView takes one touch at a time unless told otherwise, and
        // SpriteView does not tell it: the first thumb down took every touch,
        // so holding the trigger locked out the elevator and the other way round.
        view.isMultipleTouchEnabled = true
        #endif
        matchPixels(to: view)
        layoutHUD()
        render(at: 0)
    }

    public override func didChangeSize(_ oldSize: CGSize) {
        if let view { matchPixels(to: view) }
    }

    /// The models are drawn at the screen's own pixels, however the box is scaled.
    private func matchPixels(to view: SKView) {
        #if os(iOS)
        let density = view.contentScaleFactor
        #else
        let density = view.window?.backingScaleFactor ?? 2
        #endif
        let fit = min(view.bounds.width / size.width, view.bounds.height / size.height)
        SolidArt.pixelScale = min(4, max(1, (fit * density * 2).rounded() / 2))
    }

    func applyTuning() {
        if session == nil { run.apply(tuning) }
        controls.throwDistance = CGFloat(tuning.throwDistance)
        controls.minimumThrow = CGFloat(tuning.minimumThrow)
        controls.invertedPitch = tuning.invertedPitch
        rollDuration = tuning.rollDuration
        speedDial.redBelow = CGFloat(tuning.flight.stallSpeed * 3.6)
        if session == nil { run.resizeFields(to: tuning.fieldLength) }
        altitudeDial.amberAbove = CGFloat(tuning.flight.thinAirFrom)
        altitudeDial.redAbove = CGFloat(tuning.flight.ceiling)
        applyLook()
        fieldNodes.forEach { $0.removeFromParent() }
        fieldNodes = run.model.strip.airfields.map { field in
            // Drawn with the field starting at 0; `render` places it.
            let local = Airfield(start: 0, length: field.length, name: field.name)
            let node = SKNode()
            let cones = SceneArt.approachCones(run.model, field: local, scale: scale)
            cones.name = "cones"
            node.addChild(cones)
            node.addChild(SceneArt.airfieldNode(local, scale: scale, palette: look.palette))
            SceneArt.setWindsock(
                in: node, step: run.windStep, direction: run.windDirection)
            fieldLayer.addChild(node)
            return node
        }
        minimap.reset(
            strip: run.model.strip,
            balloonColours: run.balloons.indices.map { look.palette.balloon($0).color() })
        resetTallies()
        resetHazards()
        resetSeats()
    }

    /// Build the world's look again if the run, its hour or its scenery changed,
    /// and recolour what takes the hour's light: the balloons and the readouts.
    private func applyLook() {
        let hour = tuning.timeOfDay(seeded: run.hour)
        guard look.needsBuild(run, hour: hour) else { return }
        look.build(run, hour: hour, scale: scale, box: size)
        backgroundColor = look.palette.sky[2].color()
        hudInk = look.palette.hudInk
        applyInk()
        balloonNodes.forEach { $0.removeFromParent() }
        balloonNodes = run.balloons.enumerated().map { i, b in
            let n = SceneArt.balloonNode(
                radius: CGFloat(b.radius) * scale, colour: look.palette.balloon(i), sway: i)
            n.position = CGPoint(x: b.x * scale, y: b.y * scale)
            if !b.popped { balloonLayer.addChild(n) }
            return n
        }
    }

    /// Fly `mode`: a fresh run of it, unless the run behind the title is that
    /// mode and nobody has touched it yet, which is then simply flown.
    public func start(_ mode: Run.Mode) {
        guard mode != self.mode || run.startedAt != nil else { return }
        self.mode = mode
        nextSeed += 1
        startRun()
    }

    func startRun() {
        session = nil
        localSeat = 0
        run = Run(
            seed: nextSeed, mode: mode, fieldLength: tuning.fieldLength, career: career)
        moneyTold = nil
        applyTuning()
        run.ammo = run.capacity
        markerNodes.forEach { $0.removeFromParent() }
        markerNodes = run.balloons.indices.map { i in
            let m = SceneArt.markerNode(scale: scale, colour: Palette.Base.balloons[i % 6].color())
            markerLayer.addChild(m)
            return m
        }
        planeNode.snap(inverted: false)
        flash = nil
    }

    public override func update(_ currentTime: TimeInterval) {
        defer { lastTime = currentTime }
        guard let last = lastTime, !simulationPaused else { return }
        let frameTime = min(currentTime - last, 0.25)
        accumulator += frameTime
        readInput()
        restartWhenFinishedAndFired()
        if let session, !session.isHost {
            guestFrame(session, dt: frameTime, at: currentTime)
        }
        while accumulator >= FlightModel.dt {
            step(input)
            showStepEvents(at: currentTime)
            accumulator -= FlightModel.dt
        }
        bankTheTill()
        render(at: currentTime)
        publishHUD()
    }

    private func render(at now: TimeInterval) {
        let plane = me.plane
        placePlane(plane, at: now)
        // Everything on the strip is drawn at its lap nearest the plane, so the seam never shows.
        let strip = run.model.strip
        let near = { (x: Double) -> CGFloat in
            CGFloat(plane.x + strip.offset(from: plane.x, to: x)) * self.scale
        }
        placeFields(near: near)
        placeBalloons(near: near)
        layoutTracers(&bulletNodes, for: me.bullets, near: near, in: bulletLayer)
        follow(plane)
        look.update(
            run, planePoints: planeNode.position, cameraY: cameraY, scale: scale, box: size)
        placeHazards(near: near)
        placeSeats(near: near, at: now)
        updateMarkers()
        updateHUD(at: now)
    }

    private func placePlane(_ plane: PlaneState, at now: TimeInterval) {
        planeNode.position = CGPoint(x: plane.x * scale, y: plane.y * scale)
        let wrecked: Bool = { if case .wrecked = me.phase { return true } else { return false } }()
        planeNode.alpha = wrecked && Int(now * 8) % 2 == 0 ? 0.25 : 1
        show(me, seat: localSeat, on: planeNode, at: now)
    }

    /// Balloons at their lap; one that popped this frame bursts.
    private func placeBalloons(near: (Double) -> CGFloat) {
        for (i, b) in run.balloons.enumerated() {
            if b.popped && balloonNodes[i].parent != nil && !balloonNodes[i].hasActions() {
                SceneArt.burst(balloonNodes[i])
            }
            if !b.popped {
                balloonNodes[i].position = CGPoint(x: near(b.x), y: CGFloat(b.y) * scale)
            }
        }
    }

    /// One tracer per round, re-laid each frame; the trail grows over a
    /// round's first tenth of a second so it never wears a tail through the nose.
    func layoutTracers(
        _ nodes: inout [SKNode], for rounds: [Bullet], near: (Double) -> CGFloat, in layer: SKNode
    ) {
        while nodes.count < rounds.count {
            let n = SceneArt.tracerNode(scale: scale)
            layer.addChild(n)
            nodes.append(n)
        }
        for (i, n) in nodes.enumerated() {
            n.isHidden = i >= rounds.count
            guard i < rounds.count else { continue }
            let b = rounds[i]
            n.position = CGPoint(x: near(b.x), y: b.y * scale)
            n.zRotation = atan2(b.vy, b.vx)
            n.children.first?.xScale = CGFloat(min(1, b.age * 10))
        }
    }

    private func follow(_ plane: PlaneState) {
        // Camera: follows sideways always; up and down it keeps the lowest ground
        // near the plane on the anchor line, and rises further once the plane
        // would leave the top 40% of the view, easing so a loop does not yank
        // the ground.
        let below =
            [-30.0, 0, 30].map { run.model.strip.groundHeight(at: plane.x + $0) }.min() ?? 0
        let target2 = max(below * scale, planeNode.position.y - size.height * 0.4)
        cameraY += (target2 - cameraY) * 0.12
        world.position = CGPoint(x: -planeNode.position.x, y: -cameraY)
    }

    // MARK: Input

    #if os(iOS)
    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { controls.began(t, in: self) }
        if hud.parked { hud.nudges += 1 }
    }
    public override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { controls.moved(t, in: self) }
    }
    public override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { controls.ended(t) }
    }
    public override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { controls.ended(t) }
    }
    #endif

    #if os(macOS)
    /// Keyboard stands in for the thumbs: ↓ nose up, ↑ nose down, space fires.
    public func keyboard(_ press: KeyPress) {
        controls.keyboard(press)
    }
    #endif
}
