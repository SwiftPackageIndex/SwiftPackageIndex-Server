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

import Configuration
import Foundation
import Logging
import Testing


extension AllTests.TemporalConfigurationTests {

    private func reader(_ environment: [String: String]) -> ConfigReader {
        AppConfiguration.environmentOnly(environment).reader
    }

    private func reader(values: [String: String]) -> ConfigReader {
        let provider = InMemoryProvider(values: Dictionary(uniqueKeysWithValues: values.map { key, value in
            (AbsoluteConfigKey(key.split(separator: ".").map(String.init)), ConfigValue(.string(value), isSecret: false))
        }))
        return ConfigReader(provider: provider)
    }

    @Test func defaults() {
        let reader = reader([:])
        #expect(reader.string(ConfigKeys.Builds.backend) == "gitlab")
        #expect(reader.int(ConfigKeys.Builds.pipelineLimit) == 200)
        #expect(reader.string(ConfigKeys.Temporal.host) == nil)
        #expect(reader.string(ConfigKeys.Temporal.uiUrl) == nil)
        #expect(reader.int(ConfigKeys.Temporal.port) == 7233)
        #expect(reader.string(ConfigKeys.Temporal.namespace) == "spi")
        #expect(reader.string(ConfigKeys.Temporal.serverTaskQueue) == "spi-server")
        #expect(reader.string(ConfigKeys.Temporal.defaultBuildTaskQueue) == "spi-build")
    }

    @Test func legacyNames() {
        let reader = reader([
            "BUILD_BACKEND": "temporal",
            "GITLAB_PIPELINE_LIMIT": "50",
            "TEMPORAL_HOST": "temporal-frontend",
            "TEMPORAL_UI_URL": "https://temporal.example.com",
            "TEMPORAL_PORT": "7234",
            "TEMPORAL_NAMESPACE": "builds",
            "TEMPORAL_SERVER_TASK_QUEUE": "server-q",
            "TEMPORAL_DEFAULT_BUILD_TASK_QUEUE": "build-q",
        ])
        #expect(reader.string(ConfigKeys.Builds.backend) == "temporal")
        #expect(reader.int(ConfigKeys.Builds.pipelineLimit) == 50)
        #expect(reader.string(ConfigKeys.Temporal.host) == "temporal-frontend")
        #expect(reader.string(ConfigKeys.Temporal.uiUrl) == "https://temporal.example.com")
        #expect(reader.int(ConfigKeys.Temporal.port) == 7234)
        #expect(reader.string(ConfigKeys.Temporal.namespace) == "builds")
        #expect(reader.string(ConfigKeys.Temporal.serverTaskQueue) == "server-q")
        #expect(reader.string(ConfigKeys.Temporal.defaultBuildTaskQueue) == "build-q")
    }

