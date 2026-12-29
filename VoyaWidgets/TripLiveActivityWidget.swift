import ActivityKit
import SwiftUI
import WidgetKit

private enum IslandColors {
    static let track = Color.white.opacity(0.22)
    static let secondary = Color.white.opacity(0.7)
}

struct TripLockScreenView: View {
    let attributes: TripActivityAttributes
    let state: TripActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: attributes.categoryTitle)
                        .font(Typography.caption.weight(.semibold))
                        .foregroundStyle(Palette.textSecondary.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(verbatim: state.statusText)
                        .font(Typography.headline)
                        .foregroundStyle(Palette.textPrimary.color)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                if state.showsProgressPercent {
                    Text(verbatim: "\(state.percent)%")
                        .font(Typography.fare)
                        .monospacedDigit()
                        .foregroundStyle(Palette.accent.color)
                        .layoutPriority(1)
                } else {
                    Text(state.estimatedArrival, style: .time)
                        .font(Typography.headline)
                        .monospacedDigit()
                        .foregroundStyle(Palette.textPrimary.color)
                        .layoutPriority(1)
                }
            }
            TripProgressTrack(
                progress: state.progress,
                phase: state.phase,
                track: Palette.divider.color,
                fill: Palette.accent.color,
                car: Palette.textPrimary.color,
                carImageName: LiveActivityCarImage.smallName(for: attributes.topCarImageName),
                roofLightOn: state.phase == .rescue ? SupportLightPulse.isOn(percent: state.percent) : nil
            )
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "mappin.circle.fill")
                    .font(Typography.title)
                    .foregroundStyle(Palette.coral.color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: state.destinationTitle)
                        .font(Typography.body.weight(.semibold))
                        .foregroundStyle(Palette.textPrimary.color)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: state.destinationAddress)
                        .font(Typography.captionSmall)
                        .foregroundStyle(Palette.textSecondary.color)
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if state.showsProgressPercent {
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(verbatim: attributes.arrivalLabel)
                            .font(Typography.caption)
                            .foregroundStyle(Palette.textSecondary.color)
                            .lineLimit(1)
                        Text(state.estimatedArrival, style: .time)
                            .font(Typography.headline)
                            .monospacedDigit()
                            .foregroundStyle(Palette.textPrimary.color)
                    }
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }
}

struct TripLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TripActivityAttributes.self) { context in
            TripLockScreenView(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(Palette.surface.color)
                .activitySystemActionForegroundColor(Palette.textPrimary.color)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(verbatim: context.attributes.categoryTitle)
                        .font(Typography.caption.weight(.semibold))
                        .foregroundStyle(IslandColors.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.leading, 16)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Group {
                        if context.state.showsProgressPercent {
                            Text(verbatim: "\(context.state.percent)%")
                                .font(Typography.title)
                                .monospacedDigit()
                                .foregroundStyle(Color(Palette.accent.resolved(for: .dark)))
                                } else {
                            Text(context.state.estimatedArrival, style: .time)
                                .font(Typography.body.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(Color.white)
                        }
                    }
                    .padding(.trailing, 16)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verbatim: context.state.statusText)
                            .font(Typography.headline)
                            .foregroundStyle(Color.white)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .fixedSize(horizontal: false, vertical: true)
                        TripProgressTrack(
                            progress: context.state.progress,
                            phase: context.state.phase,
                            track: IslandColors.track,
                            fill: Color(Palette.accent.resolved(for: .dark)),
                            car: Color.white,
                            carImageName: LiveActivityCarImage.smallName(for: context.attributes.topCarImageName),
                            roofLightOn: context.state.phase == .rescue ? SupportLightPulse.isOn(percent: context.state.percent) : nil
                        )
                        HStack(alignment: .center, spacing: 8) {
                            Image(systemName: "mappin.circle.fill")
                                .foregroundStyle(Color(Palette.coral.resolved(for: .dark)))
                            Text(verbatim: context.state.destinationAddress)
                                .font(Typography.captionSmall)
                                .foregroundStyle(Color.white)
                                .lineLimit(2)
                                .minimumScaleFactor(0.75)
                                .fixedSize(horizontal: false, vertical: true)
                            if context.state.showsProgressPercent {
                                Spacer(minLength: 6)
                                Text(context.state.estimatedArrival, style: .time)
                                    .font(Typography.body.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Color.white)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 4)
                }
            } compactLeading: {
                VoyaMarkView()
                    .frame(width: 20, height: 20)
                    .accessibilityHidden(true)
            } compactTrailing: {
                if context.state.showsProgressPercent {
                    Text(verbatim: "\(context.state.percent)%")
                        .font(Typography.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Color(Palette.accent.resolved(for: .dark)))
                } else {
                    Text(context.state.estimatedArrival, style: .time)
                        .font(Typography.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.white)
                }
            } minimal: {
                VoyaMarkView()
                    .accessibilityHidden(true)
            }
            .keylineTint(Color(Palette.accent.resolved(for: .dark)))
        }
    }
}

struct VoyaMarkView: View {
    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let lineWidth = size * 0.14
            let dotSize = size * 0.26
            ZStack {
                Circle()
                    .stroke(Color.white, lineWidth: lineWidth)
                    .frame(width: size - lineWidth, height: size - lineWidth)
                Circle()
                    .fill(Palette.mint.color)
                    .frame(width: dotSize, height: dotSize)
                    .offset(x: size * 0.38, y: -size * 0.16)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}
