// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SquaredFocus",
    platforms: [.macOS(.v15)],
    targets: [
        // Reglas y datos, sin interfaz: es lo que comprueban las pruebas.
        .target(name: "Nucleo"),
        .executableTarget(name: "SquaredFocus", dependencies: ["Nucleo"]),
        .testTarget(name: "NucleoTests", dependencies: ["Nucleo"]),
    ]
)
