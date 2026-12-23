import Foundation
import SwiftUI

enum FoldEventType: String, Codable, CaseIterable, Identifiable, Sendable {
    case hingeOpen
    case hingeClose
    case deviceUnlock

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hingeOpen: "Hinge Open"
        case .hingeClose: "Hinge Close"
        case .deviceUnlock: "Unlock"
        }
    }

    var shortTitle: String {
        switch self {
        case .hingeOpen: "Open"
        case .hingeClose: "Close"
        case .deviceUnlock: "Unlock"
        }
    }

    var symbolName: String {
        switch self {
        case .hingeOpen: "laptopcomputer.and.iphone"
        case .hingeClose: "iphone"
        case .deviceUnlock: "lock.open.fill"
        }
    }

    var tint: Color {
        switch self {
        case .hingeOpen: Color(red: 0.18, green: 0.52, blue: 0.78)
        case .hingeClose: Color(red: 0.42, green: 0.34, blue: 0.72)
        case .deviceUnlock: Color(red: 0.16, green: 0.62, blue: 0.48)
        }
    }
}
