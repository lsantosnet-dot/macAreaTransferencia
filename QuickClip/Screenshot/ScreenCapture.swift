import Foundation
@preconcurrency import ScreenCaptureKit

/// Fica fora do MainActor: os objetos do ScreenCaptureKit não são `Sendable`.
enum ScreenCapture {
    struct DisplayNotFound: LocalizedError {
        var errorDescription: String? { "A tela não foi encontrada." }
    }

    static func image(displayID: CGDirectDisplayID, width: Int, height: Int) async throws -> CGImage {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
            throw DisplayNotFound()
        }
        let configuration = SCStreamConfiguration()
        configuration.width = width
        configuration.height = height
        configuration.showsCursor = false
        return try await SCScreenshotManager.captureImage(
            contentFilter: SCContentFilter(display: display, excludingWindows: []),
            configuration: configuration
        )
    }
}
