import AppKit
import Observation
import SwiftUI

/// Estado temporário do painel, zerado a cada abertura.
@MainActor
@Observable
final class PanelState {
    var query = "" { didSet { selection = 0 } }
    var filter: ClipKind? { didSet { selection = 0 } }
    /// Item em edição e o rascunho. Sobrevivem ao fechamento do painel.
    var editingID: ClipItem.ID?
    var draft = ""
    var selection = 0
    var confirmingClear = false
    var session = 0
    var needsAccessibility = false
    /// Muda só em navegação por teclado, para rolar a lista.
    var scrollRequest = 0
    @ObservationIgnored var lastMouseLocation = NSPoint.zero

    func reset() {
        query = ""
        filter = nil
        selection = 0
        confirmingClear = false
        needsAccessibility = !PasteService.hasAccessibility
        lastMouseLocation = NSEvent.mouseLocation
        session += 1
    }

    func startEditing(_ item: ClipItem) {
        guard item.isEditable else { return }
        draft = item.text
        editingID = item.id
    }

    func stopEditing() {
        editingID = nil
        draft = ""
    }
}

@MainActor
final class PanelController {
    private let model: AppModel
    private let state = PanelState()
    private let panel = FloatingPanel()
    private var previousApp: NSRunningApplication?
    private var closedAt = Date.distantPast
    var onOpenSettings: (() -> Void)?
    var onCapture: (() -> Void)?

    private static let compactWidth: CGFloat = 420
    private static let previewWidth: CGFloat = 700
    private static let height: CGFloat = 500

    init(model: AppModel) {
        self.model = model
        let view = PanelView(
            model: model,
            state: state,
            perform: { [weak self] item, mode in self?.perform(item, mode) },
            togglePreview: { [weak self] in self?.togglePreview() },
            capture: { [weak self] in
                self?.close()
                self?.onCapture?()
            },
            openSettings: { [weak self] in
                self?.close()
                self?.onOpenSettings?()
            },
            close: { [weak self] in self?.close() }
        )
        let hosting = NSHostingView(rootView: view)
        hosting.sizingOptions = []
        panel.contentView = hosting
        panel.keyHandler = { [weak self] event in self?.handleKey(event) ?? false }
        panel.onResignKey = { [weak self] in self?.resignedKey() }
    }

    func toggle() {
        if panel.isVisible, state.editingID != nil, !panel.isKeyWindow {
            panel.makeKeyAndOrderFront(nil)
        } else if panel.isVisible {
            close()
        } else if Date().timeIntervalSince(closedAt) > 0.25 {
            // O clique no ícone da barra fecha o painel antes de chegar aqui; não reabrir.
            show()
        }
    }

    func show() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        if frontmost?.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp = frontmost
        }
        // Uma edição não concluída é retomada.
        if state.editingID == nil { state.reset() }
        panel.setFrame(initialFrame(), display: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        guard panel.isVisible else { return }
        closedAt = Date()
        panel.orderOut(nil)
    }

    /// Fecha ao clicar fora. Espera o botão do mouse soltar, para não sumir
    /// no meio de um arraste, e fica aberto durante uma edição.
    private func resignedKey() {
        Task { @MainActor [weak self] in
            while NSEvent.pressedMouseButtons != 0 {
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard let self, !panel.isKeyWindow, state.editingID == nil else { return }
            close()
        }
    }

    private var width: CGFloat {
        model.settings.showPreview ? Self.previewWidth : Self.compactWidth
    }

    private func initialFrame() -> NSRect {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero
        let size = NSSize(width: width, height: Self.height)

        let origin: NSPoint = switch model.settings.position {
        case .cursor: NSPoint(x: mouse.x - 20, y: mouse.y - size.height + 10)
        case .center: NSPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2)
        }
        return clamp(NSRect(origin: origin, size: size), to: visible)
    }

    private func clamp(_ frame: NSRect, to visible: NSRect) -> NSRect {
        var result = frame
        result.origin.x = max(visible.minX + 8, min(result.origin.x, visible.maxX - result.width - 8))
        result.origin.y = max(visible.minY + 8, min(result.origin.y, visible.maxY - result.height - 8))
        return result
    }

    private func togglePreview() {
        model.settings.showPreview.toggle()
        var frame = panel.frame
        frame.size.width = width
        panel.setFrame(clamp(frame, to: panel.screen?.visibleFrame ?? frame), display: true)
    }

    private func perform(_ item: ClipItem, _ mode: PasteMode) {
        guard PasteService.write(item, plainText: mode == .plainText, store: model.store) else {
            NSSound.beep()
            return
        }
        model.monitor.skipCurrentChange()
        model.promote(item)
        close()

        guard mode != .copyOnly else { return }
        if PasteService.hasAccessibility {
            PasteService.paste(into: previousApp)
        } else {
            // O item já está copiado: o usuário pode colar com ⌘V.
            PasteService.requestAccessibility()
        }
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        // Não intercepta teclas durante a composição de acentos.
        if let editor = panel.firstResponder as? NSTextView, editor.hasMarkedText() { return false }

        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])

        // Na edição, só esc e ⌘⏎ são atalhos; o resto vai para o editor.
        if let id = state.editingID {
            switch event.keyCode {
            case 53:
                state.stopEditing()
            case 36, 76:
                guard flags == .command else { return false }
                model.edit(id, text: state.draft)
                state.stopEditing()
            default:
                return false
            }
            return true
        }

        let items = model.history.search(state.query, kind: state.filter)
        let selected = items.indices.contains(state.selection) ? items[state.selection] : nil

        switch event.keyCode {
        case 48: // tab / ⇧tab: troca o filtro
            state.filter = TypeFilter.next(after: state.filter, backwards: flags.contains(.shift))
        case 53: // esc
            close()
        case 125: // seta para baixo
            state.selection = min(state.selection + 1, max(items.count - 1, 0))
            state.scrollRequest += 1
        case 126: // seta para cima
            state.selection = max(state.selection - 1, 0)
            state.scrollRequest += 1
        case 36, 76: // enter
            guard let selected else { return true }
            let mode: PasteMode = flags.contains(.shift) ? .plainText : flags.contains(.option) ? .copyOnly : .paste
            perform(selected, mode)
        case 51 where flags == .command: // ⌘⌫
            guard let selected else { return true }
            model.remove(selected)
            state.selection = min(state.selection, max(items.count - 2, 0))
        default:
            guard flags == .command else { return false }
            switch event.charactersIgnoringModifiers {
            case "p":
                if let selected { model.togglePin(selected) }
            case "e":
                if let selected { state.startEditing(selected) }
            case "y":
                togglePreview()
            case ",":
                close()
                onOpenSettings?()
            default:
                return false
            }
        }
        return true
    }
}
