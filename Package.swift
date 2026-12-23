// swift-tools-version:5.5

import PackageDescription

let package = Package(
    name: "AppsFlyerAdobeAEPExtension",
    platforms: [
        .iOS(.v12)
    ],
    products: [
        .library(
            name: "AppsFlyerAdobeAEPExtension",
            targets: ["AppsFlyerAdobeAEPExtension"])
    ],
    dependencies: [
        .package(name: "AppsFlyerLib", url: "https://github.com/AppsFlyerSDK/AppsFlyerFramework-Static.git", .exact("7.1.0")),
        .package(url: "https://github.com/adobe/aepsdk-core-ios.git", .upToNextMajor(from: "5.0.0")),
        .package(url: "https://github.com/adobe/aepsdk-edge-ios.git", .upToNextMajor(from: "5.0.0"))
    ],
    targets: [
        .target(
            name: "AppsFlyerAdobeAEPExtension",
            dependencies: [
                .product(name: "AEPCore", package: "aepsdk-core-ios"),
                .product(name: "AEPServices", package: "aepsdk-core-ios"),
                .product(name: "AEPEdge", package: "aepsdk-edge-ios"),
                .product(name: "AppsFlyerLib-Static", package: "AppsFlyerLib")
            ],
            path: "AppsFlyerAdobeExtension/Sources/"),
        .testTarget(
            name: "AppsFlyerAdobeExtensionTests",
            dependencies: ["AppsFlyerAdobeAEPExtension"],
            path: "AppsFlyerAdobeExtension/Tests/")
    ]
)
