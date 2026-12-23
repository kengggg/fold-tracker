import Foundation
import SwiftData

enum Persistence {
    static let schema = Schema([FoldEvent.self])

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(
                AppGroup.storeName,
                schema: schema,
                isStoredInMemoryOnly: true,
                groupContainer: .none,
                cloudKitDatabase: .none
            )
        } else if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroup.identifier) != nil {
            configuration = ModelConfiguration(
                AppGroup.storeName,
                schema: schema,
                isStoredInMemoryOnly: false,
                groupContainer: .identifier(AppGroup.identifier),
                cloudKitDatabase: .none
            )
        } else {
            configuration = ModelConfiguration(
                AppGroup.storeName,
                schema: schema,
                isStoredInMemoryOnly: false,
                groupContainer: .none,
                cloudKitDatabase: .none
            )
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    static func makeContext(inMemory: Bool = false) throws -> ModelContext {
        ModelContext(try makeContainer(inMemory: inMemory))
    }
}
