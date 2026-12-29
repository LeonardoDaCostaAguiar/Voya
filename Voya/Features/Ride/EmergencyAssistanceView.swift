import SwiftUI

struct EmergencyNatureRow: View {
    @Environment(\.haptics) private var haptics
    @ScaledMetric(relativeTo: .title3) private var scaledIconSize: CGFloat = 44

    private var iconSize: CGFloat {
        min(scaledIconSize, 64)
    }

    let nature: EmergencyNature
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.voyaReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            haptics.play(.selection)
            action()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: nature.icon)
                    .font(.title3)
                    .foregroundStyle(Palette.coral.color)
                    .frame(width: iconSize, height: iconSize)
                    .flatTile(cornerRadius: Radius.tile)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(nature.title)
                        .font(Typography.headline)
                        .foregroundStyle(Palette.textPrimary.color)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(nature.detail)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.textSecondary.color)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Palette.coral.color : Palette.textSecondary.color)
                    .accessibilityHidden(true)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .selectableRowCard(
                isSelected: isSelected,
                selectedTint: Palette.coral.color,
                selectedFill: Palette.surface.color
            )
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .animation(reduceMotion ? nil : Motion.selection, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(AccessibilityID.emergencyNature(nature))
    }
}

struct HelpOnWayBanner: View {
    static let horizontalPadding: CGFloat = 16

    var nature: EmergencyNature? = nil
    var showsTitle = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showsTitle {
                HStack(spacing: 14) {
                    ZStack {
                        PulseRing(color: Palette.mint.color, size: 44)
                        Image(systemName: "cross.circle.fill")
                            .font(.title)
                            .foregroundStyle(Palette.mint.color)
                            .frame(width: 44, height: 44)
                            .accessibilityHidden(true)
                    }
                    Text(L10n.emergencyHelpOnWayTitle)
                        .font(Typography.headline)
                        .foregroundStyle(Palette.textPrimary.color)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
            Text(L10n.emergencyHelpOnWayMessage)
                .font(Typography.body)
                .foregroundStyle(Palette.textSecondary.color)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(L10n.supportInsuranceNote)
                .font(Typography.caption)
                .foregroundStyle(Palette.textSecondary.color)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            if let nature {
                Text(nature.title)
                    .font(Typography.caption)
                    .foregroundStyle(Palette.accent.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Self.horizontalPadding)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(Palette.mint.color.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .strokeBorder(Palette.mint.color, lineWidth: 1.5)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.emergencyHelpOnWay)
    }
}

struct EmergencyAssistanceView: View {
    @ObservedObject var viewModel: RideViewModel
    let onClose: () -> Void

    @Environment(\.voyaReduceMotion) private var reduceMotion

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 16) {
                if viewModel.helpOnWay {
                    HelpOnWayBanner(nature: viewModel.emergencyNature)
                } else {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "exclamationmark.octagon.fill")
                            .font(.title)
                            .foregroundStyle(Palette.coral.color)
                            .accessibilityHidden(true)
                        Text(L10n.emergencyQuestion)
                            .font(Typography.largeTitle)
                            .foregroundStyle(Palette.textPrimary.color)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier(AccessibilityID.emergencyScreen)
                    }
                    VStack(spacing: 10) {
                        ForEach(EmergencyNature.allCases) { nature in
                            EmergencyNatureRow(nature: nature, isSelected: viewModel.emergencyNature == nature) {
                                viewModel.selectEmergencyNature(nature)
                                if viewModel.emergencyNature == nature {
                                    onClose()
                                }
                            }
                        }
                    }
                    if let nature = viewModel.emergencyNature, let error = viewModel.errorKey {
                        Text(error)
                            .font(Typography.body)
                            .foregroundStyle(Palette.coral.color)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            viewModel.selectEmergencyNature(nature)
                        } label: {
                            Text(L10n.emergencyRetryRescue)
                        }
                        .buttonStyle(.flat(.secondary, size: .regular))
                    }
                    Text(L10n.supportInsuranceNote)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.textSecondary.color)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button(action: onClose) {
                    Text(L10n.emergencyReturn)
                }
                .buttonStyle(.flat(.secondary))
                .accessibilityIdentifier(AccessibilityID.emergencyClose)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)
        }
        .animation(reduceMotion ? nil : Motion.content, value: viewModel.helpOnWay)
        .animation(reduceMotion ? nil : Motion.content, value: viewModel.emergencyNature)
        .screenEntrance()
    }
}
