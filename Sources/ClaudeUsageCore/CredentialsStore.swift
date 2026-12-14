import Foundation

/// Lee el token OAuth que guarda Claude Code.
///
/// En macOS, Claude Code guarda el JSON de credenciales en el Llavero (elemento generico con
/// servicio "Claude Code-credentials" y cuenta = usuario de macOS). Se lee con /usr/bin/security,
/// igual que hace el propio Claude Code; asi macOS no pide la contrasena del llavero.
/// Si no esta en el Llavero, se prueba con el fichero ~/.claude/.credentials.json
/// (o $CLAUDE_CONFIG_DIR/.credentials.json), que es lo que se usa en Linux.
public enum CredentialsStore {
    public static let keychainService = "Claude Code-credentials"

    /// Ruta del fichero por defecto.
    public static func defaultFilePath() -> String {
        let env = ProcessInfo.processInfo.environment
        if let dir = env["CLAUDE_CONFIG_DIR"], !dir.isEmpty {
            return (dir as NSString).appendingPathComponent(".credentials.json")
        }
        return (NSHomeDirectory() as NSString).appendingPathComponent(".claude/.credentials.json")
    }

    /// Credenciales y su origen. `customFile` (si no esta vacio) se usa en lugar del Llavero.
    public static func load(customFile: String = "") throws -> (Credentials, CredentialsSource) {
        let custom = (customFile as NSString).expandingTildeInPath
        if !custom.isEmpty {
            return (try readFile(custom), .file(custom))
        }
        if let text = readKeychain() {
            return (try ClaudeParsing.parseCredentials(text), .keychain)
        }
        let path = defaultFilePath()
        if FileManager.default.fileExists(atPath: path) {
            return (try readFile(path), .file(path))
        }
        throw UsageError("No se encuentran las credenciales de Claude Code. Instalalo, ejecuta \"claude\" en la Terminal e inicia sesion con tu cuenta de Pro o Max.")
    }

    static func readFile(_ path: String) throws -> Credentials {
        guard let data = FileManager.default.contents(atPath: path),
              let text = String(data: data, encoding: .utf8) else {
            throw UsageError("No se puede leer \(path)")
        }
        return try ClaudeParsing.parseCredentials(text)
    }

    /// JSON de credenciales del Llavero, o nil si no esta.
    static func readKeychain() -> String? {
        // Primero con la cuenta del usuario (como lo guarda Claude Code); si no, cualquier cuenta.
        if let text = security(["find-generic-password", "-s", keychainService, "-a", NSUserName(), "-w"]) {
            return text
        }
        return security(["find-generic-password", "-s", keychainService, "-w"])
    }

    /// Ejecuta /usr/bin/security y devuelve su salida si termina bien.
    private static func security(_ arguments: [String]) -> String? {
        let exe = URL(fileURLWithPath: "/usr/bin/security")
        guard FileManager.default.isExecutableFile(atPath: exe.path) else { return nil }
        let process = Process()
        let out = Pipe()
        process.executableURL = exe
        process.arguments = arguments
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return nil
        }
        // Leer antes de esperar: si la salida llenara la tuberia, esperar primero bloquearia.
        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return nil }
        return text
    }
}
