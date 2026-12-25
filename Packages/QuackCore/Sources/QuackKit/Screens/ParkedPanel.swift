import QuackCore
import SwiftUI

/// What a parked plane can do, as buttons: pick a job from the board, and
/// take off one way or the other. The stick and the trigger are for the air.
struct ParkedPanel: View {
    @ObservedObject var state: HUDState
    let pick: (Int) -> Void
    let takeOff: (Double) -> Void

    var body: some View {
        VStack(spacing: 10) {
            if let carrying = state.carrying {
                Text(job(carrying) + " " + String(localized: "aboard", bundle: .module))
                    .font(.custom("AvenirNext-DemiBold", size: 15, relativeTo: .body))
                    .foregroundStyle(TitleScreen.ink.opacity(0.8))
            } else if !state.board.isEmpty {
                // One over the other: side by side they reach under the thumb pads on a phone.
                VStack(spacing: 6) {
                    ForEach(state.board.indices, id: \.self) { i in
                        card(state.board[i], picked: i == state.chosen) { pick(i) }
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
            }
            HStack(spacing: 10) {
                if way > 0 { otherWay }
                Button {
                    takeOff(way)
                } label: {
                    way > 0
                        ? Text("Take off", bundle: .module) + Text(verbatim: "  ▶")
                        : Text(verbatim: "◀  ") + Text("Take off", bundle: .module)
                }
                .buttonStyle(TakeOffButtonStyle())
                .modifier(Pulse(beats: Double(state.nudges)))
                .animation(.easeInOut(duration: 0.4), value: state.nudges)
                if way < 0 { otherWay }
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(TitleScreen.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(TitleScreen.ink.opacity(0.25), lineWidth: 1.5))
    }

    /// Toward the job's destination, or the way the plane faces.
    private var way: Double { state.takeOffWay < 0 ? -1 : 1 }

    private var otherWay: some View {
        SmallButton(title: Text(verbatim: way > 0 ? "◀" : "▶")) { takeOff(-way) }
            .accessibilityLabel(Text("Take off the other way", bundle: .module))
    }

    private func job(_ c: Contract) -> String {
        let name = state.fieldNames.indices.contains(c.to) ? state.fieldNames[c.to] : ""
        return c.kind == .passenger
            ? String(localized: "Passenger to \(name)", bundle: .module)
            : String(localized: "Mail for \(name)", bundle: .module)
    }

    private func card(_ c: Contract, picked: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(job(c))
                    .font(.custom("AvenirNext-Bold", size: 15, relativeTo: .body))
                Text("\(Int(c.fare)) fr", bundle: .module)
                    .font(.custom("AvenirNext-DemiBold", size: 13, relativeTo: .caption))
                    .opacity(0.8)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .foregroundStyle(picked ? Color.white : TitleScreen.ink)
            .background(
                picked ? TitleScreen.trim : TitleScreen.ink.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// A compact capsule button for the parked panel.
struct SmallButton: View {
    let title: Text
    let action: () -> Void

    var body: some View {
        Button(action: action) { title }
            .buttonStyle(SmallButtonStyle())
    }
}

private struct SmallButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.custom("AvenirNext-Bold", size: 16, relativeTo: .body))
            .padding(.vertical, 8)
            .padding(.horizontal, 18)
            .foregroundStyle(Color.white)
            .background(TitleScreen.trim, in: Capsule())
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// The one thing to press on the ground, so it is the biggest thing there.
private struct TakeOffButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.custom("AvenirNext-Bold", size: 22, relativeTo: .title3))
            .padding(.vertical, 12)
            .padding(.horizontal, 34)
            .foregroundStyle(Color.white)
            .background(TitleScreen.trim, in: Capsule())
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Swells and settles once for each whole beat counted.
private struct Pulse: GeometryEffect {
    var beats: Double

    var animatableData: Double {
        get { beats }
        set { beats = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let k = 1 + 0.14 * abs(sin(beats * .pi))
        let t = CGAffineTransform(translationX: size.width / 2, y: size.height / 2)
            .scaledBy(x: k, y: k)
            .translatedBy(x: -size.width / 2, y: -size.height / 2)
        return ProjectionTransform(t)
    }
}
