import SwiftUI

enum SplashConfiguration {
    static let fallbackSeconds: TimeInterval = 2.4
    static let maxVideoSeconds: TimeInterval = 8
    static let watchdogSeconds: TimeInterval = maxVideoSeconds + 0.5
    static let videoName = "SplashVideo"
    static let videoExtension = "mp4"
    static let showArgument = "-show-splash"
    static let uiTestingArgument = "-uitesting"

    static var videoURL: URL? {
        Bundle.main.url(forResource: videoName, withExtension: videoExtension)
    }

    static func isEnabled(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> Bool {
        if arguments.contains(showArgument) { return true }
        if arguments.contains(uiTestingArgument) { return false }
        if environment["XCTestConfigurationFilePath"] != nil { return false }
        return true
    }
}

enum SplashStyle {
    static let backgroundTop = Color(UIColor(hex: 0x0A1219))
    static let overlayTop = Color(UIColor(hex: 0x0A1219))
    static let overlayBottom = Color(UIColor(hex: 0x2F5D8A))
    static let transparency = 0.4
    static let overlayOpacity = 1 - transparency
    static let logoOpacity = 1 - transparency
}

struct SplashView: View {
    var onFinished: () -> Void = {}

    @Environment(\.voyaReduceMotion) private var reduceMotion
    @State private var logoShown = false

    var body: some View {
        ZStack {
            SplashStyle.backgroundTop
                .ignoresSafeArea()

            SplashVideoView(url: SplashConfiguration.videoURL, onFinish: onFinished)
                .ignoresSafeArea()
                .accessibilityHidden(true)

            LinearGradient(
                colors: [SplashStyle.overlayTop, SplashStyle.overlayBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .opacity(SplashStyle.overlayOpacity)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            VStack(spacing: 0) {
                Spacer(minLength: 0)

                VoyaLogo(style: .splash)
                    .environment(\.colorScheme, .dark)
                    .opacity(logoShown ? SplashStyle.logoOpacity : 0)
                    .scaleEffect(logoShown ? 1 : 0.94)
                    .offset(y: logoShown ? 0 : 24)
                    .padding(.bottom, 56)
            }
            .padding(.horizontal, 24)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.splash)
        .onAppear {
            guard !reduceMotion else {
                logoShown = true
                return
            }
            withAnimation(Motion.entrance.delay(0.4)) {
                logoShown = true
            }
        }
    }
}
