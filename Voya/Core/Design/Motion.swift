import SwiftUI

private struct VoyaReduceMotionKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var voyaReduceMotion: Bool {
        get { self[VoyaReduceMotionKey.self] }
        set { self[VoyaReduceMotionKey.self] = newValue }
    }
}

enum Motion {
    static let panel = Animation.spring(response: 0.56, dampingFraction: 0.93)
    static let content = Animation.easeInOut(duration: 0.32)
    static let selection = Animation.spring(response: 0.4, dampingFraction: 0.92)
    static let list = Animation.spring(response: 0.48, dampingFraction: 0.94)
    static let press = Animation.easeOut(duration: 0.18)
    static let screen = Animation.spring(response: 0.58, dampingFraction: 0.94)
    static let entrance = Animation.spring(response: 0.76, dampingFraction: 0.93)
    static let landing = Animation.spring(response: 0.62, dampingFraction: 0.93)
    static let breath = Animation.easeInOut(duration: 2).repeatForever(autoreverses: true)
    static let pulse = Animation.easeOut(duration: 2).repeatForever(autoreverses: false)
    static let camera = Animation.easeInOut(duration: 0.6)
    static let seatbeltPulse = Animation.easeInOut(duration: 1.5).repeatForever(autoreverses: true)

    static func panelTransition(reduced: Bool) -> AnyTransition {
        reduced ? .opacity : .move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.97, anchor: .bottom))
    }

    static func contentTransition(reduced: Bool) -> AnyTransition {
        reduced ? .opacity : .opacity.combined(with: .scale(scale: 0.97, anchor: .bottom)).combined(with: .move(edge: .bottom))
    }

    static func topTransition(reduced: Bool) -> AnyTransition {
        reduced ? .opacity : .move(edge: .top).combined(with: .opacity)
    }
}

struct EntranceModifier: ViewModifier {
    let offset: CGFloat
    let scale: CGFloat
    let animation: Animation

    @Environment(\.voyaReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : offset)
            .scaleEffect(shown || reduceMotion ? 1 : scale)
            .onAppear {
                guard !shown else { return }
                guard !reduceMotion else {
                    shown = true
                    return
                }
                withAnimation(animation) {
                    shown = true
                }
            }
    }
}

struct BreathingModifier: ViewModifier {
    @Environment(\.voyaReduceMotion) private var reduceMotion
    @State private var breathing = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(breathing && !reduceMotion ? 1.06 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(Motion.breath) {
                    breathing = true
                }
            }
    }
}

struct PulseRing: View {
    let color: Color
    let size: CGFloat
    let lineWidth: CGFloat

    @Environment(\.voyaReduceMotion) private var reduceMotion
    @State private var expanding = false

    init(color: Color, size: CGFloat, lineWidth: CGFloat = 2) {
        self.color = color
        self.size = size
        self.lineWidth = lineWidth
    }

    var body: some View {
        Circle()
            .stroke(color, lineWidth: lineWidth)
            .frame(width: size, height: size)
            .scaleEffect(expanding && !reduceMotion ? 1.8 : 1)
            .opacity(expanding && !reduceMotion ? 0 : 0.55)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(Motion.pulse) {
                    expanding = true
                }
            }
            .accessibilityHidden(true)
    }
}

extension View {
    func reveal(_ index: Int = 0) -> some View {
        modifier(EntranceModifier(
            offset: 20,
            scale: 0.96,
            animation: Animation.spring(response: 0.46, dampingFraction: 0.92).delay(Double(index) * 0.045)
        ))
    }

    func tabEntrance() -> some View {
        modifier(EntranceModifier(offset: 24, scale: 0.96, animation: Motion.screen))
    }

    func screenEntrance(_ index: Int = 0) -> some View {
        modifier(EntranceModifier(
            offset: 28,
            scale: 0.94,
            animation: Animation.spring(response: 0.54, dampingFraction: 0.92).delay(Double(index) * 0.045)
        ))
    }

    func breathing() -> some View {
        modifier(BreathingModifier())
    }
}
