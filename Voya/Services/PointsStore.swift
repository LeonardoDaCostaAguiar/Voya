import Foundation

protocol PointsStoring: AnyObject {
    var balance: Int { get }
    func add(_ points: Int)
}

final class UserDefaultsPointsStore: PointsStoring {
    static let key = "voya.points.balance"

    private let defaults: UserDefaults
    private let lock = NSLock()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var balance: Int {
        lock.lock()
        defer { lock.unlock() }
        return max(defaults.integer(forKey: Self.key), 0)
    }

    func add(_ points: Int) {
        guard points > 0 else { return }
        lock.lock()
        defer { lock.unlock() }
        let current = max(defaults.integer(forKey: Self.key), 0)
        let (sum, overflow) = current.addingReportingOverflow(points)
        defaults.set(overflow ? Int.max : sum, forKey: Self.key)
    }
}

final class InMemoryPointsStore: PointsStoring {
    private let lock = NSLock()
    private var storedBalance: Int

    var balance: Int {
        lock.lock()
        defer { lock.unlock() }
        return storedBalance
    }

    init(balance: Int = 0) {
        self.storedBalance = max(balance, 0)
    }

    func add(_ points: Int) {
        guard points > 0 else { return }
        lock.lock()
        defer { lock.unlock() }
        let (sum, overflow) = storedBalance.addingReportingOverflow(points)
        storedBalance = overflow ? Int.max : sum
    }
}
