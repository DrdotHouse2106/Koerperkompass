// swift-tools-version:5.9
// Tests für die reine Rechenlogik der App (Koerperkompass/Kern) – laufen ohne Xcode, auch unter Linux:
//   swift test --package-path app/KernTests
// Der Ordner gehört nicht zum Xcode-Projekt; die Dateien unter Kern werden von der App ganz normal mitübersetzt.
import PackageDescription

let package = Package(
    name: "Kern",
    targets: [
        .target(name: "Kern", path: "Sources/Kern"),  // Verweis auf ../Koerperkompass/Kern
        .testTarget(name: "KernTests", dependencies: ["Kern"]),
    ]
)
