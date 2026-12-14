import Foundation

/// Logica pura: lectura de credenciales y de la respuesta de uso.
/// Es la misma que la de la extension de GNOME (lib/usage.js).
public enum ClaudeParsing {
    public static let usageURL = "https://api.anthropic.com/api/oauth/usage"
    public static let betaHeader = "oauth-2025-04-20"

    // MARK: - Utilidades de JSON

    static func num(_ value: Any?) -> Double? {
        guard let value = value, !(value is NSNull) else { return nil }
        // Ojo: en macOS un numero 0 o 1 de JSON tambien pasa "is Bool", asi que no se filtra por tipo.
        if let d = value as? Double { return d.isFinite ? d : nil }
        if let i = value as? Int { return Double(i) }
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String, let d = Double(s) { return d }
        return nil
    }

    /// Primer valor que no sea nil ni null de JSON (como "??" en JavaScript).
    static func firstValue(_ values: Any?...) -> Any? {
        for v in values {
            if let v = v, !(v is NSNull) { return v }
        }
        return nil
    }

    static func parseISO(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }

    /// Fecha en ISO 8601 o en epoch (segundos o milisegundos).
    static func toDate(_ value: Any?) -> Date? {
        guard let value = value, !(value is NSNull) else { return nil }
        if let s = value as? String {
            if s.isEmpty { return nil }
            if let d = parseISO(s) { return d }
            if let n = Double(s) { return Date(timeIntervalSince1970: n < 1e12 ? n : n / 1000) }
            return nil
        }
        if let n = num(value) {
            return Date(timeIntervalSince1970: n < 1e12 ? n : n / 1000)
        }
        return nil
    }

    /// Porcentaje en 0..100. Si llega como fraccion 0..1 (con decimales), se convierte.
    static func toPct(_ value: Any?) -> Double? {
        guard let n = num(value) else { return nil }
        if n > 0 && n <= 1 && n.rounded() != n {
            // Redondeo a 6 decimales: 0.42 * 100 da 42.00000000000001 en coma flotante.
            return (n * 100 * 1_000_000).rounded() / 1_000_000
        }
        return n
    }

    // MARK: - Credenciales

    /// Lee el JSON que guarda Claude Code (en el Llavero de macOS o en ~/.claude/.credentials.json):
    /// { "claudeAiOauth": { "accessToken", "refreshToken", "expiresAt" (ms), "subscriptionType" } }
    public static func parseCredentials(_ text: String) throws -> Credentials {
        guard let data = text.trimmingCharacters(in: .whitespacesAndNewlines).data(using: .utf8),
              let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw UsageError("Las credenciales de Claude Code no son un JSON valido")
        }
        let oauth = (json["claudeAiOauth"] as? [String: Any]) ?? json
        guard let token = oauth["accessToken"] as? String, !token.isEmpty else {
            throw UsageError("No hay accessToken en las credenciales de Claude Code. Inicia sesion con \"claude\".")
        }
        var expires: Date?
        if let n = num(oauth["expiresAt"]) {
            // Algunos formatos guardan segundos en vez de milisegundos.
            expires = Date(timeIntervalSince1970: n < 1e12 ? n : n / 1000)
        }
        let plan = oauth["subscriptionType"] as? String
        return Credentials(token: token, expiresAt: expires, plan: (plan?.isEmpty ?? true) ? nil : plan)
    }

    // MARK: - Uso

    static func readWindow(_ value: Any?) -> UsageWindow? {
        guard let obj = value as? [String: Any] else { return nil }
        let raw = firstValue(obj["utilization"], obj["utilization_pct"], obj["used_percentage"], obj["used_pct"])
        guard let pct = toPct(raw) else { return nil }
        let reset = toDate(firstValue(obj["resets_at"], obj["reset_at"], obj["resetsAt"]))
        return UsageWindow(pct: pct, resetsAt: reset)
    }

    /// Nombres con los que puede venir cada ventana.
    static let aliases: [(WritableKeyPath<ClaudeUsage, UsageWindow?>, [String])] = [
        (\ClaudeUsage.fiveHour, ["five_hour", "5h", "session"]),
        (\ClaudeUsage.sevenDay, ["seven_day", "weekly", "7d", "week"]),
        (\ClaudeUsage.sevenDaySonnet, ["seven_day_sonnet", "weekly_sonnet"]),
        (\ClaudeUsage.sevenDayOpus, ["seven_day_opus", "weekly_opus"]),
    ]

    /// Normaliza la respuesta de /api/oauth/usage. Admite:
    ///  - formato plano: { five_hour: {utilization, resets_at}, seven_day: {...} }
    ///  - "limits" como objeto: { limits: { five_hour: {...} } }
    ///  - "limits" como array: { limits: [ { type|name|id: "five_hour", ... } ] }
    public static func parseUsage(_ body: [String: Any]) throws -> ClaudeUsage {
        var sources: [[String: Any]] = [body]
        if let limits = body["limits"] as? [String: Any] {
            sources.append(limits)
        } else if let limits = body["limits"] as? [[String: Any]] {
            var byKey: [String: Any] = [:]
            for item in limits {
                if let key = firstValue(item["type"], item["name"], item["id"], item["window"], item["claim"]) as? String {
                    byKey[key.lowercased()] = item
                }
            }
            sources.append(byKey)
        }

        var usage = ClaudeUsage()
        for (writable, keys) in aliases {
            search: for src in sources {
                for k in keys {
                    if let w = readWindow(src[k]) {
                        usage[keyPath: writable] = w
                        break search
                    }
                }
            }
        }

        if let extra = body["extra_usage"] as? [String: Any], (extra["is_enabled"] as? Bool) == true {
            usage.extra = ExtraUsage(used: num(extra["used_credits"]), limit: num(extra["monthly_limit"]))
        }

        if usage.fiveHour == nil && usage.sevenDay == nil {
            throw UsageError("La respuesta no trae limites de 5h ni de 7 dias")
        }
        return usage
    }
}
