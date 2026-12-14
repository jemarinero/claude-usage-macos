import Foundation

/// Una ventana de limite: porcentaje usado y cuando se reinicia.
public struct UsageWindow: Equatable, Sendable {
    public var pct: Double
    public var resetsAt: Date?

    public init(pct: Double, resetsAt: Date?) {
        self.pct = pct
        self.resetsAt = resetsAt
    }
}

/// Uso extra (creditos por encima del plan), si esta activado.
public struct ExtraUsage: Equatable, Sendable {
    /// Gastado este mes, en centimos.
    public var used: Double?
    /// Limite mensual, en centimos.
    public var limit: Double?

    public init(used: Double?, limit: Double?) {
        self.used = used
        self.limit = limit
    }
}

/// Uso normalizado de /api/oauth/usage.
public struct ClaudeUsage: Equatable, Sendable {
    public var fiveHour: UsageWindow?
    public var sevenDay: UsageWindow?
    public var sevenDaySonnet: UsageWindow?
    public var sevenDayOpus: UsageWindow?
    public var extra: ExtraUsage?

    public init(fiveHour: UsageWindow? = nil, sevenDay: UsageWindow? = nil, sevenDaySonnet: UsageWindow? = nil,
                sevenDayOpus: UsageWindow? = nil, extra: ExtraUsage? = nil) {
        self.fiveHour = fiveHour
        self.sevenDay = sevenDay
        self.sevenDaySonnet = sevenDaySonnet
        self.sevenDayOpus = sevenDayOpus
        self.extra = extra
    }
}

/// Token OAuth de Claude Code.
public struct Credentials: Equatable, Sendable {
    public var token: String
    public var expiresAt: Date?
    /// Tipo de suscripcion que guarda Claude Code (pro, max...).
    public var plan: String?

    public init(token: String, expiresAt: Date?, plan: String?) {
        self.token = token
        self.expiresAt = expiresAt
        self.plan = plan
    }
}

/// De donde se han leido las credenciales.
public enum CredentialsSource: Equatable, Sendable {
    case keychain
    case file(String)

    public var description: String {
        switch self {
        case .keychain: return "Llavero de macOS (Claude Code)"
        case .file(let path): return path
        }
    }
}

public enum Level: Equatable, Sendable {
    case normal, warning, critical
}

/// Error con un mensaje pensado para mostrarse al usuario.
public struct UsageError: LocalizedError, Equatable, Sendable {
    public let message: String

    public init(_ message: String) {
        self.message = message
    }

    public var errorDescription: String? { message }
}
