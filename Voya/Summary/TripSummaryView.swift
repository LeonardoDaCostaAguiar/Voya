import SwiftUI

extension TripStatus {
    var title: L10n {
        switch self {
        case .completed: return .historyStatusCompleted
        case .emergencyStopped: return .historyStatusEmergency
        case .canceled: return .historyStatusCanceled
        }
    }

    var summaryTitle: L10n {
        switch self {
        case .completed: return .summaryTitle
        case .emergencyStopped: return .historyStatusEmergency
        case .canceled: return .historyStatusCanceled
        }
    }

    var icon: String {
        switch self {
        case .completed: return "checkmark.circle.fill"
        case .emergencyStopped: return "exclamationmark.octagon.fill"
        case .canceled: return "xmark.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .completed: return Palette.mint.color
        case .emergencyStopped, .canceled: return Palette.coral.color
        }
    }
}

struct AddressRow: View {
    let title: L10n
    let primary: String
    let secondary: String?
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Circle()
                .fill(tint)
                .frame(width: 14, height: 14)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Typography.caption)
                    .foregroundStyle(Palette.textSecondary.color)
                Text(primary)
                    .font(Typography.headline)
                    .foregroundStyle(Palette.textPrimary.color)
                    .fixedSize(horizontal: false, vertical: true)
                if let secondary, !secondary.isEmpty, secondary != primary {
                    Text(secondary)
                        .font(Typography.body)
                        .foregroundStyle(Palette.textSecondary.color)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

struct FlagRow: View {
    let icon: String
    let title: L10n
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .frame(minWidth: 24)
                .accessibilityHidden(true)
            Text(title)
                .font(Typography.caption)
                .foregroundStyle(Palette.textPrimary.color)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .flatTile(cornerRadius: Radius.tile)
    }
}

struct VerbatimFlagRow: View {
    let icon: String
    let text: String
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .frame(minWidth: 24)
                .accessibilityHidden(true)
            Text(verbatim: text)
                .font(Typography.caption)
                .foregroundStyle(Palette.textPrimary.color)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .flatTile(cornerRadius: Radius.tile)
    }
}

struct FeedbackFlagRow: View {
    let liked: Bool

    private var answer: L10n {
        liked ? .feedbackYes : .feedbackNo
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(L10n.summaryFeedback)
                .font(Typography.caption)
                .foregroundStyle(Palette.textPrimary.color)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Image(systemName: liked ? "hand.thumbsup.fill" : "hand.thumbsdown.fill")
                .foregroundStyle(liked ? Palette.mint.color : Palette.coral.color)
                .frame(minWidth: 24)
                .accessibilityHidden(true)
            Text(answer)
                .font(Typography.caption)
                .foregroundStyle(Palette.textPrimary.color)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .flatTile(cornerRadius: Radius.tile)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(L10n.summaryFeedback.localized) \(answer.localized)"))
        .accessibilityIdentifier(AccessibilityID.summaryFeedback)
    }
}

struct TotalsCard: View {
    let spent: Double
    let saved: Double
    let spentIdentifier: String
    let savedIdentifier: String
    var showsSavedWhenZero = true

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var showsSaved: Bool {
        showsSavedWhenZero || saved > 0
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize && showsSaved {
                VStack(spacing: 12) {
                    column(title: .historyTotalSpent, value: spent, identifier: spentIdentifier, color: Palette.textPrimary.color)
                    Rectangle()
                        .fill(Palette.divider.color)
                        .frame(height: 1)
                        .padding(.horizontal, 12)
                        .accessibilityHidden(true)
                    column(title: .summarySaved, value: saved, identifier: savedIdentifier, color: Palette.accent.color)
                }
            } else {
                HStack(spacing: 0) {
                    column(title: .historyTotalSpent, value: spent, identifier: spentIdentifier, color: Palette.textPrimary.color)
                    if showsSaved {
                        Rectangle()
                            .fill(Palette.divider.color)
                            .frame(width: 1)
                            .padding(.vertical, 4)
                            .accessibilityHidden(true)
                        column(title: .summarySaved, value: saved, identifier: savedIdentifier, color: Palette.accent.color)
                    }
                }
            }
        }
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity)
        .flatCard()
    }

    private func column(title: L10n, value: Double, identifier: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(Typography.caption)
                .foregroundStyle(Palette.textSecondary.color)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(Formatters.currency(value))
                .font(Typography.title)
                .foregroundStyle(color)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityIdentifier(identifier)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 12)
    }
}

