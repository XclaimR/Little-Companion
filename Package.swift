// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LittleCompanion",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "PetCore"), // behaviour engine: no AppKit, deterministic given a seed
        .target(name: "PetCanvas"), // the Windows app's drawing: the bit of Core Animation the views use, in software
        .executableTarget(name: "LittleCompanion", dependencies: ["PetCore", .target(name: "PetCanvas", condition: .when(platforms: [.windows]))], resources: [.copy("Resources/ollie.png"), .copy("Resources/biscuit.png"), .copy("Resources/mochi.png"), .copy("Resources/bean.png"), .copy("Resources/pepper.png"), .copy("Resources/mango.png"), .copy("Resources/pearl.png"), .copy("Resources/kiwi.png"), .copy("Resources/sunny.png"), .copy("Resources/moth.png"), .copy("Resources/pip.png"), .copy("Resources/hedwig.png"), .copy("Resources/bramble.png"), .copy("Resources/miso.png"), .copy("Resources/inky.png"), .copy("Resources/clover.png"), .copy("Resources/earl.png"), .copy("Resources/zest.png"), .copy("Resources/rumble.png"), .copy("Resources/gremlin.png"), .copy("Resources/disco.png"), .copy("Resources/duchess.png"), .copy("Resources/objects.png"), .copy("Resources/objects.json"), .copy("Resources/garden.png"), .copy("Resources/garden.json")]),
        .executableTarget(name: "simrun", dependencies: ["PetCore"]),
        .testTarget(name: "PetCoreTests", dependencies: ["PetCore"]),
        .testTarget(name: "PetCanvasTests", dependencies: ["PetCanvas", "PetCore"]),
    ]
)
