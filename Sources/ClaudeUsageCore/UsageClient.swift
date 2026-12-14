import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Consulta /api/oauth/usage con el token de Claude Code (lo mismo que hace "/usage").
public struct UsageClient {
    public var session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func fetch(token: String) async throws -> ClaudeUsage {
        guard let url = URL(string: ClaudeParsing.usageURL) else {
            throw UsageError("URL no valida")
        }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(ClaudeParsing.betaHeader, forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("claude-usage-macos/1", forHTTPHeaderField: "User-Agent")

        let result: (Data, URLResponse)
        do {
            result = try await session.data(for: request)
        } catch let error as URLError {
            if error.code == .cancelled { throw error }
            throw UsageError("No se puede conectar con api.anthropic.com: \(error.localizedDescription)")
        }

        let (data, response) = result
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200:
            break
        case 401, 403:
            throw UsageError("Token de Claude Code no valido. Abre Claude Code para renovar la sesion.")
        case 429:
            throw UsageError("Demasiadas peticiones (429). Se reintentara en el siguiente ciclo.")
        default:
            throw UsageError("Error HTTP \(status)")
        }
        guard let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw UsageError("Respuesta no valida del servidor")
        }
        return try ClaudeParsing.parseUsage(json)
    }
}
