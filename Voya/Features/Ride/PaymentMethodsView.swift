import SwiftUI

struct PaymentOptionRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let method: PaymentMethod
    let isSelected: Bool
    var identifier: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                PaymentMethodIcon(method: method)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: method.summaryTitle)
                        .font(Typography.headline)
                        .foregroundStyle(Palette.textPrimary.color)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: method.kindDescription)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.textSecondary.color)
                        .multilineTextAlignment(.leading)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2, reservesSpace: !dynamicTypeSize.isAccessibilitySize)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(minHeight: 52, alignment: .top)
                Spacer(minLength: 0)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Palette.accent.color : Palette.textSecondary.color)
                    .accessibilityHidden(true)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .selectableRowCard(
                isSelected: isSelected,
                selectedTint: Palette.accent.color,
                selectedFill: Palette.accentSoft.color
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier ?? AccessibilityID.paymentOption(method.id))
    }
}

struct PaymentMethodsView: View {
    @ObservedObject var viewModel: RideViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showsRewards = false

    private var balanceText: String {
        PointsText.balance(viewModel.pointsBalance)
    }

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 16) {
                Text(L10n.paymentTitle)
                    .font(Typography.largeTitle)
                    .foregroundStyle(Palette.textPrimary.color)
                    .fixedSize(horizontal: false, vertical: true)
                VoyaCardButton {
                    showsRewards = true
                }
                .frame(maxWidth: .infinity)
                Text(verbatim: balanceText)
                    .font(Typography.headline)
                    .foregroundStyle(Palette.accent.color)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier(AccessibilityID.paymentPoints)
                Text(L10n.paymentAcceptedNote)
                    .font(Typography.body)
                    .foregroundStyle(Palette.textSecondary.color)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 10) {
                    ForEach(PaymentCatalog.methods) { method in
                        PaymentOptionRow(method: method, isSelected: viewModel.paymentMethod == method) {
                            viewModel.selectPaymentMethod(method)
                        }
                    }
                }
                Button {
                    dismiss()
                } label: {
                    Text(L10n.paymentDone)
                }
                .buttonStyle(.flat(.primary))
                .accessibilityIdentifier(AccessibilityID.paymentDone)
            }
            .padding(20)
        }
        .sheet(isPresented: $showsRewards) {
            RewardsView(balance: viewModel.pointsBalance) {
                showsRewards = false
            }
        }
    }
}
