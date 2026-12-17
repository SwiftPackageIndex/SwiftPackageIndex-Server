// swift-tools-version:6.1

// Copyright Dave Verwer, Sven A. Schmidt, and other contributors.
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import PackageDescription

let package = Package(
    name: "SPI-Server",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "Run", targets: ["Run"]),
        .library(name: "Authentication", targets: ["Authentication"]),
        .library(name: "S3Store", targets: ["S3Store"]),
    ],
    dependencies: [
        // 2026-11-10 sas: Pinning swift-async-algorithms to 1.1.3 to fix:
        // error: 'swift-async-algorithms': product 'BasicContainers' required by package 'swift-async-algorithms' target 'AsyncStreaming' not found in package 'swift-collections'.
        .package(url: "https://github.com/apple/swift-async-algorithms.git", exact: "1.1.3"),
        .package(url: "https://github.com/apple/swift-configuration.git", from: "1.2.0"),
        .package(url: "https://github.com/apple/swift-temporal-sdk.git", from: "1.2.0"),
        .package(url: "https://github.com/grpc/grpc-swift-nio-transport.git", from: "2.0.0"),
        .package(url: "https://github.com/apple/swift-system.git", from: "1.4.0"),
        .package(url: "https://github.com/JohnSundell/Ink.git", from: "0.5.1"),
        .package(url: "https://github.com/swift-server/swift-prometheus.git", from: "1.0.0"),
        .package(url: "https://github.com/SwiftPackageIndex/Plot.git", branch: "main"),
        .package(url: "https://github.com/SwiftPackageIndex/CanonicalPackageURL.git", from: "1.0.0"),
        .package(url: "https://github.com/SwiftPackageIndex/DependencyResolution.git", from: "1.1.2"),
        .package(url: "https://github.com/SwiftPackageIndex/SPIManifest.git", from: "1.14.0"),
        .package(url: "https://github.com/SwiftPackageIndex/SemanticVersion.git", from: "0.3.0"),
        .package(url: "https://github.com/SwiftPackageIndex/ShellOut.git", from: "3.3.0"),
        spiSpbsContract,
        .package(url: "https://github.com/SwiftPackageIndex/swift-package-manager.git", branch: "release/6.4.3"),
        .package(url: "https://github.com/pointfreeco/swift-custom-dump.git", from: "1.0.0"),
        .package(url: "https://github.com/pointfreeco/swift-dependencies", from: "1.8.0"),
        // Enabled everywhere so SwiftPM keeps OpenCombine in the resolved graph on macOS too, as on Linux, where the
        // trait is on by default. It is only linked on Linux and Android, so macOS builds are unchanged.
        .package(url: "https://github.com/pointfreeco/combine-schedulers", from: "1.0.2", traits: ["OpenCombineSchedulers"]),
        .package(url: "https://github.com/pointfreeco/swift-parsing.git", from: "0.12.0"),
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing.git", from: "1.11.1"),
        .package(url: "https://github.com/scinfu/SwiftSoup.git", from: "2.3.2"),
        .package(url: "https://github.com/soto-project/soto.git", from: "6.0.0"),
        .package(url: "https://github.com/vapor-community/soto-cognito-authentication.git", from: "4.0.0"),
        .package(url: "https://github.com/vapor/fluent-postgres-driver.git", from: "2.0.0"),
        .package(url: "https://github.com/vapor/fluent.git", from: "4.0.0"),
        .package(url: "https://github.com/vapor/jwt-kit.git", from: "4.13.0"),
        .package(url: "https://github.com/vapor/redis.git", from: "4.0.0"),
        // 2026-11-10 sas: Pinning vapor to 4.118.0 to fix:
        // error: cannot find type 'ValidatedCertificateChain' in scope
        .package(url: "https://github.com/vapor/vapor.git", exact: "4.118.0"),
    ],
    targets: [
        .executableTarget(name: "Run", dependencies: ["App"]),
        .target(name: "App",
                dependencies: [
                    .target(name: "Authentication"),
                    .target(name: "S3Store"),
                    .product(name: "BuildContract", package: "spi-spbs-contract"),
                    .product(name: "Configuration", package: "swift-configuration"),
                    .product(name: "Temporal", package: "swift-temporal-sdk"),
                    .product(name: "GRPCNIOTransportHTTP2Posix", package: "grpc-swift-nio-transport"),
                    .product(name: "Ink", package: "Ink"),
                    .product(name: "Plot", package: "Plot"),
                    .product(name: "SwiftPrometheus", package: "swift-prometheus"),
                    .product(name: "SPIManifest", package: "SPIManifest"),
                    .product(name: "SemanticVersion", package: "SemanticVersion"),
                    .product(name: "SwiftSoup", package: "SwiftSoup"),
                    .product(name: "SystemPackage", package: "swift-system"),
                    .product(name: "CanonicalPackageURL", package: "CanonicalPackageURL"),
                    .product(name: "CustomDump", package: "swift-custom-dump"),
                    .product(name: "Dependencies", package: "swift-dependencies"),
                    .product(name: "DependenciesMacros", package: "swift-dependencies"),
                    .product(name: "DependencyResolution", package: "DependencyResolution"),
                    .product(name: "Fluent", package: "fluent"),
                    .product(name: "FluentPostgresDriver", package: "fluent-postgres-driver"),
                    .product(name: "Parsing", package: "swift-parsing"),
                    .product(name: "Redis", package: "redis"),
                    .product(name: "ShellOut", package: "ShellOut"),
                    .product(name: "SwiftPMDataModel-auto", package: "swift-package-manager"),
                    .product(name: "SwiftPMPackageCollections", package: "swift-package-manager"),
                    .product(name: "Vapor", package: "vapor"),
                    .product(name: "SotoCognitoAuthentication", package: "soto-cognito-authentication"),
                    .product(name: "SotoS3", package: "soto"),
                    .product(name: "JWTKit", package: "jwt-kit")
                ],
                swiftSettings: swiftSettings),
        .target(name: "S3Store",
                dependencies: [
                    .product(name: "SotoS3", package: "soto"),
                ],
                swiftSettings: swiftSettings),
        .target(name: "Authentication",
                dependencies: [
                    .product(name: "JWTKit", package: "jwt-kit")
                ],
                swiftSettings: swiftSettings),
        .testTarget(name: "AppTests",
                    dependencies: [
                        .product(name: "DependenciesTestSupport", package: "swift-dependencies"),
                        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
                        .product(name: "InlineSnapshotTesting", package: "swift-snapshot-testing"),
                        .product(name: "VaporTesting", package: "vapor"),
                        .target(name: "App"),
                        .product(name: "BuildContract", package: "spi-spbs-contract"),
                    ],
                    exclude: ["__Snapshots__", "Fixtures"],
                    swiftSettings: swiftSettings),
        .testTarget(name: "AuthenticationTests",
                    dependencies: [
                        .target(name: "Authentication"),
                    ],
                    swiftSettings: swiftSettings),
        .testTarget(name: "S3StoreTests",
                    dependencies: [
                        .target(name: "S3Store"),
                    ],
                    swiftSettings: swiftSettings)
    ],
    swiftLanguageModes: [.v6]
)

var swiftSettings: [SwiftSetting] { [] }

var spiSpbsContract: Package.Dependency {
    guard let path = Context.environment["SPI_SPBS_CONTRACT_PATH"], !path.isEmpty else {
        return .package(url: "https://github.com/SwiftPackageIndex/spi-spbs-contract.git", from: "0.2.0")
    }
    return .package(path: path)
}
