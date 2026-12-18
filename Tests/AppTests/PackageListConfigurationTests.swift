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

@testable import App

import Dependencies
import Fluent
import Foundation
import Logging
import Testing
import Vapor


extension AllTests.PackageListConfigurationTests {

    private func environmentClient(_ environment: [String: String]) -> EnvironmentClient {
        EnvironmentClient.live(configuration: { .environmentOnly(environment) })
    }

    @Test func noURLsAreConfiguredByDefault() {
        #expect(environmentClient([:]).packageListUrls() == [])
    }

    @Test func theURLsCanComeFromAJSONArrayInTheEnvironment() {
        let client = environmentClient([
            "PACKAGE_LIST_URLS": #"["https://github.com/apple/swift-nio.git", "https://github.com/vapor/vapor.git"]"#,
        ])
        #expect(client.packageListUrls() == [
            URL(string: "https://github.com/apple/swift-nio.git")!,
            URL(string: "https://github.com/vapor/vapor.git")!,
        ])
    }

    @Test func aBuildThatDoesNotAllowTheOverrideIgnoresTheConfiguredList() {
        let client = EnvironmentClient.live(
            configuration: { .environmentOnly(["PACKAGE_LIST_URLS": #"["https://github.com/apple/swift-nio.git"]"#]) },
            allowsPackageListOverride: false
        )
        #expect(client.packageListUrls() == [])
    }

    @Test func aBuildThatAllowsTheOverrideUsesTheConfiguredList() {
        let client = EnvironmentClient.live(
            configuration: { .environmentOnly(["PACKAGE_LIST_URLS": #"["https://github.com/apple/swift-nio.git"]"#]) },
            allowsPackageListOverride: true
        )
        #expect(client.packageListUrls() == [URL(string: "https://github.com/apple/swift-nio.git")!])
    }

    @Test func onlyADebugBuildAllowsTheOverrideByDefault() {
        #if DEBUG
        #expect(EnvironmentClient.allowsPackageListOverrideInThisBuild)
        #else
        #expect(!EnvironmentClient.allowsPackageListOverrideInThisBuild)
        #endif
    }

    @Test func blankEntriesAreDropped() {
        let client = environmentClient(["PACKAGE_LIST_URLS": #"["", "https://github.com/apple/swift-nio.git"]"#])
        #expect(client.packageListUrls() == [URL(string: "https://github.com/apple/swift-nio.git")!])
    }

    @Test func theURLsCanComeFromAConfigFile() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("spi-config-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("config.json")
        try #"{"packageList": {"urls": ["https://github.com/apple/swift-nio.git"]}}"#.write(to: file, atomically: true, encoding: .utf8)
        let configuration = try await AppConfiguration.load(environment: ["CONFIG_FILES": file.path], logger: Logger(label: "test"))
        #expect(EnvironmentClient.live(configuration: { configuration }).packageListUrls()
                == [URL(string: "https://github.com/apple/swift-nio.git")!])
    }

    @Test func aConfiguredListIsTheWholePackageListAndNeedsNoNetwork() async throws {
        let urls = ["https://github.com/apple/swift-nio.git", "https://github.com/vapor/vapor.git"].compactMap(URL.init(string:))
        try await withSPIApp { app in
            try await withDependencies {
                $0.environment.packageListUrls = { urls }
                $0.packageListRepository = PackageListRepositoryClient.liveValue
            } operation: {
                @Dependency(\.packageListRepository) var repository
                let packageList = try await repository.fetchPackageList(app.client)
                let denyList = try await repository.fetchPackageDenyList(app.client)
                let collections = try await repository.fetchCustomCollections(app.client)
                #expect(packageList == urls)
                #expect(denyList == [])
                #expect(collections.isEmpty)
            }
        }
    }

    @Test func reconcileMakesTheDatabaseHoldExactlyTheConfiguredPackages() async throws {
        let urls = ["https://github.com/apple/swift-nio.git", "https://github.com/vapor/vapor.git"].compactMap(URL.init(string:))
        try await withSPIApp { app in
            try await Package(url: URL(string: "https://github.com/someone/left-over.git")!, processingStage: .reconciliation).save(on: app.db)
            try await withDependencies {
                $0.environment.packageListUrls = { urls }
                $0.packageListRepository = PackageListRepositoryClient.liveValue
            } operation: {
                try await reconcile(client: app.client, database: app.db)
            }
            let stored = try await Package.query(on: app.db).all().map(\.url).sorted()
            #expect(stored == urls.map(\.absoluteString).sorted())
        }
    }

    @Test func reconcileLogsHowManyPackagesItWillAddAndDelete() async throws {
        let urls = ["https://github.com/apple/swift-nio.git"].compactMap(URL.init(string:))
        let capturingLogger: CapturingLogger = {
            var logger = CapturingLogger()
            logger.logLevel = .debug
            return logger
        }()
        try await withSPIApp { app in
            try await Package(url: URL(string: "https://github.com/someone/left-over-1.git")!, processingStage: .reconciliation).save(on: app.db)
            try await Package(url: URL(string: "https://github.com/someone/left-over-2.git")!, processingStage: .reconciliation).save(on: app.db)
            try await withDependencies {
                $0.environment.packageListUrls = { urls }
                $0.packageListRepository = PackageListRepositoryClient.liveValue
                $0.logger = .testLogger(capturingLogger)
            } operation: {
                try await reconcile(client: app.client, database: app.db)
            }
        }
        let debugMessages = capturingLogger.logs.value.filter { $0.level == .debug }.map(\.message)
        #expect(debugMessages.contains("Reconciling: 1 packages to add, 2 to delete"))
    }

}
