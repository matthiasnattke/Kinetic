// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Gestenwerk",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Gestenwerk", targets: ["Gestenwerk"]),
        .library(name: "GestenwerkCore", targets: ["GestenwerkCore"]),
    ],
    targets: [
        // Reine Logik ohne Systemzugriff: HID-Descriptor, Report-Dekodierung, Gesten, Bildschirm-Zuordnung.
        .target(name: "GestenwerkCore"),
        // Menüleisten-App: liest das Display über IOHIDManager und erzeugt macOS-Ereignisse.
        .executableTarget(
            name: "Gestenwerk",
            dependencies: ["GestenwerkCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "GestenwerkCoreTests",
            dependencies: ["GestenwerkCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
