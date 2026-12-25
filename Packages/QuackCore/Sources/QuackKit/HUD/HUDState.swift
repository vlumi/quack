import Combine
import QuackCore

/// What the SwiftUI layer needs to know about the run, published by the scene
/// when it changes: whether the plane is parked, and the board at the field.
@MainActor
public final class HUDState: ObservableObject {
    @Published public var parked = false
    /// The way the big take-off button goes: 1 right, -1 left.
    @Published public var takeOffWay: Double = 1
    /// Counts touches on the flying controls while parked, which do nothing
    /// there; the take-off button answers each one.
    @Published public var nudges = 0
    /// On the ground or just off it: the thumb pads say what they do.
    @Published public var briefing = false
    @Published public var board: [Contract] = []
    @Published public var chosen = 0
    @Published public var carrying: Contract?
    @Published public var fieldNames: [String] = []
    /// A Duckfight's end, and its standings.
    @Published public var fightOver = false
    @Published public var standings: [Standing] = []

    public struct Standing: Equatable, Sendable {
        public let name: String
        public let kills: Int
        public let downs: Int
        public let isMe: Bool
    }
}
