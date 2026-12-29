import SwiftUI

struct FeedbackButton: View {
    let icon: String
    let title: L10n
    let tint: Color
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(Typography.title)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(title)
                    .font(Typography.button)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(.flat(.secondary, size: .large))
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(identifier)
    }
}

struct FeedbackPanelContent: View {
    @ObservedObject var viewModel: RideViewModel

    private var endedByEmergency: Bool {
        viewModel.completedSummary?.status == .emergencyStopped
    }

    var body: some View {
        if endedByEmergency {
            if let summary = viewModel.completedSummary {
                Text(Formatters.currency(summary.price))
                    .font(Typography.fare)
                    .foregroundStyle(Palette.textPrimary.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityIdentifier(AccessibilityID.feedbackPrice)
            }
            Button {
                viewModel.skipFeedback()
            } label: {
                Text(L10n.summaryDone)
            }
            .buttonStyle(.flat(.primary))
            .accessibilityIdentifier(AccessibilityID.summaryDone)
            .reveal(1)
        } else {
            VStack(spacing: 6) {
                Text(L10n.feedbackTitle)
                    .font(Typography.headline)
                    .foregroundStyle(Palette.textSecondary.color)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let summary = viewModel.completedSummary {
                    Text(Formatters.currency(summary.price))
                        .font(Typography.fare)
                        .foregroundStyle(Palette.textPrimary.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityIdentifier(AccessibilityID.feedbackPrice)
                }
            }
            .frame(maxWidth: .infinity)
            .reveal(0)
            Text(L10n.feedbackQuestion)
                .font(Typography.headline)
                .foregroundStyle(Palette.textPrimary.color)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .reveal(1)
            AdaptiveStack(spacing: 12) {
                FeedbackButton(
                    icon: "hand.thumbsup.fill",
                    title: .feedbackYes,
                    tint: Palette.mint.color,
                    identifier: AccessibilityID.feedbackUp
                ) {
                    viewModel.submitFeedback(liked: true)
                }
                FeedbackButton(
                    icon: "hand.thumbsdown.fill",
                    title: .feedbackNo,
                    tint: Palette.coral.color,
                    identifier: AccessibilityID.feedbackDown
                ) {
                    viewModel.submitFeedback(liked: false)
                }
            }
            .reveal(2)
            Button {
                viewModel.skipFeedback()
            } label: {
                Text(L10n.feedbackSkip)
            }
            .buttonStyle(.flat(.secondary, size: .compact))
            .accessibilityIdentifier(AccessibilityID.feedbackCancel)
            .reveal(3)
        }
    }
}
