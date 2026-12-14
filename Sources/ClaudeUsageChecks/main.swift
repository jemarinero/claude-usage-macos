// Pruebas de la logica sin XCTest, para que funcionen solo con las Command Line Tools.
// Mismos casos que tests/usage.test.mjs de la extension de GNOME.
//
//   swift run ClaudeUsageChecks

import Foundation
import ClaudeUsageCore

var failures = 0
var passed = 0

func check<T: Equatable>(_ actual: T, _ expected: T, _ name: String, line: Int = #line) {
    if actual == expected {
        passed += 1
    } else {
        failures += 1
        print("FALLO (linea \(line)) \(name): se esperaba \(expected), se obtuvo \(actual)")
    }
}

func checkThrows(_ name: String, line: Int = #line, _ body: () throws -> Void) {
    do {
        try body()
        failures += 1
        print("FALLO (linea \(line)) \(name): se esperaba un error")
    } catch {
        passed += 1
    }
}

func date(_ iso: String) -> Date {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime]
    guard let d = f.date(from: iso) else { fatalError("fecha de prueba no valida: \(iso)") }
    return d
}

func json(_ text: String) -> [String: Any] {
    guard let obj = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] else {
        fatalError("JSON de prueba no valido: \(text)")
    }
    return obj
}

// MARK: - Credenciales

