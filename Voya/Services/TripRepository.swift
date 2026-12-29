import Foundation
import SwiftData

@MainActor
protocol TripRepository {
    func save(_ summary: TripSummary) throws
    func fetchAll() throws -> [TripSummary]
    func delete(id: UUID) throws
    func deleteAll() throws
    func updateFeedback(id: UUID, liked: Bool) throws
}

extension TripSummary {
    static func mostRecentFirst(_ lhs: TripSummary, _ rhs: TripSummary) -> Bool {
        if lhs.endedAt != rhs.endedAt { return lhs.endedAt > rhs.endedAt }
        if lhs.startedAt != rhs.startedAt { return lhs.startedAt > rhs.startedAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}

@MainActor
final class SwiftDataTripRepository: TripRepository {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func save(_ summary: TripSummary) throws {
        do {
            let id = summary.id
            let predicate = #Predicate<TripRecord> { $0.id == id }
            let existing = try context.fetch(FetchDescriptor<TripRecord>(predicate: predicate))
            if let record = existing.first {
                record.apply(summary)
                for duplicate in existing.dropFirst() {
                    context.delete(duplicate)
                }
            } else {
                context.insert(TripRecord(summary: summary))
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func fetchAll() throws -> [TripSummary] {
        let descriptor = FetchDescriptor<TripRecord>(
            sortBy: [
                SortDescriptor(\TripRecord.endedAt, order: .reverse),
                SortDescriptor(\TripRecord.startedAt, order: .reverse)
            ]
        )
        return try context.fetch(descriptor).map { $0.summary }.sorted(by: TripSummary.mostRecentFirst)
    }

    func delete(id: UUID) throws {
        do {
            let predicate = #Predicate<TripRecord> { $0.id == id }
            let records = try context.fetch(FetchDescriptor<TripRecord>(predicate: predicate))
            for record in records {
                context.delete(record)
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func deleteAll() throws {
        do {
            let records = try context.fetch(FetchDescriptor<TripRecord>())
            for record in records {
                context.delete(record)
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func updateFeedback(id: UUID, liked: Bool) throws {
        do {
            let predicate = #Predicate<TripRecord> { $0.id == id }
            let records = try context.fetch(FetchDescriptor<TripRecord>(predicate: predicate))
            for record in records {
                record.liked = liked
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

enum PersistenceController {
    static func makeContainer(inMemory: Bool) throws -> ModelContainer {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: TripRecord.self, configurations: configuration)
        } catch {
            guard !inMemory else { throw error }
            quarantineStore(at: configuration.url)
            do {
                return try ModelContainer(for: TripRecord.self, configurations: configuration)
            } catch {
                let fallback = ModelConfiguration(isStoredInMemoryOnly: true)
                return try ModelContainer(for: TripRecord.self, configurations: fallback)
            }
        }
    }

    static func storeFileURLs(for storeURL: URL) -> [URL] {
        [storeURL] + ["-wal", "-shm"].map { URL(fileURLWithPath: storeURL.path + $0) }
    }

    @discardableResult
    static func quarantineStore(
        at storeURL: URL,
        fileManager: FileManager = .default,
        timestamp: TimeInterval = Date().timeIntervalSince1970
    ) -> Int {
        var moved = 0
        let suffix = ".corrupt-\(Int(timestamp.cappedNonNegative(9_000_000_000_000_000)))"
        for url in storeFileURLs(for: storeURL) where fileManager.fileExists(atPath: url.path) {
            let destination = URL(fileURLWithPath: url.path + suffix)
            try? fileManager.removeItem(at: destination)
            if (try? fileManager.moveItem(at: url, to: destination)) != nil {
                moved += 1
            }
        }
        return moved
    }
}

@MainActor
final class MemoryTripRepository: TripRepository {
    private(set) var saved: [TripSummary] = []

    func save(_ summary: TripSummary) throws {
        let clean = summary.sanitized
        saved.removeAll { $0.id == clean.id }
        saved.append(clean)
    }

    func fetchAll() throws -> [TripSummary] {
        saved.sorted(by: TripSummary.mostRecentFirst)
    }

    func delete(id: UUID) throws {
        saved.removeAll { $0.id == id }
    }

    func deleteAll() throws {
        saved.removeAll()
    }

    func updateFeedback(id: UUID, liked: Bool) throws {
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
        saved[index].liked = liked
    }
}
