import AppKit
import SwiftUI
import ClaudeUsageCore

/// Contenido que se despliega al pulsar el icono de la barra de menus.
@MainActor
struct MenuView: View {
    @EnvironmentObject private var store: UsageStore

    private static let resetFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEE HH:mm")
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if let u = store.usage {
                window("Sesion (5 h)", u.fiveHour)
                window("Semana (7 dias)", u.sevenDay)
                if let w = u.sevenDaySonnet {
                    window("Semana Sonnet", w)
                }
                if let w = u.sevenDayOpus {
                    window("Semana Opus", w)
                }
                if let extra = u.extra {
                    extraUsage(extra)
                }
            } else if store.error == nil {
                Text("Cargando...")
                    .foregroundStyle(.secondary)
            }
            Divider()
            status
            Divider()
            actions
        }
        .padding(14)
        .frame(width: 320)
    }

    // MARK: - Secciones

    private var header: some View {
        HStack {
            Text("Claude").font(.headline)
            if let plan = store.plan {
                Text(plan.capitalized)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if store.loading {
                ProgressView().controlSize(.small)
            }
        }
    }

    @ViewBuilder
    private func window(_ title: String, _ w: UsageWindow?) -> some View {
        if let w = w {
            let level = store.level(w)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(Format.pct(w))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(level == .normal ? Color.primary : level.color)
                }
                ProgressView(value: min(max(w.pct, 0), 100), total: 100)
                    .tint(level.color)
                if let reset = w.resetsAt {
                    Text("Se reinicia en \(Format.remaining(to: reset)) (\(Self.resetFormatter.string(from: reset)))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func extraUsage(_ extra: ExtraUsage) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Uso extra").font(.subheadline.weight(.semibold))
                Spacer()
                Text(extraText(extra))
                    .font(.subheadline.monospacedDigit())
            }
            Text("Creditos de uso extra este mes")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func extraText(_ extra: ExtraUsage) -> String {
        let used = Format.cents(extra.used ?? 0)
        if let limit = extra.limit {
            return "\(used) / \(Format.cents(limit))"
        }
        return used
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(statusLines, id: \.self) { line in
                Text(line)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var statusLines: [String] {
        var lines: [String] = []
        if let error = store.error {
            lines.append(error)
            if let last = store.lastUpdate {
                lines.append("Ultimo dato bueno: \(Self.timeFormatter.string(from: last))")
            }
        } else if let last = store.lastUpdate {
            lines.append("Actualizado a las \(Self.timeFormatter.string(from: last))")
        }
        return lines
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 2) {
            menuButton("Actualizar ahora") {
                Task { await store.refresh() }
            }
            menuButton("Abrir uso en claude.ai") {
                NSWorkspace.shared.open(UsageStore.usagePage)
            }
            menuButton("Ajustes...") {
                SettingsWindow.show(store: store)
            }
            menuButton("Salir") {
                NSApp.terminate(nil)
            }
        }
    }

    private func menuButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.borderless)
        .padding(.vertical, 2)
    }
}
