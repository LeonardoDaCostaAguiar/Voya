import Foundation

struct MonthlyUsage: Identifiable, Equatable {
    let month: Date
    let trips: Int

    var id: Date { month }
}

struct CategoryShare: Identifiable, Equatable {
    let category: VehicleCategory
    let trips: Int
    let percent: Double

    var id: VehicleCategory { category }
}

struct UsageReport: Equatable {
    let monthly: [MonthlyUsage]
    let shares: [CategoryShare]
    let totalTrips: Int
    let totalSpent: Double
    let totalSaved: Double

    var isEmpty: Bool {
        totalTrips == 0
    }

    static func make(
        from trips: [TripSummary],
        now: Date = Date(),
        calendar: Calendar = .current,
        months: Int = 6
    ) -> UsageReport {
        let rides = trips.filter { $0.status != .canceled }
        let safeNow = now.timeIntervalSince1970.isFinite ? now : Date(timeIntervalSince1970: 0)
        let currentMonth = calendar.dateInterval(of: .month, for: safeNow)?.start ?? safeNow
        let starts: [Date] = (0..<min(max(months, 0), 60)).reversed().compactMap {
            calendar.date(byAdding: .month, value: -$0, to: currentMonth)
        }
        let monthly = starts.map { start -> MonthlyUsage in
            let count = rides.filter { calendar.isDate($0.startedAt, equalTo: start, toGranularity: .month) }.count
            return MonthlyUsage(month: start, trips: count)
        }
        let total = rides.count
        let shares = VehicleCategory.allCases.map { category -> CategoryShare in
            let count = rides.filter { $0.category == category }.count
            let percent = total == 0 ? 0 : Double(count) / Double(total) * 100
            return CategoryShare(category: category, trips: count, percent: percent)
        }
        return UsageReport(
            monthly: monthly,
            shares: shares,
            totalTrips: total,
            totalSpent: trips.reduce(0) { min($0 + $1.price.moneySanitized, 1_000_000_000) },
            totalSaved: trips.reduce(0) { min($0 + $1.savedAmount.moneySanitized, 1_000_000_000) }
        )
    }
}