    @Test func buildTaskQueueKeysExistForEveryPlatform() {
        #expect(ConfigKeys.buildTaskQueues.map(\.key).sorted()
                == Build.Platform.allCases.map { "temporal.buildTaskQueues.\($0.rawValue)" }.sorted())
        #expect(ConfigKeys.buildTaskQueues.allSatisfy { $0.legacyEnvName == nil })
    }

    @Test func buildBackendDefaultsToGitlab() {
        let client = EnvironmentClient.live(configuration: { .environmentOnly([:]) })
        #expect(client.buildBackend() == .gitlab)
    }

    @Test func buildBackendReadsTemporal() {
        let client = EnvironmentClient.live(configuration: { .environmentOnly(["BUILD_BACKEND": "temporal"]) })
        #expect(client.buildBackend() == .temporal)
    }

    @Test func anUnknownBuildBackendFallsBackToGitlab() {
        let client = EnvironmentClient.live(configuration: { .environmentOnly(["BUILD_BACKEND": "temporl"]) })
        #expect(client.buildBackend() == .gitlab)
    }

    @Test func pipelineLimitStillReadsTheOldVariable() {
        let client = EnvironmentClient.live(configuration: { .environmentOnly(["GITLAB_PIPELINE_LIMIT": "50"]) })
        #expect(client.gitlabPipelineLimit() == 50)
    }

    @Test func temporalIsOffWithoutAHost() {
        #expect(TemporalSettings.load(from: reader([:])) == nil)
        #expect(TemporalSettings.load(from: reader(["TEMPORAL_HOST": ""])) == nil)
    }

    @Test func temporalSettingsFromTheEnvironment() {
        let settings = TemporalSettings.load(from: reader([
            "TEMPORAL_HOST": "temporal-frontend", "TEMPORAL_PORT": "7234", "TEMPORAL_NAMESPACE": "builds",
            "TEMPORAL_SERVER_TASK_QUEUE": "server-q", "TEMPORAL_DEFAULT_BUILD_TASK_QUEUE": "build-q",
            "TEMPORAL_UI_URL": "https://temporal.example.com",
        ]))
        #expect(settings == .init(host: "temporal-frontend", port: 7234, namespace: "builds", serverTaskQueue: "server-q",
                                  defaultBuildTaskQueue: "build-q", buildTaskQueues: [:], uiURL: "https://temporal.example.com"))
    }

    @Test func temporalSettingsUseTheDefaults() {
        let settings = TemporalSettings.load(from: reader(["TEMPORAL_HOST": "h"]))
        #expect(settings == .init(host: "h", port: 7233, namespace: "spi", serverTaskQueue: "spi-server",
                                  defaultBuildTaskQueue: "spi-build", buildTaskQueues: [:]))
    }

    @Test func buildQueuesRoutePlatformsToTheirConfiguredQueue() {
        let settings = TemporalSettings.load(from: reader(values: [
            "temporal.host": "h",
            "temporal.buildTaskQueues.ios": "macos-q",
            "temporal.buildTaskQueues.linux": "linux-q",
        ]))
        #expect(settings?.buildTaskQueue(for: "ios") == "macos-q")
        #expect(settings?.buildTaskQueue(for: "linux") == "linux-q")
        #expect(settings?.buildTaskQueue(for: "wasm") == "spi-build")
    }

    @Test func aBlankQueueIsTreatedAsNotConfigured() {
        let settings = TemporalSettings.load(from: reader(values: [
            "temporal.host": "h", "temporal.buildTaskQueues.ios": "",
        ]))
        #expect(settings?.buildTaskQueue(for: "ios") == "spi-build")
    }

    @Test func queuesCanComeFromAJSONFile() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("spi-config-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("config.json")
        try #"{"builds": {"backend": "temporal"}, "temporal": {"host": "h", "buildTaskQueues": {"ios": "macos-q"}}}"#
            .write(to: file, atomically: true, encoding: .utf8)
        let configuration = try await AppConfiguration.load(environment: ["CONFIG_FILES": file.path], logger: Logger(label: "test"))
        let settings = TemporalSettings.load(from: configuration.reader)
        #expect(EnvironmentClient.live(configuration: { configuration }).buildBackend() == .temporal)
        #expect(settings?.buildTaskQueue(for: "ios") == "macos-q")
    }

    @Test func theExampleFileSplitsThePlatformsAcrossAMacAndALinuxQueue() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("config.example.json"))
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let temporal = try #require(json["temporal"] as? [String: Any])
        let queues = try #require(temporal["buildTaskQueues"] as? [String: String])
        let mac = Set(["ios", "tvos", "visionos", "watchos", "macos-spm", "macos-xcodebuild"].compactMap { queues[$0] })
        let linux = Set(["linux", "android", "wasm"].compactMap { queues[$0] })
        #expect(Set(queues.keys) == Set(Build.Platform.allCases.map(\.rawValue)))
        #expect(mac.count == 1)
        #expect(linux.count == 1)
        #expect(mac != linux)
        #expect(mac.union(linux).allSatisfy { !$0.isEmpty })
    }

    @Test func theJobURLLinksTheWorkflowInTheTemporalUI() {
        let settings = TemporalSettings.load(from: reader([
            "TEMPORAL_HOST": "h", "TEMPORAL_NAMESPACE": "builds", "TEMPORAL_UI_URL": "https://temporal.example.com",
        ]))
        let id = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
        #expect(settings?.jobURL(buildId: id) == "https://temporal.example.com/namespaces/builds/workflows/11111111-2222-3333-4444-555555555555")
    }

    @Test func theJobURLDropsATrailingSlashFromTheUIURL() {
        let settings = TemporalSettings.load(from: reader(["TEMPORAL_HOST": "h", "TEMPORAL_UI_URL": "https://temporal.example.com/"]))
        let id = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
        #expect(settings?.jobURL(buildId: id) == "https://temporal.example.com/namespaces/spi/workflows/11111111-2222-3333-4444-555555555555")
    }

    @Test func theJobURLNamesTheServerWhenThereIsNoUI() {
        let settings = TemporalSettings.load(from: reader(["TEMPORAL_HOST": "temporal-frontend", "TEMPORAL_PORT": "7234"]))
        let id = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
        #expect(settings?.jobURL(buildId: id) == "temporal://temporal-frontend:7234/spi/11111111-2222-3333-4444-555555555555")
    }
}
