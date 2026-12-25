import FinderSync
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let model: AppModel
    /// Registra o atalho; `false` se o sistema recusar.
    let apply: (Shortcut) -> Bool
    let suspendShortcut: () -> Void

    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var accessibility = PasteService.hasAccessibility
    @State private var finderExtension = FIFinderSyncController.isExtensionEnabled
    @State private var error: String?

    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        @Bindable var settings = model.settings

        Form {
            Section("Geral") {
                LabeledContent("Atalho global") {
                    ShortcutRecorder(shortcut: settings.shortcut, onStart: suspendShortcut) { new in
                        let candidate = new ?? settings.shortcut
                        if apply(candidate) {
                            settings.shortcut = candidate
                            error = nil
                        } else {
                            _ = apply(settings.shortcut)
                            error = "O atalho \(candidate.display) não pôde ser registrado."
                        }
                    }
                }
                Picker("Abrir o painel", selection: $settings.position) {
                    ForEach(PanelPosition.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Mostrar pré-visualização", isOn: $settings.showPreview)
                Toggle("Abrir ao iniciar sessão", isOn: Binding(
                    get: { launchAtLogin },
                    set: { setLaunchAtLogin($0) }
                ))
                if let error {
                    Text(error).foregroundStyle(.red)
                }
            }

            Section("Histórico e privacidade") {
                Picker("Guardar até", selection: Binding(
                    get: { settings.historyLimit },
                    set: { model.setHistoryLimit($0) }
                )) {
                    ForEach([200, 500, 1000], id: \.self) { Text("\($0) itens").tag($0) }
                }
                Toggle("Salvar imagens", isOn: $settings.saveImages)
                Toggle("Ignorar conteúdo marcado como senha", isOn: $settings.ignorePasswords)
            }

            Section("Permissões") {
                permission("Acessibilidade", detail: "Necessária para colar com ⌘V.", granted: accessibility) {
                    PasteService.openPermissionSettings()
                }
                permission("Extensão do Finder", detail: "Item no botão direito.", granted: finderExtension) {
                    FIFinderSyncController.showExtensionManagementInterface()
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 520)
        .onReceive(refresh) { _ in
            accessibility = PasteService.hasAccessibility
            finderExtension = FIFinderSyncController.isExtensionEnabled
        }
    }

    private func permission(_ title: String, detail: String, granted: Bool, open: @escaping () -> Void) -> some View {
        LabeledContent {
            if granted {
                Label("Ativada", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("Ativar…", action: open)
            }
        } label: {
            Text(title)
            Text(detail)
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            error = nil
        } catch {
            self.error = "Não foi possível alterar a abertura no início: \(error.localizedDescription)"
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}
