// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ClaudeUsage",
    platforms: [.macOS(.v13)],
    targets: [
        // Logica sin interfaz: credenciales, parseo, formato y cliente HTTP.
        .target(name: "ClaudeUsageCore"),
        // App de barra de menus (SwiftUI).
        .executableTarget(name: "ClaudeUsage", dependencies: ["ClaudeUsageCore"]),
        // Pruebas de la logica como ejecutable: no necesitan XCTest ni Xcode completo.
        //   swift run ClaudeUsageChecks
        .executableTarget(name: "ClaudeUsageChecks", dependencies: ["ClaudeUsageCore"]),
    ]
)
