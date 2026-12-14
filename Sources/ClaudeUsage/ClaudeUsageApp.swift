import AppKit
import SwiftUI
import ClaudeUsageCore

@main
@MainActor
struct ClaudeUsageApp: App {
    @StateObject private var store = UsageStore()

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environmentObject(store)
        } label: {
            MenuBarLabel(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}

/// Icono y texto de la barra de menus: "[icono] 56% 5h  40% 7d".
@MainActor
struct MenuBarLabel: View {
    @ObservedObject var store: UsageStore

    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: Icons.menuBar)
            Text(store.menuBarText)
        }
    }
}

enum Icons {
    /// Logo de Claude como imagen "plantilla": macOS la pinta en blanco o negro segun la barra.
    static let menuBar: NSImage = {
        if let url = Bundle.main.url(forResource: "claude", withExtension: "pdf"),
           let image = NSImage(contentsOf: url) {
            let height: CGFloat = 15
            let ratio = image.size.height > 0 ? image.size.width / image.size.height : 1
            image.size = NSSize(width: (height * ratio).rounded(), height: height)
            image.isTemplate = true
            return image
        }
        // Sin el recurso (por ejemplo con "swift run"): simbolo del sistema.
        let fallback = NSImage(systemSymbolName: "gauge", accessibilityDescription: "Claude Usage") ?? NSImage()
        fallback.isTemplate = true
        return fallback
    }()
}

extension Level {
    var color: Color {
        switch self {
        case .normal: return Color(red: 0.851, green: 0.467, blue: 0.341) // #d97757
        case .warning: return .orange
        case .critical: return .red
        }
    }
}

/// Ventana de ajustes propia: las apps sin icono en el Dock no gestionan bien la escena Settings.
@MainActor
enum SettingsWindow {
    private static var window: NSWindow?

    static func show(store: UsageStore) {
        if window == nil {
            let controller = NSHostingController(rootView: SettingsView().environmentObject(store))
            let w = NSWindow(contentViewController: controller)
            w.title = "Claude Usage - Ajustes"
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false
            w.setContentSize(NSSize(width: 520, height: 560))
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
