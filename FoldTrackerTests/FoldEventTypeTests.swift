import Testing
import UIKit
@testable import FoldTracker

struct FoldEventTypeTests {
    @Test(arguments: [
        (FoldEventType.hingeOpen, "Hinge Open", "Open", "iphone.duo.open.landscape", "rectangle.split.2x1"),
        (.hingeClose, "Hinge Close", "Close", "iphone.duo", "iphone"),
        (.deviceUnlock, "Unlock", "Unlock", "lock.open.fill", "lock.open.fill")
    ])
    func eventLabelsAndSymbols(
        type: FoldEventType, title: String, shortTitle: String, duo: String, fallback: String
    ) {
        #expect(type.title == title)
        #expect(type.shortTitle == shortTitle)
        #expect(type.symbolName(supportsDuo: true) == duo)
        #expect(type.symbolName(supportsDuo: false) == fallback)
        if #available(iOS 27.2, *) {
            #expect(type.symbolName == duo)
        } else {
            #expect(type.symbolName == fallback)
        }
        #expect(UIImage(systemName: type.symbolName) != nil)
        #expect(UIImage(systemName: fallback) != nil)
    }

    @Test(arguments: [12, 17, 32])
    func hingeSilhouettesDifferWithoutColor(pointSize: Int) throws {
        let configuration = UIImage.SymbolConfiguration(pointSize: CGFloat(pointSize), weight: .semibold)
        let open = try #require(UIImage(
            systemName: FoldEventType.hingeOpen.symbolName, withConfiguration: configuration
        ))
        let close = try #require(UIImage(
            systemName: FoldEventType.hingeClose.symbolName, withConfiguration: configuration
        ))
        #expect(open.size.width > open.size.height)
        #expect(close.size.height > close.size.width)
    }
}
