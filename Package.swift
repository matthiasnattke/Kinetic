// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Kinetic",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Kinetic", targets: ["Kinetic"]),
        .library(name: "KineticCore", targets: ["KineticCore"]),
    ],
    targets: [
        // Reine Logik ohne Systemzugriff: HID-Descriptor, Report-Dekodierung, Gesten, Bildschirm-Zuordnung.
        .target(name: "KineticCore"),
        // Menüleisten-App: liest das Display über IOHIDManager und erzeugt macOS-Ereignisse.
        .executableTarget(
            name: "Kinetic",
            dependencies: ["KineticCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "KineticCoreTests",
            dependencies: ["KineticCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
