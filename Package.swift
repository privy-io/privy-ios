// swift-tools-version: 6.0
// Source manifest distributed from privy-io/privy-ios. Keep the Factory requirement
// in step with the Xcode project used to build the binary fallback.

import PackageDescription

let package = Package(
    name: "PrivySDK",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "PrivySDK", targets: ["PrivySDK"]),
        // The product name consumers of the public privy-io/privy-ios package depend on.
        .library(name: "Privy", targets: ["PrivySDK"]),
    ],
    dependencies: [
        // Both Factory majors are accepted. Host apps often depend on Factory themselves, and
        // SwiftPM resolves one version for the whole app, so a single-major requirement would
        // lock out apps on the other major. PrivySDK must only use FactoryKit API that both
        // majors share; the factory-compatibility workflow builds against each.
        .package(url: "https://github.com/hmlongco/Factory", "2.5.3" ..< "4.0.0"),
    ],
    targets: [
        .target(
            name: "PrivySDK",
            dependencies: [
                .product(name: "FactoryKit", package: "Factory"),
            ],
            path: "PrivySDK",
            exclude: ["PrivySDK.h"],
            resources: [.copy("PrivacyInfo.xcprivacy")]
        ),
    ]
)
