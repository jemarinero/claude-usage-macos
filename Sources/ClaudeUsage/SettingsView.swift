import AppKit
import SwiftUI
import ClaudeUsageCore

/// Ventana de ajustes: credenciales, actualizacion y barra de menus.
@MainActor
struct SettingsView: View {
    @EnvironmentObject private var store: UsageStore
    @State private var fileDraft = ""

    var body: some View {
        Form {
            dataSection
            menuBarSection
            colorsSection
        }
        .formStyle(.grouped)
        .frame(minWidth: 480, minHeight: 520)
        .onAppear {
            fileDraft = store.credentialsFile
        }
    }

    // MARK: - Datos

    private var dataSection: some View {
        Section {
            LabeledContent("Credenciales") {
                Text(store.source?.description ?? "Sin leer todavia")
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }

            LabeledContent {
                Button("Comprobar") {
                    Task { await store.check() }
                }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Estado")
                    Text(store.checkMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }

            Stepper(value: $store.interval, in: UsageStore.minInterval...3600, step: 60) {
                LabeledContent("Actualizar cada", value: "\(store.interval / 60) min")
            }

            HStack {
                TextField("Fichero de credenciales", text: $fileDraft, prompt: Text("Vacio = automatico"))
                    .onSubmit(applyFile)
                Button("Aplicar", action: applyFile)
                    .disabled(fileDraft == store.credentialsFile)
            }
        } header: {
            Text("Datos")
        } footer: {
            Text("Se usa el token de Claude Code, que en macOS se guarda en el Llavero. Si aun no lo has hecho, ejecuta \"claude\" en la Terminal e inicia sesion con tu cuenta de Pro o Max. Por debajo de 5 minutos la API puede limitar las peticiones.")
                .foregroundStyle(.secondary)
        }
    }

    private func applyFile() {
        let value = fileDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        fileDraft = value
        if value != store.credentialsFile {
            store.credentialsFile = value
        }
    }

    // MARK: - Barra de menus

    private var menuBarSection: some View {
        Section("Barra de menus") {
            Toggle("Mostrar \"5h\" y \"7d\" junto al porcentaje", isOn: $store.showNames)
            Toggle("Mostrar el tiempo hasta el reinicio", isOn: $store.showReset)
            Toggle("Abrir al iniciar sesion", isOn: Binding(
                get: { store.launchAtLogin },
                set: { store.launchAtLogin = $0 }
            ))
        }
    }

    // MARK: - Colores

    private var colorsSection: some View {
        Section("Avisos de color") {
            Stepper(value: $store.warn, in: 1...100, step: 5) {
                LabeledContent("Naranja a partir de", value: "\(Int(store.warn))%")
            }
            Stepper(value: $store.crit, in: 1...100, step: 5) {
                LabeledContent("Rojo a partir de", value: "\(Int(store.crit))%")
            }
        }
    }
}
