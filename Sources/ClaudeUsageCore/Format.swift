import Foundation

/// Formato de porcentajes, dinero y tiempos, igual que en la extension de GNOME.
public enum Format {
    public static func pct(_ w: UsageWindow?) -> String {
        guard let w = w else { return "--" }
        return "\(Int(w.pct.rounded()))%"
    }

    /// Centimos -> "12,34 $"
    public static func cents(_ v: Double) -> String {
        String(format: "%.2f", v / 100).replacingOccurrences(of: ".", with: ",") + " $"
    }

    /// "2h 15m", "3d 4h", "12m"
    public static func remaining(to date: Date?, now: Date = Date()) -> String {
        guard let date = date else { return "" }
        var s = max(0, Int(date.timeIntervalSince(now)))
        let d = s / 86400
        s -= d * 86400
        let h = s / 3600
        s -= h * 3600
        let m = s / 60
        if d > 0 { return "\(d)d \(h)h" }
        if h > 0 { return "\(h)h \(m)m" }
        return "\(m)m"
    }

    public static func level(_ pct: Double?, warn: Double, crit: Double) -> Level {
        guard let p = pct else { return .normal }
        if p >= crit { return .critical }
        if p >= warn { return .warning }
        return .normal
    }

    /// Texto de la barra de menus: "56% 5h  40% 7d", con nombres y tiempos opcionales.
    public static func menuBar(_ u: ClaudeUsage?, showNames: Bool, showReset: Bool, now: Date = Date()) -> String {
        func part(_ w: UsageWindow?, _ name: String) -> String {
            var t = pct(w)
            if showNames { t += " \(name)" }
            if showReset, let r = w?.resetsAt { t += " (\(remaining(to: r, now: now)))" }
            return t
        }
        return part(u?.fiveHour, "5h") + "  " + part(u?.sevenDay, "7d")
    }
}
