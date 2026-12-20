import Foundation
import Network
import Observation
import SwiftData

protocol VisitEndpoint: Sendable {
    func send(_ payload: VisitPayload) async throws
}

// Replaying the same UUID replaces the same file, even after a restart.
actor LocalEndpoint: VisitEndpoint {
    let directory: URL
    init(directory: URL) { self.directory = directory }

    func send(_ payload: VisitPayload) async throws {
        try await Task.sleep(for: .milliseconds(850))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent(payload.id.uuidString + ".json")
        try JSONEncoder().encode(payload).write(to: destination, options: .atomic)
    }
}

@MainActor @Observable
final class VisitStore {
    let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private let endpoint: any VisitEndpoint
    private let monitor = NWPathMonitor()
    private var reachable = false
    private var worker: Task<Void, Never>?
    private var timer: Task<Void, Never>?
    private(set) var sending: UUID?
    var storageError = false
    var simulateOffline = false {
        didSet { connectionChanged() }
    }
    var failNext = false
    var online: Bool { reachable && !simulateOffline }

    init(container: ModelContainer, endpoint: any VisitEndpoint) {
        self.container = container
        self.endpoint = endpoint
        context.autosaveEnabled = false
    }

    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            let available = path.status == .satisfied
            Task { @MainActor in self?.setReachable(available) }
        }
        monitor.start(queue: DispatchQueue(label: "FieldLog.path"))
    }

    func setReachable(_ available: Bool) {
        guard reachable != available else { return }
        reachable = available
        connectionChanged()
    }

    private func connectionChanged() {
        if online {
            sync()
        } else {
            worker?.cancel()
            timer?.cancel()
        }
    }

    func save(_ visit: Visit) throws {
        context.insert(visit)
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        sync()
    }

    // Only one upload may be in flight. Re-query after each await so a new
    // save during an upload joins the queue without starting a second worker.
    func sync() {
        guard online, worker == nil else { return }
        timer?.cancel()
        worker = Task {
            defer {
                worker = nil
                if Task.isCancelled && online { sync() }
            }
            do {
                while online && !Task.isCancelled {
                    let now = Date.now
                    if let visit = try nextDue(at: now) {
                        try await upload(visit)
                    } else {
                        try scheduleRetry()
                        return
                    }
                }
            } catch {
                storageError = true
            }
        }
    }

    func nextDue(at now: Date) throws -> Visit? {
        let past = Date.distantPast
        var request = FetchDescriptor<Visit>(
            predicate: #Predicate { $0.syncedAt == nil && ($0.retryAt ?? past) <= now },
            sortBy: [SortDescriptor(\.created)]
        )
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    private func scheduleRetry() throws {
        var request = FetchDescriptor<Visit>(
            predicate: #Predicate { $0.syncedAt == nil && $0.retryAt != nil },
            sortBy: [SortDescriptor(\.retryAt)]
        )
        request.fetchLimit = 1
        guard let deadline = try context.fetch(request).first?.retryAt else { return }
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
            if !Task.isCancelled { self?.sync() }
        }
    }

    func upload(_ visit: Visit) async throws {
        sending = visit.id
        defer { sending = nil }
        do {
            if failNext {
                failNext = false
                throw URLError(.timedOut)
            }
            try await endpoint.send(VisitPayload(visit))
            visit.acknowledge(at: .now)
        } catch is CancellationError where Task.isCancelled {
            return
        } catch {
            visit.recordFailure(at: .now)
        }
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
