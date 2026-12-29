import Foundation
import SwiftUI

#if VOYA_UNIT_TESTS
@testable import Voya
#endif

enum TripProgressGlide {
    static let steadyDuration: TimeInterval = 0.5
    static let transitionDuration: TimeInterval = 0.35

    static func duration(
        fromPhase: TripActivityPhase,
        toPhase: TripActivityPhase,
        fromProgress: Double,
        toProgress: Double
    ) -> TimeInterval {
        if toProgress < fromProgress {
            return 0
        }
        if fromPhase != toPhase {
            return transitionDuration
        }
        if toPhase == .paused {
            return 0
        }
        return steadyDuration
    }
}

enum SupportLightPulse {
    static func isOn(percent: Int) -> Bool {
        percent % 2 == 0
    }
}

struct TripProgressTrack: View {
    let progress: Double
    let phase: TripActivityPhase
    let track: Color
    let fill: Color
    let car: Color
    let carImageName: String
    var roofLightOn: Bool? = nil

    private static let carWidth: CGFloat = 44
    private static let carHeight: CGFloat = 22
    private static let trackHeight: CGFloat = 8
    private static let endpointDiameter: CGFloat = 10
    static let roofLightWidth: CGFloat = 5
    static let roofLightHeight: CGFloat = 15

    static func roofLightCenterX(carLeadingX: CGFloat) -> CGFloat {
        carLeadingX + carWidth / CGFloat(2) + carWidth * CGFloat(0.08)
    }

    static func fillWidth(progress: Double, availableWidth: CGFloat) -> CGFloat? {
        let clamped = min(max(progress, 0), 1)
        guard clamped > 0 else { return nil }
        let travel = max(availableWidth - carWidth, 0)
        return max(travel * CGFloat(clamped) + carWidth / CGFloat(2), trackHeight)
    }

    static func endpointCenterX(availableWidth: CGFloat) -> CGFloat {
        max(availableWidth - endpointDiameter / CGFloat(2), endpointDiameter / CGFloat(2))
    }

    private var clamped: Double {
        min(max(progress, 0), 1)
    }

    private var shownProgress: Double {
        clamped
    }

    private var glideAnimation: Animation? {
        guard phase == .approaching || phase == .inTrip || phase == .rescue else { return nil }
        let duration = TripProgressGlide.duration(
            fromPhase: phase,
            toPhase: phase,
            fromProgress: 0,
            toProgress: clamped
        )
        guard duration > 0 else { return nil }
        return .linear(duration: duration)
    }

    var body: some View {
        GeometryReader { proxy in
            let travel = max(proxy.size.width - Self.carWidth, 0)
            let x: CGFloat = travel * CGFloat(shownProgress)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(track)
                    .frame(height: Self.trackHeight)
                Capsule()
                    .fill(fill)
                    .frame(
                        width: Self.fillWidth(progress: shownProgress, availableWidth: proxy.size.width) ?? 0,
                        height: Self.trackHeight
                    )
                Circle()
                    .fill(car)
                    .frame(width: Self.endpointDiameter, height: Self.endpointDiameter)
                    .offset(x: Self.endpointCenterX(availableWidth: proxy.size.width) - Self.endpointDiameter / CGFloat(2))
                Image(carImageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: Self.carHeight, height: Self.carWidth)
                    .rotationEffect(.degrees(90))
                    .offset(x: x + (Self.carWidth - Self.carHeight) / CGFloat(2))
                if let roofLightOn {
                    Capsule()
                        .fill(Color.white)
                        .frame(width: Self.roofLightWidth, height: Self.roofLightHeight)
                        .overlay {
                            Capsule()
                                .stroke(Color.black.opacity(0.5), lineWidth: 0.8)
                        }
                        .shadow(color: .white.opacity(roofLightOn ? 0.95 : 0.1), radius: roofLightOn ? 6 : 1)
                        .opacity(roofLightOn ? 1 : 0.15)
                        .offset(x: Self.roofLightCenterX(carLeadingX: x) - Self.roofLightWidth / CGFloat(2))
                }
            }
            .frame(maxHeight: .infinity, alignment: .center)
        }
        .frame(height: 30)
        .animation(glideAnimation, value: progress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L10n.activityProgress))
        .accessibilityValue(Text(verbatim: "\(Int((clamped * 100).rounded()))%"))
    }
}
