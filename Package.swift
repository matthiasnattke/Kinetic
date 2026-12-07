// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Kinetik",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Kinetik", targets: ["Kinetik"]),
        .library(name: "KinetikCore", targets: ["KinetikCore"]),
    ],
    targets: [
        // Reine Logik ohne Systemzugriff: HID-Descriptor, Report-Dekodierung, Gesten, Bildschirm-Zuordnung.
        .target(name: "KinetikCore"),
        // Menüleisten-App: liest das Display über IOHIDManager und erzeugt macOS-Ereignisse.
        .executableTarget(
            name: "Kinetik",
            dependencies: ["KinetikCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "KinetikCoreTests",
            dependencies: ["KinetikCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
