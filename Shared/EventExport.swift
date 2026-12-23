import Foundation

enum EventExport {
    static func jsonData(from records: [FoldEventRecord]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let payload = records
            .sorted { $0.timestamp < $1.timestamp }
            .map { ExportRow(id: $0.id.uuidString, type: $0.type.rawValue, timestamp: $0.timestamp) }
        return try encoder.encode(payload)
    }

    static func csvData(from records: [FoldEventRecord]) -> Data {
        var lines = ["id,type,timestamp"]
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        for record in records.sorted(by: { $0.timestamp < $1.timestamp }) {
            let timestamp = formatter.string(from: record.timestamp)
            lines.append("\(record.id.uuidString),\(record.type.rawValue),\(timestamp)")
        }
        return Data(lines.joined(separator: "\n").appending("\n").utf8)
    }

    static func fileName(extension ext: String, now: Date = .now) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return "FoldTracker-\(formatter.string(from: now)).\(ext)"
    }

    private struct ExportRow: Codable {
        var id: String
        var type: String
        var timestamp: Date
    }
}
