import ActivityKit
import Foundation

struct TripActivityUpdate: Equatable {
    var attributes: TripActivityAttributes
    var state: TripActivityAttributes.ContentState
}

extension TripActivityAttributes: Equatable {
    static func == (lhs: TripActivityAttributes, rhs: TripActivityAttributes) -> Bool {
        lhs.categoryTitle == rhs.categoryTitle && lhs.arrivalLabel == rhs.arrivalLabel && lhs.topCarImageName == rhs.topCarImageName
    }
}

@MainActor
protocol TripLiveActivityManaging: AnyObject {
    func present(_ update: TripActivityUpdate?)
}

@MainActor
final class NoopTripLiveActivity: TripLiveActivityManaging {
    func present(_ update: TripActivityUpdate?) {}
}

struct TripActivityUpdateGate {
    let minimumInterval: TimeInterval
    private(set) var lastPushDate: Date?
    private(set) var lastPhase: TripActivityPhase?

    mutating func waitTime(for phase: TripActivityPhase, at date: Date) -> TimeInterval? {
        guard let lastPushDate, lastPhase == phase else {
            recordPush(phase: phase, at: date)
            return nil
        }
        let elapsed = date.timeIntervalSince(lastPushDate)
        guard elapsed < minimumInterval else {
            recordPush(phase: phase, at: date)
            return nil
        }
        return minimumInterval - elapsed
    }

    mutating func recordPush(phase: TripActivityPhase, at date: Date) {
        lastPushDate = date
        lastPhase = phase
    }

    mutating func reset() {
        lastPushDate = nil
        lastPhase = nil
    }
}

@MainActor
final class ActivityKitTripLiveActivity: TripLiveActivityManaging {
    nonisolated static let staleInterval: TimeInterval = 90
    nonisolated static let minimumUpdateInterval: TimeInterval = 0.5

    private var activity: Activity<TripActivityAttributes>?
    private var gate = TripActivityUpdateGate(minimumInterval: minimumUpdateInterval)
    private var pendingUpdate: TripActivityUpdate?
    private var flushTask: Task<Void, Never>?
    private var operationTask: Task<Void, Never>?
    private var isSuppressedAfterDismissal = false
    private let now: () -> Date

    init(now: @escaping () -> Date = Date.init) {
        self.now = now
        let leftovers = Activity<TripActivityAttributes>.activities
        operationTask = Task {
            for leftover in leftovers {
                await leftover.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    private func enqueue(_ operation: @escaping @MainActor () async -> Void) {
        let previous = operationTask
        operationTask = Task { @MainActor in
            await previous?.value
            await operation()
        }
    }

    func present(_ update: TripActivityUpdate?) {
        guard let update else {
            cancelPending()
            gate.reset()
            isSuppressedAfterDismissal = false
            finish(with: nil, policy: .immediate)
            return
        }
        if update.state.phase == .completed {
            cancelPending()
            gate.reset()
            isSuppressedAfterDismissal = false
            finish(with: nil, policy: .immediate)
            return
        }
        if let wait = gate.waitTime(for: update.state.phase, at: now()) {
            pendingUpdate = update
            scheduleFlush(after: wait)
            return
        }
        cancelPending()
        push(update)
    }

    private func scheduleFlush(after wait: TimeInterval) {
        guard flushTask == nil else { return }
        flushTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            guard let self, !Task.isCancelled, let pending = self.pendingUpdate else { return }
            self.pendingUpdate = nil
            self.flushTask = nil
            self.gate.recordPush(phase: pending.state.phase, at: self.now())
            self.push(pending)
        }
    }

    private func cancelPending() {
        flushTask?.cancel()
        flushTask = nil
        pendingUpdate = nil
    }

    private func push(_ update: TripActivityUpdate) {
        let content = ActivityContent(state: update.state, staleDate: now().addingTimeInterval(Self.staleInterval))
        if let activity {
            if activity.activityState == .dismissed || activity.activityState == .ended {
                self.activity = nil
                isSuppressedAfterDismissal = true
                return
            }
            enqueue {
                await activity.update(content)
            }
            return
        }
        guard !isSuppressedAfterDismissal, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        activity = try? Activity.request(attributes: update.attributes, content: content)
    }

    private func finish(with content: ActivityContent<TripActivityAttributes.ContentState>?, policy: ActivityUIDismissalPolicy) {
        guard let current = activity else { return }
        activity = nil
        enqueue {
            await current.end(content, dismissalPolicy: policy)
        }
    }
}
