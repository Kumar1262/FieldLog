import Foundation
import SwiftData
import Testing
import UIKit
@testable import FieldLog

private actor FlakyEndpoint: VisitEndpoint {
    private(set) var requests: [UUID] = []

    func send(_ payload: VisitPayload) throws {
        requests.append(payload.id)
        if requests.count == 1 { throw URLError(.timedOut) }
    }
}

@MainActor
struct SyncTests {
    @Test func failureSurvivesRestartAndDoesNotBlockAnotherVisit() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let config = ModelConfiguration(url: root.appending(path: "test.store"), cloudKitDatabase: .none)
        let endpoint = FlakyEndpoint()
        let id: UUID
        do {
            let db = try ModelContainer(for: Visit.self, configurations: config)
            let store = VisitStore(container: db, endpoint: endpoint)
            let visit = Visit(shop: "Elm Market", outcome: .order, note: "Six boxes",
                              photo: Data([1, 2]), created: .now.addingTimeInterval(-86400))
            id = visit.id
            try store.save(visit)
            try await store.upload(visit)
            #expect(visit.syncedAt == nil)
        }

        let db = try ModelContainer(for: Visit.self, configurations: config)
        let store = VisitStore(container: db, endpoint: endpoint)
        let reopened = try #require(db.mainContext.fetch(FetchDescriptor<Visit>()).first)
        #expect(reopened.id == id)
        #expect(reopened.failures == 1)
        #expect(reopened.photo == Data([1, 2]))
        let deadline = try #require(reopened.retryAt)
        let before = deadline.addingTimeInterval(-1)
        #expect(try store.nextDue(at: before) == nil)

        let next = Visit(shop: "Oak Bakery", outcome: .closed, note: "")
        try store.save(next)
        #expect(try store.nextDue(at: before)?.id == next.id)
        try await store.upload(next)
        let retry = try #require(try store.nextDue(at: deadline))
        try await store.upload(retry)
        #expect(retry.syncedAt != nil)
        #expect(retry.retryAt == nil)
        #expect(retry.failures == 0)
        #expect(try store.nextDue(at: .distantFuture) == nil)
        #expect(await endpoint.requests == [id, next.id, id])
    }

    @Test func reconnectStartsOneWorkerAndAutomaticallyRetries() async throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let db = try ModelContainer(for: Visit.self, configurations: config)
        let endpoint = FlakyEndpoint()
        let store = VisitStore(container: db, endpoint: endpoint)
        let visit = Visit(shop: "Oak", outcome: .order, note: "")
        try store.save(visit)
        #expect(await endpoint.requests.isEmpty)

        store.setReachable(true)
        store.sync()
        store.sync()
        let timeout = ContinuousClock.now + .seconds(12)
        while visit.syncedAt == nil && ContinuousClock.now < timeout {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(visit.syncedAt != nil)
        #expect(await endpoint.requests == [visit.id, visit.id])
    }

    @Test func backoffDoublesAndCapsAtFiveMinutes() {
        let visit = Visit(shop: "Market", outcome: .followUp, note: "")
        let now = Date.now
        for delay: Double in [5, 10, 20, 40, 80, 160, 300, 300] {
            visit.recordFailure(at: now)
            #expect(visit.retryAt == now.addingTimeInterval(delay))
        }
    }

    @Test func duplicateDeliveryUsesOneFile() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let endpoint = LocalEndpoint(directory: root)
        let visit = Visit(shop: "Oak", outcome: .noOrder, note: "Back Tuesday")
        let payload = VisitPayload(visit)
        try await endpoint.send(payload)
        try await endpoint.send(payload)
        let files = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
        #expect(files.count == 1)
        let file = try #require(files.first)
        let saved = try JSONDecoder().decode(VisitPayload.self, from: Data(contentsOf: file))
        #expect(saved.id == visit.id)
        #expect(saved.note == visit.note)
    }
}

@MainActor
struct ShopPhotoTests {
    @Test func photoIsResizedAndDecodable() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: 1800, height: 2400)
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.systemGreen.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        let data = await ShopPhotoPicker.jpeg(from: image)
        let jpeg = try #require(data)
        let decoded = try #require(UIImage(data: jpeg))
        #expect(decoded.size == CGSize(width: 900, height: 1200))
    }
}
