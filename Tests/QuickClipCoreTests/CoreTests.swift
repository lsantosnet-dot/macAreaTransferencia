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

    func testFilterByKind() {
        var history = ClipHistory()
        history.add(item("texto"))
        history.add(ClipItem(kind: .url, text: "https://swift.org"))
        XCTAssertEqual(history.search("", kind: .url).map(\.text), ["https://swift.org"])
        XCTAssertEqual(history.search("swift", kind: .text), [])
    }

    func testEditUpdatesKindAndDropsFormatting() {
        var history = ClipHistory()
        history.add(ClipItem(kind: .text, text: "antigo", rtfFile: "a.rtf"))
        let id = history.items[0].id
        history.edit(id, text: "   ")
        XCTAssertEqual(history.items[0].text, "antigo")
        history.edit(id, text: "https://swift.org")
        XCTAssertEqual(history.items[0].kind, .url)
        XCTAssertNil(history.items[0].rtfFile)
        XCTAssertFalse(history.add(ClipItem(kind: .url, text: "https://swift.org")))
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

final class ScreenshotTests: XCTestCase {
    func testSelectionRectWorksInAnyDirectionAndStaysOnScreen() {
        let bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
        let rect = ScreenshotGeometry.rect(from: CGPoint(x: 120, y: 80), to: CGPoint(x: 20, y: 10), in: bounds)
        XCTAssertEqual(rect, CGRect(x: 20, y: 10, width: 80, height: 70))
    }

    func testArrowHeadIsBehindTheTip() {
        let (left, right) = ScreenshotGeometry.arrowHead(from: .zero, to: CGPoint(x: 100, y: 0), length: 10)
        XCTAssertLessThan(left.x, 100)
        XCTAssertEqual(left.x, right.x, accuracy: 0.001)
        XCTAssertEqual(left.y, -right.y, accuracy: 0.001)
    }

    func testShapesKeepOnlyTheEndPoints() {
        var line = Annotation(tool: .line, color: .red, width: 2, points: [.zero])
        line.drag(to: CGPoint(x: 1, y: 1))
        line.drag(to: CGPoint(x: 2, y: 2))
        XCTAssertEqual(line.points, [.zero, CGPoint(x: 2, y: 2)])
    }
}
