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

import BuildContract
import Dependencies
import Fluent
import Foundation
import Testing
import Vapor


extension AllTests.TemporalBuildTriggerTests {

    private static let settings = TemporalSettings(host: "temporal", port: 7233, namespace: "spi",
                                                   serverTaskQueue: "spi-server", defaultBuildTaskQueue: "spi-build",
                                                   buildTaskQueues: ["ios": "spi-build-mac"], uiURL: "https://ui.example.com")

    private func withTemporal<T>(settings: TemporalSettings? = settings,
                                 _ operation: () async throws -> T) async throws -> T {
        try await withDependencies {
            $0.environment.buildBackend = { .temporal }
            $0.environment.temporalSettings = { settings }
            $0.environment.awsBuildLogsBucket = { "logs-bucket" }
            $0.environment.awsBuildLogsBucketRegion = { "us-west-2" }
            $0.environment.awsDocsBucket = { "docs-bucket" }
            $0.environment.awsDocsBucketRegion = { "us-west-2" }
            $0.environment.awsRegion = { "us-east-2" }
            $0.environment.buildTimeout = { 10 }
            $0.uuid = .constant(.id0)
        } operation: {
            try await operation()
        }
    }

    @Test func theWorkflowInputCarriesTheBuildAndItsTargets() async throws {
        let input = try await withTemporal {
            try TemporalBuild.workflowInput(buildId: .id1, versionId: .id2,
                                            cloneURL: "https://github.com/Apple/Swift-NIO.git",
                                            reference: .tag(2, 3, 4), platform: .iOS, swiftVersion: .v1, isDocBuild: false)
        }
        #expect(input == BuildWorkflowInput(
            buildId: .id1, versionId: .id2, cloneURL: "https://github.com/Apple/Swift-NIO.git", reference: "2.3.4",
            owner: "Apple", repository: "Swift-NIO", packageName: "Swift-NIO", platform: "ios",
            swiftVersion: "\(SwiftVersion.v1.major).\(SwiftVersion.v1.minor)", timeoutMinutes: 10,
            logTarget: .init(bucket: "logs-bucket", region: "us-west-2", key: "\(UUID.id0.uuidString).log"),
            docsTarget: .init(bucket: "docs-bucket", region: "us-west-2", folder: "apple/swift-nio/2.3.4")))
    }

    @Test func aDocBuildGetsFiveMoreMinutes() async throws {
        let input = try await withTemporal {
            try TemporalBuild.workflowInput(buildId: .id1, versionId: .id2, cloneURL: "https://github.com/a/b.git",
                                            reference: .branch("main"), platform: .linux, swiftVersion: .v1, isDocBuild: true)
        }
        #expect(input.timeoutMinutes == 15)
    }

    @Test func theDocsFolderMatchesWhereTheServerReadsDocumentation() async throws {
        let input = try await withTemporal {
            try TemporalBuild.workflowInput(buildId: .id1, versionId: .id2, cloneURL: "https://github.com/a/b",
                                            reference: .branch("Release/1.x"), platform: .linux, swiftVersion: .v1, isDocBuild: true)
        }
        #expect(input.docsTarget.folder == "a/b/release-1.x")
    }

    @Test func bucketRegionsFallBackToTheGeneralRegion() async throws {
        let input = try await withDependencies {
            $0.environment.awsBuildLogsBucket = { "logs-bucket" }
            $0.environment.awsBuildLogsBucketRegion = { nil }
            $0.environment.awsDocsBucket = { "docs-bucket" }
            $0.environment.awsDocsBucketRegion = { nil }
            $0.environment.awsRegion = { "eu-west-1" }
            $0.environment.buildTimeout = { 10 }
            $0.uuid = .constant(.id0)
        } operation: {
            try TemporalBuild.workflowInput(buildId: .id1, versionId: .id2, cloneURL: "https://github.com/a/b.git",
                                            reference: .branch("main"), platform: .linux, swiftVersion: .v1, isDocBuild: false)
        }
        #expect(input.logTarget.region == "eu-west-1")
        #expect(input.docsTarget.region == "eu-west-1")
    }

    @Test func aMissingBucketIsAConfigurationError() async throws {
        await #expect(throws: TemporalBuildError.missingConfiguration("AWS_BUILD_LOGS_BUCKET")) {
            try withDependencies {
                $0.environment.awsBuildLogsBucket = { nil }
                $0.environment.awsDocsBucket = { "docs-bucket" }
                $0.environment.buildTimeout = { 10 }
                $0.uuid = .constant(.id0)
            } operation: {
                try TemporalBuild.workflowInput(buildId: .id1, versionId: .id2, cloneURL: "https://github.com/a/b.git",
                                                reference: .branch("main"), platform: .linux, swiftVersion: .v1, isDocBuild: false)
            }
        }
        await #expect(throws: TemporalBuildError.missingConfiguration("AWS_DOCS_BUCKET")) {
            try withDependencies {
                $0.environment.awsBuildLogsBucket = { "logs-bucket" }
                $0.environment.awsDocsBucket = { nil }
                $0.environment.buildTimeout = { 10 }
                $0.uuid = .constant(.id0)
            } operation: {
                try TemporalBuild.workflowInput(buildId: .id1, versionId: .id2, cloneURL: "https://github.com/a/b.git",
                                                reference: .branch("main"), platform: .linux, swiftVersion: .v1, isDocBuild: false)
            }
        }
    }

    @Test func pendingBuildsAreTheQueuedWorkflows() async throws {
        let asked = QueueIsolated<[BuildState]>([])
        let count = try await withTemporal {
            try await withDependencies {
                $0.workflowClient.countBuilds = { state in asked.withValue { $0.append(state) }; return 7 }
            } operation: {
                try await BuildSystemClient.liveValue.getStatusCount(.pending)
            }
        }
        #expect(count == 7)
        #expect(asked.value == [.queued])
    }

    @Test func runningBuildsAreTheRunningWorkflows() async throws {
        let asked = QueueIsolated<[BuildState]>([])
        let count = try await withTemporal {
            try await withDependencies {
                $0.workflowClient.countBuilds = { state in asked.withValue { $0.append(state) }; return 3 }
            } operation: {
                try await BuildSystemClient.liveValue.getStatusCount(.running)
            }
        }
        #expect(count == 3)
        #expect(asked.value == [.running])
    }

    @Test func otherGitlabStatusesCountAsNone() async throws {
        let count = try await withTemporal {
            try await withDependencies {
                $0.workflowClient.countBuilds = { _ in 99 }
            } operation: {
                try await BuildSystemClient.liveValue.getStatusCount(.failed)
            }
        }
        #expect(count == 0)
    }

    @Test func theBuildRowExistsWhenTheWorkflowStarts() async throws {
        let rowsAtStart = QueueIsolated<[Int]>([])
        try await withSPIApp { app in
            let versionId = try await saveVersion(on: app.db)
            let triggers = try #require([BuildTriggerInfo(versionId: versionId, buildPairs: [BuildPair(.linux, .v1)])].compactMap { $0 }.first)
            try await withTemporal {
                try await withDependencies {
                    $0.workflowClient.startBuild = { input, _ in
                        let count = try await Build.query(on: app.db).filter(\.$id == input.buildId).count()
                        rowsAtStart.withValue { $0.append(count) }
                    }
                } operation: {
                    try await triggerBuildsUnchecked(on: app.db, triggers: [triggers])
                }
            }
            #expect(rowsAtStart.value == [1])
            let builds = try await Build.query(on: app.db).all()
            #expect(builds.count == 1)
            #expect(builds.first?.status == .triggered)
            #expect(builds.first?.jobUrl == "https://ui.example.com/namespaces/spi/workflows/\(try #require(builds.first?.id).uuidString)")
        }
    }

    @Test func theWorkflowGoesToTheQueueOfItsPlatform() async throws {
        let started = QueueIsolated<[String: String]>([:])
        try await withSPIApp { app in
            let versionId = try await saveVersion(on: app.db)
            let info = try #require(BuildTriggerInfo(versionId: versionId, buildPairs: [BuildPair(.iOS, .v1), BuildPair(.linux, .v1)]))
            try await withTemporal {
                try await withDependencies {
                    $0.workflowClient.startBuild = { input, queue in started.withValue { $0[input.platform] = queue } }
                } operation: {
                    try await triggerBuildsUnchecked(on: app.db, triggers: [info])
                }
            }
        }
        #expect(started.value == ["ios": "spi-build-mac", "linux": "spi-build"])
    }

    @Test func aWorkflowThatFailsToStartLeavesNoBuildRow() async throws {
        struct StartFailed: Error {}
        try await withSPIApp { app in
            let versionId = try await saveVersion(on: app.db)
            let info = try #require(BuildTriggerInfo(versionId: versionId, buildPairs: [BuildPair(.linux, .v1)]))
            try await withTemporal {
                try await withDependencies {
                    $0.workflowClient.startBuild = { _, _ in throw StartFailed() }
                } operation: {
                    try await triggerBuildsUnchecked(on: app.db, triggers: [info])
                }
            }
            #expect(try await Build.query(on: app.db).count() == 0)
        }
    }

    @Test func anExistingBuildForThePairIsReplaced() async throws {
        let started = QueueIsolated<[Build.Id]>([])
        try await withSPIApp { app in
            let versionId = try await saveVersion(on: app.db)
            let oldId = UUID()
            try await Build(id: oldId, versionId: versionId, jobUrl: "old", platform: .linux, status: .triggered,
                            swiftVersion: .v1).create(on: app.db)
            let info = try #require(BuildTriggerInfo(versionId: versionId, buildPairs: [BuildPair(.linux, .v1)]))
            try await withTemporal {
                try await withDependencies {
                    $0.workflowClient.startBuild = { input, _ in started.withValue { $0.append(input.buildId) } }
                } operation: {
                    try await triggerBuildsUnchecked(on: app.db, triggers: [info])
                }
            }
            let ids = try await Build.query(on: app.db).all().compactMap(\.id)
            #expect(ids == started.value)
            #expect(!ids.contains(oldId))
        }
    }

    @Test func withoutTemporalSettingsTriggeringFailsLoudly() async throws {
        try await withSPIApp { app in
            let versionId = try await saveVersion(on: app.db)
            let info = try #require(BuildTriggerInfo(versionId: versionId, buildPairs: [BuildPair(.linux, .v1)]))
            try await withTemporal(settings: nil) {
                await #expect(throws: TemporalBuildError.notConfigured) {
                    try await triggerBuildsUnchecked(on: app.db, triggers: [info])
                }
            }
            #expect(try await Build.query(on: app.db).count() == 0)
        }
    }

    private func saveVersion(on database: Database) async throws -> Version.Id {
        let package = Package(id: UUID(), url: "https://github.com/apple/swift-nio.git")
        try await package.save(on: database)
        let version = try Version(id: UUID(), package: package, latest: .defaultBranch, reference: .branch("main"))
        try await version.save(on: database)
        return try version.requireID()
    }
}
