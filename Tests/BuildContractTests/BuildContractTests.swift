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

@testable import BuildContract

import Foundation
import Testing


@Suite struct BuildContractTests {

    private let buildId = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!

    @Test func platformRawValuesAreTheOnesTheServerStores() {
        #expect(BuildPlatform.allCases.map(\.rawValue).sorted() == [
            "android", "ios", "linux", "macos-spm", "macos-xcodebuild", "tvos", "visionos", "wasm", "watchos",
        ])
    }

    @Test func logKeyIsTheLogIdWithALogSuffix() {
        #expect(BuildStorageLayout.logKey(logId: buildId) == "11111111-2222-3333-4444-555555555555.log")
    }

    @Test func docsFolderIsLowercasedOwnerRepositoryAndPathEncodedReference() {
        #expect(BuildStorageLayout.docsFolder(owner: "Apple", repository: "Swift-Algorithms", reference: "1.2.0")
                == "apple/swift-algorithms/1.2.0")
        #expect(BuildStorageLayout.docsFolder(owner: "apple", repository: "swift-nio", reference: "Release/1.x")
                == "apple/swift-nio/release-1.x")
    }

    @Test func workflowIdIsTheBuildId() {
        #expect(BuildWorkflowInput.workflowId(buildId: buildId) == "11111111-2222-3333-4444-555555555555")
    }

    @Test func searchAttributeNamesAreStable() {
        #expect(BuildSearchAttribute.state == "BuildState")
        #expect(BuildSearchAttribute.platform == "BuildPlatform")
        #expect(BuildSearchAttribute.queue == "BuildQueue")
        #expect(BuildState.allCases.map(\.rawValue) == ["queued", "running", "reporting"])
    }

    @Test func routingUsesTheMappedQueueAndFallsBackToTheDefault() {
        let routing = BuildQueueRouting(defaultQueue: "spi-build", queues: [.iOS: "spi-build-macos"])
        #expect(routing.queue(for: .iOS) == "spi-build-macos")
        #expect(routing.queue(for: .linux) == "spi-build")
    }

    @Test func routingWithNoMappingSendsEverythingToTheDefaultQueue() {
        let routing = BuildQueueRouting(defaultQueue: "spi-build", queues: [:])
        #expect(BuildPlatform.allCases.allSatisfy { routing.queue(for: $0) == "spi-build" })
    }

    @Test func docsTargetAcceptsOnlyItsOwnBucketAndFolder() {
        let target = BuildWorkflowInput.DocsTarget(bucket: "spi-dev-docs", region: "us-west-2", folder: "apple/swift-nio/1.0.0")
        #expect(target.accepts(bucket: "spi-dev-docs", path: "apple/swift-nio/1.0.0"))
        #expect(!target.accepts(bucket: "spi-prod-docs", path: "apple/swift-nio/1.0.0"))
        #expect(!target.accepts(bucket: "spi-dev-docs", path: "apple/swift-nio/2.0.0"))
        #expect(!target.accepts(bucket: "spi-dev-docs", path: "../other"))
    }

    @Test func workflowInputRoundTripsThroughJSON() throws {
        let input = BuildWorkflowInput.sample(buildId: buildId)
        let data = try JSONEncoder().encode(input)
        #expect(try JSONDecoder().decode(BuildWorkflowInput.self, from: data) == input)
    }

    @Test func workflowInputJSONShapeIsStable() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let json = try String(decoding: encoder.encode(BuildWorkflowInput.sample(buildId: buildId)), as: UTF8.self)
        #expect(json == BuildWorkflowInput.sampleJSON)
    }

    @Test func workflowInputIgnoresFieldsAddedByANewerServer() throws {
        let json = BuildWorkflowInput.sampleJSON.replacingOccurrences(of: #"{"buildId""#, with: #"{"addedLater":true,"buildId""#)
        let input = try JSONDecoder().decode(BuildWorkflowInput.self, from: Data(json.utf8))
        #expect(input == BuildWorkflowInput.sample(buildId: buildId))
    }
}


private extension BuildWorkflowInput {
    static func sample(buildId: UUID) -> Self {
        .init(buildId: buildId,
              versionId: UUID(uuidString: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")!,
              cloneURL: "https://github.com/apple/swift-nio.git",
              reference: "1.0.0",
              owner: "apple",
              repository: "swift-nio",
              packageName: "swift-nio",
              platform: .linux,
              swiftVersion: .init(major: 6, minor: 1),
              isDocBuild: true,
              timeoutMinutes: 15,
              logTarget: .init(bucket: "spi-dev-logs", region: "us-west-2", key: "\(buildId.uuidString).log"),
              docsTarget: .init(bucket: "spi-dev-docs", region: "us-west-2", folder: "apple/swift-nio/1.0.0"))
    }

    static let sampleJSON = #"{"buildId":"11111111-2222-3333-4444-555555555555","cloneURL":"https://github.com/apple/swift-nio.git","docsTarget":{"bucket":"spi-dev-docs","folder":"apple/swift-nio/1.0.0","region":"us-west-2"},"isDocBuild":true,"logTarget":{"bucket":"spi-dev-logs","key":"11111111-2222-3333-4444-555555555555.log","region":"us-west-2"},"owner":"apple","packageName":"swift-nio","platform":"linux","reference":"1.0.0","repository":"swift-nio","swiftVersion":{"major":6,"minor":1},"timeoutMinutes":15,"versionId":"AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE"}"#
}
