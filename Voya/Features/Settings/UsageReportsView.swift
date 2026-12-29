import SwiftUI
import Charts

struct UsageReportsView: View {
    let report: UsageReport

    @ScaledMetric(relativeTo: .body) private var scaledChartHeight: CGFloat = 180

    private var chartHeight: CGFloat {
        min(scaledChartHeight, 260)
    }

    private var maxTrips: Int {
        max(report.monthly.map(\.trips).max() ?? 0, 1)
    }

    private var step: Int {
        max(1, Int((Double(maxTrips) / 4).rounded(.up)))
    }

    private func color(for category: VehicleCategory) -> Color {
        switch category {
        case .comfort: return Palette.accent.color
        case .aurora: return Palette.mint.color
        }
    }

    var body: some View {
        if report.isEmpty {
            Text(L10n.settingsNoTrips)
                .font(Typography.body)
                .foregroundStyle(Palette.textSecondary.color)
                .accessibilityIdentifier("settings.no_trips")
        } else {
            VStack(alignment: .leading, spacing: 24) {
                monthlyChart
                shareChart
            }
        }
    }

    private var monthlyChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.settingsMonthlyTrips)
                .font(Typography.caption)
                .foregroundStyle(Palette.textSecondary.color)
            Chart(report.monthly) { item in
                BarMark(
                    x: .value(L10n.reportsChartMonth.localized, item.month, unit: .month),
                    y: .value(L10n.reportsChartTrips.localized, item.trips)
                )
                .foregroundStyle(Palette.accent.color)
                .cornerRadius(4)
                .annotation(position: .top, alignment: .center) {
                    Text(verbatim: "\(item.trips)")
                        .font(Typography.caption)
                        .foregroundStyle(Palette.textSecondary.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .chartXAxis {
                AxisMarks(values: report.monthly.map(\.month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated), centered: true)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .stride(by: Double(step)))
            }
            .chartYScale(domain: 0...(maxTrips + 1))
            .frame(height: chartHeight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: monthlySummary))
            .accessibilityIdentifier(AccessibilityID.settingsMonthlyChart)
        }
    }

    private var monthlySummary: String {
        report.monthly
            .map { "\($0.month.formatted(.dateTime.month(.abbreviated))): \($0.trips)" }
            .joined(separator: ", ")
    }

    private var shareChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.settingsCategoryShare)
                .font(Typography.caption)
                .foregroundStyle(Palette.textSecondary.color)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 24) {
                    shareDonut
                    shareLegend
                    Spacer(minLength: 0)
                }
                VStack(alignment: .center, spacing: 16) {
                    shareDonut
                    shareLegend
                }
            }
        }
    }

    private var shareDonut: some View {
        Chart(report.shares.filter { $0.trips > 0 }) { share in
            SectorMark(
                angle: .value(L10n.reportsChartTrips.localized, share.trips),
                innerRadius: .ratio(0.62),
                angularInset: 2
            )
            .cornerRadius(4)
            .foregroundStyle(color(for: share.category))
        }
        .chartLegend(.hidden)
        .chartBackground { _ in
            VStack(spacing: 0) {
                Text(verbatim: String(report.totalTrips))
                    .font(Typography.headline)
                    .foregroundStyle(Palette.textPrimary.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(report.totalTrips == 1 ? L10n.settingsTripsUnitOne : L10n.settingsTripsUnit)
                    .font(Typography.caption)
                    .foregroundStyle(Palette.textSecondary.color)
            }
        }
        .frame(width: 150, height: 150)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: shareSummary))
        .accessibilityIdentifier(AccessibilityID.settingsShareChart)
    }

    private var shareLegend: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(report.shares) { share in
                HStack(spacing: 8) {
                    Circle()
                        .fill(color(for: share.category))
                        .frame(width: 12, height: 12)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: share.category.title)
                            .font(Typography.caption)
                            .foregroundStyle(Palette.textSecondary.color)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(verbatim: Formatters.percent(share.percent))
                            .font(Typography.headline)
                            .foregroundStyle(Palette.textPrimary.color)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .accessibilityIdentifier(AccessibilityID.settingsShare(share.category))
                    }
                }
            }
        }
    }

    private var shareSummary: String {
        report.shares
            .map { "\($0.category.title): \(Formatters.percent($0.percent))" }
            .joined(separator: ", ")
    }
}
