// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TouchBridge",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "TouchBridge", targets: ["TouchBridge"]),
        .library(name: "TouchBridgeCore", targets: ["TouchBridgeCore"]),
    ],
    targets: [
        // Reine Logik ohne Systemzugriff: HID-Descriptor, Report-Dekodierung, Gesten, Bildschirm-Zuordnung.
        .target(name: "TouchBridgeCore"),
        // Menüleisten-App: liest das Display über IOHIDManager und erzeugt macOS-Ereignisse.
        .executableTarget(
            name: "TouchBridge",
            dependencies: ["TouchBridgeCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "TouchBridgeCoreTests",
            dependencies: ["TouchBridgeCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