struct TripSummaryContent: View {
    @Environment(\.unitSystem) private var units
    let summary: TripSummary

    var body: some View {
        VStack(spacing: 20) {
            TotalsCard(
                spent: summary.price,
                saved: summary.savedAmount,
                spentIdentifier: AccessibilityID.summaryPrice,
                savedIdentifier: AccessibilityID.summarySaved,
                showsSavedWhenZero: false
            )

            VStack(alignment: .leading, spacing: 18) {
                AddressRow(
                    title: .summaryOrigin,
                    primary: summary.originAddress,
                    secondary: nil,
                    tint: Palette.accent.color
                )
                AddressRow(
                    title: .summaryDestination,
                    primary: summary.destinationName,
                    secondary: summary.destinationAddress,
                    tint: Palette.coral.color
                )
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .flatCard()

            AdaptiveStack(spacing: 12) {
                StatTile(
                    title: .summaryDistance,
                    value: Formatters.distance(summary.distanceMeters, units: units),
                    identifier: "summary.distance"
                )
                StatTile(
                    title: .summaryDuration,
                    value: Formatters.duration(summary.durationSeconds),
                    identifier: "summary.duration"
                )
            }
            AdaptiveStack(spacing: 12) {
                StatTile(
                    title: .historyDate,
                    value: Formatters.dateOnly(summary.endedAt),
                    identifier: "summary.date"
                )
                StatTile(
                    title: .summaryTime,
                    value: Formatters.time(summary.endedAt),
                    identifier: AccessibilityID.summaryTime
                )
            }
            AdaptiveStack(spacing: 12) {
                StatTile(
                    title: .historyStatus,
                    value: summary.status.title.localized,
                    identifier: "summary.status"
                )
                StatTile(
                    title: .summaryService,
                    value: summary.category.title,
                    identifier: AccessibilityID.summaryService
                )
            }
            if !summary.paymentTitle.isEmpty {
                StatTile(
                    title: .ridePayment,
                    value: summary.paymentTitle,
                    identifier: AccessibilityID.summaryPayment
                )
            }
            if summary.pointsEarned > 0 {
                VerbatimFlagRow(
                    icon: "star.circle.fill",
                    text: PointsText.earned(summary.pointsEarned),
                    tint: Palette.mint.color
                )
            }
            if let liked = summary.liked {
                FeedbackFlagRow(liked: liked)
            }
            if summary.status == .canceled {
                FlagRow(icon: "xmark.circle.fill", title: .summaryCancellationFee, tint: Palette.coral.color)
            }
            if summary.status == .emergencyStopped {
                FlagRow(icon: "exclamationmark.octagon.fill", title: .summaryEmergencyEnded, tint: Palette.coral.color)
            }
            if summary.routeChanged {
                FlagRow(icon: "arrow.triangle.turn.up.right.diamond", title: .summaryRouteChanged, tint: Palette.accent.color)
            }
            if summary.reportedProblem {
                FlagRow(icon: "exclamationmark.triangle.fill", title: .summaryProblemReported, tint: Palette.coral.color)
            }
        }
    }
}

struct TripSummaryView: View {
    let summary: TripSummary
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: summary.status.icon)
                            .font(Typography.title)
                            .foregroundStyle(summary.status.tint)
                            .accessibilityHidden(true)
                        Text(summary.status.summaryTitle)
                            .font(Typography.largeTitle)
                            .foregroundStyle(Palette.textPrimary.color)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("summary.title")
                    }
                    TripSummaryContent(summary: summary)
                }
                .padding(20)
            }
            Button(action: onDone) {
                Text(L10n.summaryDone)
            }
            .buttonStyle(.flat(.primary))
            .accessibilityIdentifier(AccessibilityID.summaryDone)
            .padding(20)
        }
        .background(SectionBackground())
        .screenEntrance()
    }
}
