import Foundation
import SwiftData

@Model
final class FoldEvent {
    var id: UUID
    var typeRaw: String
    var timestamp: Date

    var type: FoldEventType {
        get { FoldEventType(rawValue: typeRaw) ?? .deviceUnlock }
        set { typeRaw = newValue.rawValue }
    }

    init(id: UUID = UUID(), type: FoldEventType, timestamp: Date = .now) {
        self.id = id
        self.typeRaw = type.rawValue
        self.timestamp = timestamp
    }
}

struct FoldEventRecord: Codable, Hashable, Identifiable, Sendable {
    var id: UUID
    var type: FoldEventType
    var timestamp: Date

    init(id: UUID = UUID(), type: FoldEventType, timestamp: Date) {
        self.id = id
        self.type = type
        self.timestamp = timestamp
    }

    init(_ event: FoldEvent) {
        self.id = event.id
        self.type = event.type
        self.timestamp = event.timestamp
    }
}
