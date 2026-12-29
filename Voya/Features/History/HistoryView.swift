import SwiftUI

extension View {
    func plainRow() -> some View {
        listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

struct HistoryRow: View {
    let trip: TripSummary

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title3) private var scaledIconSize: CGFloat = 44

    private var iconSize: CGFloat {
        min(scaledIconSize, 64)
    }

    private var icon: String {
        switch trip.status {
        case .completed: return "checkmark.circle.fill"
        case .emergencyStopped: return "exclamationmark.octagon.fill"
        case .canceled: return "xmark.circle.fill"
        }
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 14) {
                        statusIcon
                        Spacer(minLength: 8)
                        priceText
                    }
                    textColumn
                }
            } else {
                HStack(spacing: 14) {
                    statusIcon
                    textColumn
                    Spacer(minLength: 8)
                    priceText
                }
            }
        }
        .padding(16)
        .flatCard(cornerRadius: Radius.card)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(trip.status.title.localized), \(trip.destinationName), \(Formatters.currency(trip.price))"))
    }

    private var statusIcon: some View {
        Image(systemName: icon)
            .font(.title3)
            .foregroundStyle(trip.status == .completed ? Palette.mint.color : Palette.coral.color)
            .frame(width: iconSize, height: iconSize)
            .flatTile(cornerRadius: Radius.tile)
            .accessibilityHidden(true)
    }

    private var textColumn: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(trip.destinationName)
                .font(Typography.headline)
                .foregroundStyle(Palette.textPrimary.color)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
            Text(trip.originAddress)
                .font(Typography.caption)
                .foregroundStyle(Palette.textSecondary.color)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(Formatters.dateTime(trip.endedAt))
                .font(Typography.caption)
                .foregroundStyle(Palette.textSecondary.color)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var priceText: some View {
        Text(Formatters.currency(trip.price))
            .font(Typography.headline)
            .foregroundStyle(Palette.textPrimary.color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .layoutPriority(1)
    }
}

struct HistoryView: View {
    @ObservedObject var viewModel: HistoryViewModel
    @Environment(\.voyaReduceMotion) private var reduceMotion

    var onRequestRide: (() -> Void)? = nil

    private let rowInsets = EdgeInsets(top: 9, leading: 20, bottom: 9, trailing: 20)

    var body: some View {
        List {
            if viewModel.trips.isEmpty {
                if viewModel.errorKey == nil {
                    emptyState
                        .listRowInsets(rowInsets)
                        .plainRow()
                }
            } else {
                TotalsCard(
                    spent: viewModel.totalSpent,
                    saved: viewModel.totalSaved,
                    spentIdentifier: "history.total",
                    savedIdentifier: AccessibilityID.historySaved,
                    showsSavedWhenZero: false
                )
                .listRowInsets(rowInsets)
                .plainRow()
                ForEach(Array(viewModel.trips.enumerated()), id: \.element.id) { index, trip in
                    Button {
                        viewModel.select(trip)
                    } label: {
                        HistoryRow(trip: trip)
                    }
                    .buttonStyle(.plain)
                    .reveal(min(index, 7))
                    .accessibilityIdentifier(AccessibilityID.historyRow(index))
                    .listRowInsets(rowInsets)
                    .plainRow()
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            viewModel.delete(trip)
                        } label: {
                            Label(L10n.historySwipeDelete.localized, systemImage: "trash")
                        }
                        .tint(Palette.coral.color)
                        .accessibilityIdentifier(AccessibilityID.historySwipeDelete)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(SectionBackground())
        .animation(reduceMotion ? nil : Motion.list, value: viewModel.trips.count)
        .onAppear { viewModel.load() }
        .navigationTitle(L10n.historyTitle.key)
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.visible, for: .navigationBar)
        .alert(
            Text(L10n.errorTitle),
            isPresented: Binding(
                get: { viewModel.errorKey != nil },
                set: { isPresented in
                    if !isPresented {
                        Task { @MainActor in viewModel.errorKey = nil }
                    }
                }
            ),
            presenting: viewModel.errorKey,
            actions: { _ in
                Button {
                    viewModel.errorKey = nil
                    viewModel.load()
                } label: {
                    Text(L10n.errorRetry)
                }
                Button { } label: { Text(L10n.errorOK) }
            },
            message: { key in
                Text(key)
            }
        )
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.largeTitle)
                .foregroundStyle(Palette.accent.color)
                .accessibilityHidden(true)
            Text(L10n.historyEmptyTitle)
                .font(Typography.title)
                .foregroundStyle(Palette.textPrimary.color)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(AccessibilityID.historyEmpty)
            Text(L10n.historyEmptyMessage)
                .font(Typography.body)
                .foregroundStyle(Palette.textSecondary.color)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: { onRequestRide?() }) {
                Text(L10n.rideRequestCar)
            }
            .buttonStyle(.flat(.primary))
            .accessibilityIdentifier("history.request_ride")
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(32)
        .flatTile(cornerRadius: Radius.card)
    }
}

struct TripDetailView: View {
    let trip: TripSummary
    let onDelete: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                TripSummaryContent(summary: trip)
                Button(action: onDelete) {
                    Text(L10n.historyDelete)
                }
                .buttonStyle(.flat(.alert))
                .accessibilityIdentifier(AccessibilityID.historyDelete)
            }
            .padding(20)
        }
        .background(SectionBackground())
        .navigationTitle(L10n.historyTripDetails.key)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}
