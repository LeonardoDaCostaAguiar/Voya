import SwiftUI
import UIKit

enum LoadingPhase: Equatable {
    case locating
    case identifying

    var message: L10n {
        switch self {
        case .locating: return .loadingLocating
        case .identifying: return .loadingIdentifying
        }
    }
}

struct LoadingView: View {
    let phase: LoadingPhase
    let error: L10n?
    let onCancel: () -> Void
    let onRetry: () -> Void

    @Environment(\.voyaReduceMotion) private var reduceMotion
    @State private var rotation: Double = 0
    @State private var glow = false

    private static let ringSize: CGFloat = 120
    private static let ringWidth: CGFloat = 7
    private static let dotSize: CGFloat = 10

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Palette.background.color
                    .ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 28) {
                        if let error {
                            errorContent(error)
                        } else {
                            ring(size: ringSize(for: proxy.size.width))
                            VStack(spacing: 8) {
                                Text(verbatim: "Voya")
                                    .font(Typography.title)
                                    .foregroundStyle(Palette.textPrimary.color)
                                Text(phase.message)
                                    .font(Typography.body)
                                    .foregroundStyle(Palette.textSecondary.color)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            progressBar
                        }
                        Button(action: onCancel) {
                            Text(L10n.rideCancel)
                        }
                        .buttonStyle(.flat(.secondary))
                    }
                    .padding(.horizontal, 32)
                    .padding(.vertical, 24)
                    .frame(width: proxy.size.width)
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(L10n.loadingTitle))
        .accessibilityValue(accessibilityStatus)
        .accessibilityIdentifier(AccessibilityID.loadingScreen)
        .onAppear {
            if reduceMotion {
                glow = true
            } else {
                withAnimation(Motion.pulse) {
                    rotation = 360
                }
                withAnimation(Motion.breath) {
                    glow = true
                }
            }
        }
        .onChange(of: phase) { _, _ in
            UIAccessibility.post(notification: .announcement, argument: phase.message.localized)
        }
        .onChange(of: error) { _, newError in
            guard let newError else { return }
            UIAccessibility.post(notification: .announcement, argument: newError.localized)
        }
    }

    private var accessibilityStatus: String {
        error?.localized ?? phase.message.localized
    }

    private func ringSize(for width: CGFloat) -> CGFloat {
        min(Self.ringSize, width * 0.32)
    }

    private func ring(size: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(Palette.divider.color.opacity(0.5), lineWidth: Self.ringWidth)
            ZStack {
                Circle()
                    .trim(from: 0.07, to: 0.93)
                    .stroke(Palette.accent.color, style: StrokeStyle(lineWidth: Self.ringWidth, lineCap: .round))
                Circle()
                    .fill(Palette.mint.color)
                    .frame(width: Self.dotSize, height: Self.dotSize)
                    .offset(y: -size / 2)
                    .scaleEffect(glow ? 1.3 : 1)
                    .shadow(
                        color: Palette.mint.color.opacity(glow ? 0.9 : 0.35),
                        radius: glow ? 10 : 4
                    )
            }
            .rotationEffect(.degrees(-90 + rotation))
            VoyaLogo(style: .navigation)
        }
        .frame(width: size, height: size)
    }

    private var progressBar: some View {
        ProgressView()
            .progressViewStyle(.linear)
            .tint(Palette.accent.color)
    }

    @ViewBuilder
    private func errorContent(_ error: L10n) -> some View {
        VStack(spacing: 8) {
            Text(L10n.errorTitle)
                .font(Typography.title)
                .foregroundStyle(Palette.textPrimary.color)
            Text(error)
                .font(Typography.body)
                .foregroundStyle(Palette.textSecondary.color)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        Button(action: onRetry) {
            Text(L10n.errorRetry)
        }
        .buttonStyle(.flat(.primary))
    }
}
