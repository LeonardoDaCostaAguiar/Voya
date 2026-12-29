import SwiftUI
import UIKit

struct SiriRequestLockView: View {
    let state: RideViewModel.SiriRequestState

    @Environment(\.voyaReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @State private var pulsing = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Palette.background.color
                    .ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 28) {
                        orb
                        VStack(spacing: 8) {
                            Text(L10n.siriLockTitle)
                                .font(Typography.title)
                                .foregroundStyle(Palette.textPrimary.color)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(detail)
                                .font(Typography.body)
                                .foregroundStyle(Palette.textSecondary.color)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(L10n.siriLockMessage)
                                .font(Typography.body)
                                .foregroundStyle(Palette.textSecondary.color)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        waveform
                    }
                    .padding(.horizontal, 32)
                    .padding(.vertical, 24)
                    .frame(width: proxy.size.width)
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(L10n.siriLockTitle))
        .accessibilityValue(detail)
        .accessibilityIdentifier(AccessibilityID.siriLockScreen)
        .onAppear {
            UIAccessibility.post(notification: .announcement, argument: L10n.siriLockTitle.localized)
            guard !reduceMotion else { return }
            withAnimation(Motion.breath) {
                pulsing = true
            }
        }
    }

    private var detail: String {
        guard let destinationTitle = state.destinationTitle else {
            return state.category.title
        }
        return "\(state.category.title) · \(destinationTitle)"
    }

    private var orb: some View {
        let outer: CGFloat = dynamicTypeSize.isAccessibilitySize ? 96 : 132
        let inner: CGFloat = dynamicTypeSize.isAccessibilitySize ? 72 : 96
        let dot: CGFloat = dynamicTypeSize.isAccessibilitySize ? 32 : 44
        return ZStack {
            Circle()
                .fill(Palette.accentSoft.color)
                .frame(width: outer, height: outer)
                .scaleEffect(pulsing ? 1.08 : 1)
            Circle()
                .fill(Palette.accent.color)
                .frame(width: inner, height: inner)
                .scaleEffect(pulsing ? 1.05 : 1)
            Circle()
                .fill(Palette.mint.color)
                .frame(width: dot, height: dot)
                .offset(x: pulsing ? 10 : -10, y: pulsing ? -8 : 8)
            Image(systemName: "waveform")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(colorScheme == .dark ? Palette.onSignal.color : Palette.onAccent.color)
        }
        .accessibilityHidden(true)
    }

    private var waveform: some View {
        HStack(spacing: 5) {
            ForEach(0..<9, id: \.self) { index in
                Capsule()
                    .fill(index % 2 == 0 ? Palette.accent.color : Palette.mint.color)
                    .frame(width: 5, height: barHeight(index))
            }
        }
        .frame(height: 36)
        .accessibilityHidden(true)
    }

    private func barHeight(_ index: Int) -> CGFloat {
        let base: [CGFloat] = [12, 22, 30, 18, 34, 18, 30, 22, 12]
        guard !reduceMotion else { return base[index] }
        return pulsing ? base[8 - index] : base[index]
    }
}
