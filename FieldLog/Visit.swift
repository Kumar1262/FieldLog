import Foundation
import SwiftData

enum Outcome: String, Codable, CaseIterable {
    case order = "Order placed"
    case followUp = "Follow up"
    case noOrder = "No order"
    case closed = "Shop closed"
}

@Model
final class Visit {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var shop: String
    private(set) var outcome: Outcome
    private(set) var note: String
    private(set) var created: Date
    @Attribute(.externalStorage) private(set) var photo: Data?

    var syncedAt: Date?
    var failures = 0
    var retryAt: Date?

    init(shop: String, outcome: Outcome, note: String, photo: Data? = nil, created: Date = .now) {
        id = UUID()
        self.shop = shop
        self.outcome = outcome
        self.note = note
        self.photo = photo
        self.created = created
    }

    func recordFailure(at now: Date) {
        failures += 1
        let delay = min(300, 5 * pow(2.0, Double(min(failures - 1, 6))))
        retryAt = now.addingTimeInterval(delay)
    }

    func acknowledge(at now: Date) {
        syncedAt = now
        failures = 0
        retryAt = nil
    }
}

struct VisitPayload: Sendable, Codable {
    let id: UUID
    let shop: String
    let outcome: Outcome
    let note: String
    let created: Date
    let photo: Data?

    init(_ visit: Visit) {
        id = visit.id
        shop = visit.shop
        outcome = visit.outcome
        note = visit.note
        created = visit.created
        photo = visit.photo
    }
}
