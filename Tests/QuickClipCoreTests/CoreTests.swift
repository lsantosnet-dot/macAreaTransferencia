import Foundation
import XCTest
@testable import QuickClipCore

final class CoreTests: XCTestCase {
    private func item(_ text: String, pinned: Bool = false) -> ClipItem {
        ClipItem(kind: .text, text: text, isPinned: pinned)
    }

    func testIgnoresOnlyConsecutiveDuplicates() {
        var history = ClipHistory()
        XCTAssertTrue(history.add(item("a")))
        XCTAssertFalse(history.add(item("a")))
        XCTAssertTrue(history.add(item("b")))
        XCTAssertTrue(history.add(item("a")))
        XCTAssertEqual(history.items.map(\.text), ["a", "b", "a"])
    }

    func testLimitAndClearKeepPinnedItems() {
        var history = ClipHistory(limit: 2)
        history.add(item("fixo", pinned: true))
        ["1", "2", "3"].forEach { history.add(item($0)) }
        XCTAssertEqual(history.items.map(\.text), ["3", "2", "fixo"])
        history.clear()
        XCTAssertEqual(history.items.map(\.text), ["fixo"])
    }

    func testSearchIgnoresAccentsAndShowsPinnedFirst() {
        var history = ClipHistory()
        history.add(item("Reunião", pinned: true))
        history.add(item("reuniao 2"))
        history.add(item("outro"))
        XCTAssertEqual(history.search("REUNIAO").map(\.text), ["Reunião", "reuniao 2"])
    }

    func testURLDetection() {
        XCTAssertEqual(ClipItem.kind(forText: "https://swift.org/docs"), .url)
        XCTAssertEqual(ClipItem.kind(forText: "mailto:a@b.com"), .url)
        XCTAssertEqual(ClipItem.kind(forText: "veja https://swift.org"), .text)
        XCTAssertEqual(ClipItem.kind(forText: "nota: comprar"), .text)
    }

    func testStoreRoundTripAndOrphanCleanup() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = HistoryStore(directory: directory)
        let blob = try store.writeBlob(Data([1, 2, 3]), fileExtension: "png")
        let saved = ClipItem(kind: .image, text: "Imagem", imageFile: blob)

        try store.save([saved])
        XCTAssertEqual(store.load(), [saved])
        XCTAssertEqual(store.blob(blob), Data([1, 2, 3]))

        try store.save([])
        XCTAssertNil(store.blob(blob))
    }

    func testShortcutDisplay() {
        XCTAssertEqual(Shortcut.standard.display, "⌃⌘V")
        XCTAssertFalse(Shortcut(keyCode: 9, modifiers: Shortcut.shift, keyLabel: "V").isValid)
    }
}
