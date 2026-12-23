// swift-tools-version: 6.2

import PackageDescription

let package = Package(
  name: "VoiceCoach",
  platforms: [.macOS(.v26), .iOS(.v26)],
  products: [
    .library(name: "VoiceCoachCore", targets: ["VoiceCoachCore"]),
    .library(name: "VoiceCoachSession", targets: ["VoiceCoachSession"]),
    .executable(name: "VoiceCoachSelfTest", targets: ["VoiceCoachSelfTest"]),
  ],
  targets: [
    .target(name: "VoiceCoachCore"),
    .target(
      name: "VoiceCoachSession",
      dependencies: ["VoiceCoachCore"]
    ),
    .executableTarget(
      name: "VoiceCoachSelfTest",
      dependencies: ["VoiceCoachCore", "VoiceCoachSession"]
    ),
    .testTarget(
      name: "VoiceCoachCoreTests",
      dependencies: ["VoiceCoachCore"]
    ),
    .testTarget(
      name: "VoiceCoachSessionTests",
      dependencies: ["VoiceCoachCore", "VoiceCoachSession"]
    ),
  ]
)

// The Mac app. Linux builds only the shared code and its tests.
#if os(macOS)
  package.products.append(.executable(name: "VoiceCoachApp", targets: ["VoiceCoachApp"]))
  package.dependencies.append(
    .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.0"))
  package.targets += [
    .executableTarget(
      name: "VoiceCoachApp",
      dependencies: [
        "VoiceCoachCore", "VoiceCoachSession",
        .product(name: "Sparkle", package: "Sparkle"),
      ],
      linkerSettings: [
        .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
      ]
    ),
    .testTarget(
      name: "VoiceCoachAppTests",
      dependencies: ["VoiceCoachApp", "VoiceCoachCore", "VoiceCoachSession"]
    ),
  ]
#endif
