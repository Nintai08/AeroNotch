// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "AeroNotch",
    platforms: [.macOS(.v26)],
    targets: [
        // Logique pure (quand s'agrandir, tailles, couleurs) : vérifiable sans écran.
        .target(name: "NotchCore"),
        .executableTarget(name: "AeroNotch", dependencies: ["NotchCore"]),
        // Vérifications de la logique (XCTest absent sans Xcode).
        .executableTarget(name: "CoreChecks", dependencies: ["NotchCore"]),
    ],
    swiftLanguageModes: [.v5]
)