do {
    let c = try ClaudeParsing.parseCredentials(#"{"claudeAiOauth": {"accessToken": "abc", "expiresAt": 1800000000000, "subscriptionType": "max"}}"#)
    check(c.token, "abc", "credenciales: token")
    check(c.plan, "max", "credenciales: plan")
    check(c.expiresAt, Date(timeIntervalSince1970: 1_800_000_000), "credenciales: caducidad en ms")

    let secs = try ClaudeParsing.parseCredentials(#"{"claudeAiOauth": {"accessToken": "x", "expiresAt": 1800000000}}"#)
    check(secs.expiresAt, Date(timeIntervalSince1970: 1_800_000_000), "credenciales: caducidad en segundos")
    check(secs.plan, nil, "credenciales: sin plan")

    // Asi lo guarda Claude Code en el Llavero: el mismo JSON con mcpOAuth al lado.
    let keychain = try ClaudeParsing.parseCredentials("""
    {"claudeAiOauth":{"accessToken":"sk-ant-oat01-xyz","refreshToken":"r","expiresAt":1800000000000,"scopes":["user:inference"],"subscriptionType":"pro"},"mcpOAuth":{}}

    """)
    check(keychain.token, "sk-ant-oat01-xyz", "credenciales del Llavero (con salto de linea final)")
} catch {
    failures += 1
    print("FALLO: error inesperado en parseCredentials: \(error)")
}
checkThrows("credenciales vacias") { _ = try ClaudeParsing.parseCredentials("{}") }
checkThrows("credenciales no JSON") { _ = try ClaudeParsing.parseCredentials("hola") }

// MARK: - Uso

do {
    let flat = try ClaudeParsing.parseUsage(json("""
    {"five_hour": {"utilization": 35.0, "resets_at": "2026-02-06T22:00:00+00:00"},
     "seven_day": {"utilization": 14.0, "resets_at": "2026-02-12T20:00:00+00:00"},
     "seven_day_sonnet": {"utilization": 39.0, "resets_at": null},
     "seven_day_opus": null,
     "extra_usage": {"is_enabled": true, "monthly_limit": 100000, "used_credits": 0.0, "utilization": null}}
    """))
    check(flat.fiveHour?.pct, 35, "plano: 5h")
    check(flat.sevenDay?.pct, 14, "plano: 7d")
    check(flat.sevenDaySonnet?.pct, 39, "plano: Sonnet")
    check(flat.sevenDaySonnet?.resetsAt, nil, "plano: Sonnet sin reinicio")
    check(flat.sevenDayOpus, nil, "plano: Opus null")
    check(flat.extra?.limit, 100000, "plano: limite extra")
    check(flat.fiveHour?.resetsAt, date("2026-02-06T22:00:00Z"), "plano: reinicio 5h")

    let obj = try ClaudeParsing.parseUsage(json("""
    {"five_hour": null, "seven_day": null,
     "limits": {"five_hour": {"utilization_pct": 22, "resets_at": 1762232399},
                "seven_day": {"utilization_pct": 49.5, "resets_at": 1762800000}}}
    """))
    check(obj.fiveHour?.pct, 22, "limits objeto: 5h")
    check(obj.sevenDay?.pct, 49.5, "limits objeto: 7d")
    check(obj.fiveHour?.resetsAt, Date(timeIntervalSince1970: 1_762_232_399), "limits objeto: epoch en segundos")

    let arr = try ClaudeParsing.parseUsage(json("""
    {"five_hour": null, "seven_day": null,
     "limits": [{"type": "five_hour", "utilization": 10, "resets_at": "2026-11-07T22:00:00Z"},
                {"name": "seven_day", "utilization": 60}]}
    """))
    check(arr.fiveHour?.pct, 10, "limits array: 5h")
    check(arr.sevenDay?.pct, 60, "limits array: 7d")

    // 0 y 1 son porcentajes validos (en macOS un 0 o 1 de JSON tambien parece Bool)
    let edges = try ClaudeParsing.parseUsage(json(#"{"five_hour": {"utilization": 0}, "seven_day": {"utilization": 1}}"#))
    check(edges.fiveHour?.pct, 0, "0% se conserva")
    check(edges.sevenDay?.pct, 1, "1% se conserva (entero, no es fraccion)")

    let fraction = try ClaudeParsing.parseUsage(json(#"{"five_hour": {"utilization": 0.42}}"#))
    check(fraction.fiveHour?.pct, 42, "fraccion 0..1 pasa a porcentaje")
    check(fraction.extra, nil, "sin uso extra")
} catch {
    failures += 1
    print("FALLO: error inesperado en parseUsage: \(error)")
}
checkThrows("respuesta sin limites") { _ = try ClaudeParsing.parseUsage(json(#"{"five_hour": null, "seven_day": null}"#)) }

// MARK: - Formato

let now = date("2026-11-07T20:00:00Z")
check(Format.remaining(to: date("2026-11-07T22:15:30Z"), now: now), "2h 15m", "tiempo: horas")
check(Format.remaining(to: date("2026-11-10T00:00:00Z"), now: now), "2d 4h", "tiempo: dias")
check(Format.remaining(to: date("2026-11-07T20:12:00Z"), now: now), "12m", "tiempo: minutos")
check(Format.pct(UsageWindow(pct: 34.6, resetsAt: nil)), "35%", "porcentaje")
check(Format.pct(nil), "--", "porcentaje vacio")
check(Format.cents(1234), "12,34 $", "centimos")
check(Format.level(80, warn: 75, crit: 90), .warning, "nivel aviso")
check(Format.level(95, warn: 75, crit: 90), .critical, "nivel critico")
check(Format.level(10, warn: 75, crit: 90), .normal, "nivel normal")

let sample = ClaudeUsage(fiveHour: UsageWindow(pct: 56, resetsAt: date("2026-11-07T21:15:00Z")),
                         sevenDay: UsageWindow(pct: 40, resetsAt: date("2026-11-09T03:00:00Z")))
check(Format.menuBar(sample, showNames: true, showReset: false, now: now), "56% 5h  40% 7d", "barra: con nombres")
check(Format.menuBar(sample, showNames: false, showReset: false, now: now), "56%  40%", "barra: sin nombres")
check(Format.menuBar(sample, showNames: true, showReset: true, now: now), "56% 5h (1h 15m)  40% 7d (1d 7h)", "barra: con reinicio")
check(Format.menuBar(nil, showNames: true, showReset: false, now: now), "-- 5h  -- 7d", "barra: sin datos")

// MARK: - Resultado

print("\(passed) comprobaciones correctas, \(failures) fallos")
exit(failures == 0 ? 0 : 1)
