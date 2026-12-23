import Foundation
import Testing
@testable import FoldTracker

struct EventExportTests {
    @Test func jsonContainsTypeAndTimestamp() throws {
        let stamp = Date(timeIntervalSince1970: 1_800_000_000)
        let records = [
            FoldEventRecord(id: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!, type: .hingeOpen, timestamp: stamp)
        ]
        let data = try EventExport.jsonData(from: records)
        let json = String(decoding: data, as: UTF8.self)
        #expect(json.contains("hingeOpen"))
        #expect(json.contains("AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE"))
    }

    @Test func csvHasHeaderAndRow() {
        let stamp = Date(timeIntervalSince1970: 1_800_000_000)
        let id = UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!
        let records = [
            FoldEventRecord(id: id, type: .deviceUnlock, timestamp: stamp)
        ]
        let csv = String(decoding: EventExport.csvData(from: records), as: UTF8.self)
        let lines = csv.split(separator: "\n")
        #expect(lines.first == "id,type,timestamp")
        #expect(lines.count == 2)
        #expect(csv.contains("deviceUnlock"))
        #expect(csv.contains(id.uuidString))
    }
}
