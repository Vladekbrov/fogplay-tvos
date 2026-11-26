// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FogPlay",
    platforms: [
        .tvOS(.v17), .iOS(.v16), .macOS(.v13)
    ],
    products: [
        .library(name: "FogPlayCore", targets: ["FogPlayCore"]),
        .library(name: "FogPlayNet", targets: ["FogPlayNet"])
    ],
    targets: [
        // Чистая логика протокола: STOMP, SDP, ввод, стейт-машина сессии, API-модели.
        // Зависит только от Foundation — собирается и тестируется везде,
        // включая Windows/Linux (CI) и macOS.
        .target(name: "FogPlayCore"),

        // Транспорт: URLSession / URLSessionWebSocketTask / Keychain.
        // Компилируется только на платформах Apple (tvOS/iOS/macOS).
        .target(name: "FogPlayNet", dependencies: ["FogPlayCore"]),

        // Тесты зависят только от ядра: транспорт и WebRTC подменяются фейками,
        // поэтому `swift test` работает и на Windows без сети.
        .testTarget(name: "FogPlayCoreTests", dependencies: ["FogPlayCore"])
    ]
)