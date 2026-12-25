import Observation
import SwiftUI

@MainActor
@Observable
final class EditorState {
    /// `nil` = ajustar a seleção.
    var tool: AnnotationTool? = .arrow
    var color = AnnotationColor.red
    var width: CGFloat = 4
}

enum EditorAction {
    case undo, copy, save, cancel
}

struct EditorToolbar: View {
    @Bindable var state: EditorState
    let changed: () -> Void
    let perform: (EditorAction) -> Void

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                toolButton(nil, "crop", "Ajustar a área")
                toolButton(.pen, "pencil", "Desenhar")
                toolButton(.line, "line.diagonal", "Linha")
                toolButton(.arrow, "arrow.up.right", "Seta")
                toolButton(.rectangle, "rectangle", "Retângulo")
                toolButton(.ellipse, "circle", "Elipse")
                toolButton(.highlighter, "highlighter", "Marca-texto")
                toolButton(.text, "textformat", "Texto")
                Divider().frame(height: 20)
                actionButton(.undo, "arrow.uturn.backward", "Desfazer (⌘Z)")
                actionButton(.save, "square.and.arrow.down", "Salvar em arquivo (⌘S)")
                actionButton(.cancel, "xmark", "Cancelar (esc)")
                Button("Copiar") { perform(.copy) }
                    .buttonStyle(.borderedProminent)
                    .help("Copiar (⏎ ou ⌘C)")
            }
            HStack(spacing: 8) {
                ForEach(AnnotationColor.allCases, id: \.self) { color in
                    Button {
                        state.color = color
                        changed()
                    } label: {
                        Circle()
                            .fill(Color(nsColor: color.nsColor))
                            .frame(width: 18, height: 18)
                            .overlay(Circle().stroke(Color.primary, lineWidth: state.color == color ? 3 : 0.5))
                    }
                    .buttonStyle(.plain)
                }
                Picker("Espessura", selection: $state.width) {
                    Text("Fina").tag(CGFloat(2))
                    Text("Média").tag(CGFloat(4))
                    Text("Grossa").tag(CGFloat(8))
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 180)
                .onChange(of: state.width) { changed() }
            }
        }
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .fixedSize()
    }

    private func toolButton(_ tool: AnnotationTool?, _ symbol: String, _ help: String) -> some View {
        Button {
            state.tool = tool
            changed()
        } label: {
            Image(systemName: symbol)
                .frame(width: 28, height: 26)
                .background(state.tool == tool ? Color.accentColor.opacity(0.35) : .clear,
                            in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }

    private func actionButton(_ action: EditorAction, _ symbol: String, _ help: String) -> some View {
        Button { perform(action) } label: {
            Image(systemName: symbol)
                .frame(width: 28, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}
