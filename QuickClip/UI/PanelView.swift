import SwiftUI

struct PanelView: View {
    let model: AppModel
    @Bindable var state: PanelState
    let perform: (ClipItem, PasteMode) -> Void
    let togglePreview: () -> Void
    let openSettings: () -> Void
    let close: () -> Void

    @FocusState private var searchFocused: Bool

    var body: some View {
        let items = model.history.search(state.query)
        let selected = items.indices.contains(state.selection) ? items[state.selection] : nil

        VStack(spacing: 0) {
            header
            HStack(spacing: 0) {
                list(items)
                    .frame(width: model.settings.showPreview ? 380 : nil)
                if model.settings.showPreview {
                    Divider()
                    PreviewPane(item: selected, store: model.store)
                }
            }
            .frame(maxHeight: .infinity)
            Divider()
            footer(selected: selected, count: model.history.items.count)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial)
        .ignoresSafeArea()
        .onAppear { searchFocused = true }
        .onChange(of: state.session) { searchFocused = true }
    }

    private var header: some View {
        HStack(spacing: 8) {
            TextField("Buscar no histórico…", text: $state.query)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .focused($searchFocused)
            iconButton(
                model.settings.showPreview ? "sidebar.right" : "rectangle.split.2x1",
                help: "Alternar pré-visualização (⌘Y)",
                action: togglePreview
            )
            iconButton("gearshape", help: "Ajustes (⌘,)", action: openSettings)
            iconButton("xmark", help: "Fechar (esc)", action: close)
        }
        .padding(10)
    }

    private func list(_ items: [ClipItem]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        ItemRow(
                            item: item,
                            isSelected: index == state.selection,
                            store: model.store,
                            paste: { perform(item, .paste) },
                            pin: { model.togglePin(item) },
                            remove: { model.remove(item) }
                        )
                        .id(item.id)
                        .onHover { inside in
                            // Ignora o "hover" causado pela rolagem com o mouse parado.
                            let mouse = NSEvent.mouseLocation
                            guard inside, mouse != state.lastMouseLocation else { return }
                            state.lastMouseLocation = mouse
                            state.selection = index
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
            .overlay {
                if items.isEmpty {
                    Text(state.query.isEmpty ? "Copie algo para começar." : "Nenhum item encontrado.")
                        .foregroundStyle(.secondary)
                }
            }
            .onChange(of: state.scrollRequest) {
                if items.indices.contains(state.selection) {
                    proxy.scrollTo(items[state.selection].id)
                }
            }
            .onChange(of: state.session) {
                if let first = items.first { proxy.scrollTo(first.id, anchor: .top) }
            }
        }
    }

    private func footer(selected: ClipItem?, count: Int) -> some View {
        VStack(spacing: 8) {
            if state.needsAccessibility {
                Button("Para colar automaticamente, libere a Acessibilidade…") {
                    close()
                    PasteService.openPermissionSettings()
                }
                .buttonStyle(.link)
                .font(.caption)
            }
            HStack(spacing: 6) {
                Button("Colar ⏎") { if let selected { perform(selected, .paste) } }
                    .buttonStyle(.borderedProminent)
                Button("Texto puro ⇧⏎") { if let selected { perform(selected, .plainText) } }
                    .disabled(selected?.kind == .image)
                Button("Copiar ⌥⏎") { if let selected { perform(selected, .copyOnly) } }
                Spacer()
            }
            .disabled(selected == nil)
            HStack {
                Button(model.settings.isPaused ? "▶ Retomar captura" : "❚❚ Pausar captura") {
                    model.settings.isPaused.toggle()
                }
                Spacer()
                Text(count == 1 ? "1 item" : "\(count) itens").foregroundStyle(.secondary)
                Spacer()
                Button(state.confirmingClear ? "Confirmar limpeza?" : "Limpar histórico", role: .destructive) {
                    if state.confirmingClear { model.clear() }
                    state.confirmingClear.toggle()
                }
                .foregroundStyle(.red)
            }
            .buttonStyle(.borderless)
            .font(.callout)
        }
        .padding(10)
    }

    private func iconButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 20, height: 20)
        }
        .buttonStyle(.borderless)
        .help(help)
        .accessibilityLabel(help)
    }
}
