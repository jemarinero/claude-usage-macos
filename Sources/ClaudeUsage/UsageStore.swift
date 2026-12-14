import AppKit
import SwiftUI
import ServiceManagement
import ClaudeUsageCore

/// Estado de la app: ajustes y consultas periodicas.
@MainActor
final class UsageStore: ObservableObject {
    private enum Key {
        static let interval = "refreshInterval"
        static let showNames = "showWindowNames"
        static let showReset = "showResetInMenuBar"
        static let warn = "warnThreshold"
        static let crit = "criticalThreshold"
        static let credentialsFile = "credentialsFile"
    }

    static let minInterval = 60
    static let usagePage = URL(string: "https://claude.ai/settings/usage")!

    private let defaults = UserDefaults.standard
    private var loop: Task<Void, Never>?

    // MARK: - Datos

    @Published private(set) var usage: ClaudeUsage?
    @Published private(set) var error: String?
    @Published private(set) var lastUpdate: Date?
    @Published private(set) var loading = false
    @Published private(set) var plan: String?
    @Published private(set) var source: CredentialsSource?
    @Published private(set) var checkMessage = "Sin comprobar"

    // MARK: - Ajustes

    @Published var interval: Int {
        didSet { defaults.set(interval, forKey: Key.interval); restart() }
    }
    @Published var showNames: Bool {
        didSet { defaults.set(showNames, forKey: Key.showNames) }
    }
    @Published var showReset: Bool {
        didSet { defaults.set(showReset, forKey: Key.showReset) }
    }
    @Published var warn: Double {
        didSet { defaults.set(warn, forKey: Key.warn) }
    }
    @Published var crit: Double {
        didSet { defaults.set(crit, forKey: Key.crit) }
    }
    /// Fichero de credenciales a usar en lugar del Llavero (vacio = automatico).
    @Published var credentialsFile: String {
        didSet { defaults.set(credentialsFile, forKey: Key.credentialsFile); restart() }
    }

    init() {
        // Constante local: "self" no se puede usar hasta inicializar todas las propiedades.
        let d = UserDefaults.standard
        d.register(defaults: [
            Key.interval: 300,
            Key.showNames: true,
            Key.showReset: false,
            Key.warn: 75.0,
            Key.crit: 90.0,
            Key.credentialsFile: "",
        ])
        interval = d.integer(forKey: Key.interval)
        showNames = d.bool(forKey: Key.showNames)
        showReset = d.bool(forKey: Key.showReset)
        warn = d.double(forKey: Key.warn)
        crit = d.double(forKey: Key.crit)
        credentialsFile = d.string(forKey: Key.credentialsFile) ?? ""
        restart()
    }

    // MARK: - Barra de menus

    var menuBarText: String {
        if usage == nil && error != nil {
            return "!"
        }
        return Format.menuBar(usage, showNames: showNames, showReset: showReset)
    }

    func level(_ w: UsageWindow?) -> Level {
        Format.level(w?.pct, warn: warn, crit: crit)
    }

    /// El peor nivel de las dos ventanas principales.
    var worstLevel: Level {
        let levels = [level(usage?.fiveHour), level(usage?.sevenDay)]
        if levels.contains(.critical) { return .critical }
        if levels.contains(.warning) { return .warning }
        return .normal
    }

    // MARK: - Consultas

    /// Vuelve a empezar el ciclo de consultas (al cambiar ajustes).
    func restart() {
        loop?.cancel()
        let seconds = UInt64(max(Self.minInterval, interval))
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
            }
        }
    }

    /// Lee las credenciales fuera del hilo principal: /usr/bin/security tarda unos milisegundos.
    private func loadCredentials() async throws -> (Credentials, CredentialsSource) {
        let file = credentialsFile
        return try await Task.detached(priority: .utility) {
            try CredentialsStore.load(customFile: file)
        }.value
    }

    /// Credenciales + consulta. Se vuelven a leer en cada ciclo porque Claude Code renueva el token.
    private func fetchUsage() async throws -> ClaudeUsage {
        let (creds, src) = try await loadCredentials()
        source = src
        plan = creds.plan
        if let exp = creds.expiresAt, exp < Date() {
            throw UsageError("El token de Claude Code ha caducado. Abre Claude Code (ejecuta \"claude\") para renovarlo.")
        }
        return try await UsageClient().fetch(token: creds.token)
    }

    func refresh() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let result = try await fetchUsage()
            if Task.isCancelled { return }
            usage = result
            lastUpdate = Date()
            error = nil
        } catch is CancellationError {
            return
        } catch let e as URLError where e.code == .cancelled {
            return
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Boton "Comprobar" de los ajustes.
    func check() async {
        checkMessage = "Comprobando..."
        do {
            let u = try await fetchUsage()
            usage = u
            lastUpdate = Date()
            error = nil
            let planText = plan.map { " (plan \($0))" } ?? ""
            checkMessage = "Conectado\(planText). 5h: \(Format.pct(u.fiveHour)), 7d: \(Format.pct(u.sevenDay))"
        } catch {
            checkMessage = error.localizedDescription
        }
    }

    // MARK: - Arranque al iniciar sesion

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                checkMessage = "No se pudo cambiar el arranque automatico: \(error.localizedDescription)"
            }
            objectWillChange.send()
        }
    }
}
