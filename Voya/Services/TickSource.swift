import Foundation

protocol TickSource {
    func ticks(every seconds: Double) -> AsyncStream<Void>
}

struct ClockTickSource: TickSource {
    let speedUp: Double

    init(speedUp: Double = 1) {
        self.speedUp = speedUp.isFinite ? max(speedUp, 0.001) : 1
    }

    func ticks(every seconds: Double) -> AsyncStream<Void> {
        let interval = seconds.isFinite ? min(max(seconds / speedUp, 0.0001), 3600) : 0.0001
        let nanoseconds = UInt64(interval * 1_000_000_000)
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: nanoseconds)
                    if Task.isCancelled { break }
                    continuation.yield()
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }
}

final class ContinuationResumeBox<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Value, Error>?
    private var result: Result<Value, Error>?

    func install(_ continuation: CheckedContinuation<Value, Error>) {
        lock.lock()
        if let result {
            lock.unlock()
            continuation.resume(with: result)
            return
        }
        self.continuation = continuation
        lock.unlock()
    }

    func resume(with result: Result<Value, Error>) {
        lock.lock()
        guard self.result == nil else {
            lock.unlock()
            return
        }
        self.result = result
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(with: result)
    }
}

enum AsyncTimeout {
    static func run<Value>(
        nanoseconds: UInt64,
        operation: @escaping () async throws -> Value
    ) async throws -> Value {
        let box = ContinuationResumeBox<Value>()
        let work = Task {
            do {
                box.resume(with: .success(try await operation()))
            } catch {
                box.resume(with: .failure(error))
            }
        }
        let timer = Task {
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled else { return }
            work.cancel()
            box.resume(with: .failure(VoyaError.network))
        }
        defer { timer.cancel() }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                box.install(continuation)
            }
        } onCancel: {
            work.cancel()
            timer.cancel()
            box.resume(with: .failure(CancellationError()))
        }
    }
}
