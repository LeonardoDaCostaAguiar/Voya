import SwiftUI

struct VoyaCardButton: View {
    let identifier: String
    let action: () -> Void

    init(identifier: String = AccessibilityID.voyaCardImage, action: @escaping () -> Void) {
        self.identifier = identifier
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            PaymentCardArtwork(method: PaymentCatalog.voyaCard)
                .frame(maxWidth: 320)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(L10n.rewardsTitle))
        .accessibilityIdentifier(identifier)
    }
}

struct RewardTile: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let item: RewardItem
    let balance: Int
    let index: Int

    private var progress: Double {
        guard item.points > 0 else { return 1 }
        return min(max(Double(max(balance, 0)) / Double(item.points), 0), 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: item.icon)
                .font(Typography.title)
                .foregroundStyle(Palette.accent.color)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 76)
                .flatTile(cornerRadius: Radius.tile)
                .accessibilityHidden(true)
            Text(verbatim: item.name)
                .font(Typography.headline)
                .foregroundStyle(Palette.textPrimary.color)
                .multilineTextAlignment(.leading)
                .lineLimit(4)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 0 : 60, alignment: .top)
            Text(verbatim: "\(item.points.formatted()) \(L10n.rewardsPointsUnit.localized)")
                .font(Typography.headline)
                .foregroundStyle(Palette.accent.color)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            ProgressView(value: progress)
                .tint(item.isAffordable(with: balance) ? Palette.mint.color : Palette.accent.color)
            Group {
                if item.isAffordable(with: balance) {
                    Text(L10n.rewardsAvailable)
                } else {
                    Text(verbatim: PointsText.missing(item.missingPoints(for: balance)))
                }
            }
            .font(Typography.caption)
            .foregroundStyle(Palette.textSecondary.color)
            .lineLimit(3)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 0 : 32, alignment: .top)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .flatCard(cornerRadius: Radius.card)
        .reveal(index)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.rewardsItem(item.id))
    }
}

struct RewardsView: View {
    let balance: Int
    let onClose: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: 12)]
            : [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                Text(L10n.rewardsTitle)
                    .font(Typography.largeTitle)
                    .foregroundStyle(Palette.textPrimary.color)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(AccessibilityID.rewardsScreen)
                Spacer(minLength: 12)
                CircleCloseButton(identifier: AccessibilityID.rewardsClose, action: onClose)
            }
            .padding(20)
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    balanceCard
                    ForEach(RewardSection.allCases) { section in
                        VStack(alignment: .leading, spacing: 12) {
                            Text(section.title)
                                .font(Typography.headline)
                                .foregroundStyle(Palette.textPrimary.color)
                            .fixedSize(horizontal: false, vertical: true)
                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                                    RewardTile(item: item, balance: balance, index: index)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
        }
        .background(SectionBackground())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var balanceCard: some View {
        AdaptiveStack(spacing: 16) {
            PaymentCardArtwork(method: PaymentCatalog.voyaCard)
                .frame(width: 128)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.rewardsBalance)
                    .font(Typography.caption)
                    .foregroundStyle(Palette.textSecondary.color)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: balance.formatted())
                    .font(Typography.fare)
                    .foregroundStyle(Palette.textPrimary.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier(AccessibilityID.rewardsBalance)
                Text(L10n.rewardsPointsUnit)
                    .font(Typography.caption)
                    .foregroundStyle(Palette.textSecondary.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .flatCard()
    }
}
