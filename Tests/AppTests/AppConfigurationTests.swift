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


extension AllTests.AppConfigurationTests {

    private func reader(_ environment: [String: String]) -> ConfigReader {
        AppConfiguration.environmentOnly(environment).reader
    }

    @discardableResult
    private func withConfigFiles<T>(
        _ files: [(name: String, contents: String)],
        operation: ([String]) async throws -> T
    ) async throws -> T {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("spi-config-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let paths = try files.map { file in
            let url = directory.appendingPathComponent(file.name)
            try file.contents.write(to: url, atomically: true, encoding: .utf8)
            return url.path
        }
        return try await operation(paths)
    }

    @Test func defaultsApplyWithEmptyEnvironment() {
        let reader = reader([:])
        #expect(reader.string(ConfigKeys.Site.url) == "http://localhost:8080")
        #expect(reader.string(ConfigKeys.Redis.host) == "redis")
        #expect(reader.int(ConfigKeys.Builds.timeoutMinutes) == 10)
        #expect(reader.string(ConfigKeys.Database.host) == nil)
    }

    @Test func legacyNamesAreRead() {
        let reader = reader([
            "DATABASE_HOST": "db",
            "DATABASE_PORT": "6543",
            "AWS_DOCS_BUCKET": "docs-bucket",
            "AWS_DOCS_INBOX_BUCKET_REGION": "eu-west-1",
            "BUILD_TIMEOUT": "30",
            "BUILD_TRIGGER_DOWNSCALING": "0.25",
            "GITLAB_PROJECT_ID": "42",
            "PACKAGE_UPLOAD_PRESIGNED_URL_EXPIRATION": "60",
        ])
        #expect(reader.string(ConfigKeys.Database.host) == "db")
        #expect(reader.int(ConfigKeys.Database.port) == 6543)
        #expect(reader.string(ConfigKeys.Aws.Buckets.docs.name) == "docs-bucket")
        #expect(reader.string(ConfigKeys.Aws.Buckets.docsInbox.region) == "eu-west-1")
        #expect(reader.int(ConfigKeys.Builds.timeoutMinutes) == 30)
        #expect(reader.double(ConfigKeys.Builds.triggerDownscaling) == 0.25)
        #expect(reader.int(ConfigKeys.Builds.Gitlab.projectId) == 42)
        #expect(reader.int(ConfigKeys.Aws.PresignedUrls.packageUploadExpirationSeconds) == 60)
    }

    @Test(arguments: ConfigKeys.all.filter { $0.legacyEnvName != nil })
    func everyLegacyNameReachesItsKey(entry: ConfigEntry) throws {
        let name = try #require(entry.legacyEnvName)
        let sample: String = switch entry.type {
            case .string: "sample"
            case .int: "7"
            case .double: "0.5"
            case .bool: "true"
            case .stringArray: "[\"a\"]"
        }
        let reader = reader([name: sample])
        switch entry.type {
            case .string: #expect(reader.string(entry) == "sample")
            case .int: #expect(reader.int(entry) == 7)
            case .double: #expect(reader.double(entry) == 0.5)
            case .bool: #expect(reader.bool(entry) == true)
            case .stringArray: #expect(reader.stringArray(entry) == ["a"])
        }
    }

    @Test func legacyBoolSemanticsArePreserved() {
        #expect(reader(["ALLOW_BUILD_TRIGGERS": "yes"]).bool(ConfigKeys.Builds.triggersEnabled) == true)
        #expect(reader(["ALLOW_BUILD_TRIGGERS": "NO"]).bool(ConfigKeys.Builds.triggersEnabled) == false)
        #expect(reader(["ALLOW_BUILD_TRIGGERS": "0"]).bool(ConfigKeys.Builds.triggersEnabled) == false)
        #expect(reader(["ALLOW_BUILD_TRIGGERS": "maybe"]).bool(ConfigKeys.Builds.triggersEnabled) == true)
    }

    @Test func invalidLegacyNumbersFallBackToDefaults() {
        let reader = reader(["BUILD_TIMEOUT": "soon", "BUILD_TRIGGER_DOWNSCALING": "lots"])
        #expect(reader.int(ConfigKeys.Builds.timeoutMinutes) == 10)
        #expect(reader.double(ConfigKeys.Builds.triggerDownscaling) == 1.0)
    }

    @Test func legacyJSONArrays() {
        let id = UUID()
        let reader = reader([
            "BUILD_TRIGGER_ALLOW_LIST": "[\"\(id.uuidString)\"]",
            "RUNNER_IDS": "[\"a\", \"b\"]",
        ])
        #expect(reader.stringArray(ConfigKeys.Builds.triggerAllowList) == [id.uuidString])
        #expect(reader.stringArray(ConfigKeys.Builds.Gitlab.runnerIds) == ["a", "b"])
    }

    @Test func malformedLegacyJSONIsIgnored() {
        let reader = reader(["BUILD_TRIGGER_ALLOW_LIST": "not json", "RUNNER_IDS": "{}"])
        #expect(reader.stringArray(ConfigKeys.Builds.triggerAllowList) == nil)
        #expect(reader.stringArray(ConfigKeys.Builds.Gitlab.runnerIds) == nil)
    }

    @Test func legacyFailureMode() {
        let reader = reader(["FAILURE_MODE": "{\"fetchMetadataFailed\": 0.5, \"invalidURL\": 1}"])
        #expect(reader.double(ConfigKeys.failureMode(.fetchMetadataFailed)) == 0.5)
        #expect(reader.double(ConfigKeys.failureMode(.invalidURL)) == 1)
        #expect(reader.double(ConfigKeys.failureMode(.noRepositoryMetadata)) == nil)
    }

    @Test func keysAreUnique() {
        let keys = ConfigKeys.all.map(\.key)
        #expect(Set(keys).count == keys.count)
    }

    @Test func legacyNamesAreUnique() {
        let names = ConfigKeys.all.compactMap(\.legacyEnvName)
        #expect(Set(names).count == names.count)
    }

    @Test func secretKeys() {
        #expect(ConfigKeys.secretKeys == [
            "database.password", "auth.apiSigningKey", "auth.builderToken", "aws.accessKeyId",
            "aws.secretAccessKey", "github.token", "builds.gitlab.apiToken", "builds.gitlab.pipelineToken",
            "social.mastodon.accessToken", "collectionSigning.privateKey",
        ])
    }

    @Test func fileValuesOverrideEnvironment() async throws {
        try await withConfigFiles([
            (name: "config.json", contents: #"{"database": {"host": "from-file", "port": 5555}}"#)
        ]) { paths in
            let configuration = try await AppConfiguration.load(
                environment: ["CONFIG_FILES": paths.joined(separator: ","),
                              "DATABASE_HOST": "from-env", "DATABASE_NAME": "from-env"],
                logger: Logger(label: "test"))
            #expect(configuration.reader.string(ConfigKeys.Database.host) == "from-file")
            #expect(configuration.reader.int(ConfigKeys.Database.port) == 5555)
            #expect(configuration.reader.string(ConfigKeys.Database.name) == "from-env")
        }
    }

    @Test func laterFilesOverrideEarlierFiles() async throws {
        try await withConfigFiles([
            (name: "config.json", contents: #"{"database": {"host": "config", "name": "config"}}"#),
            (name: "secrets.json", contents: #"{"database": {"host": "secrets", "password": "pw"}}"#),
        ]) { paths in
            let configuration = try await AppConfiguration.load(
                environment: ["CONFIG_FILES": paths.joined(separator: ",")],
                logger: Logger(label: "test"))
            #expect(configuration.reader.string(ConfigKeys.Database.host) == "secrets")
            #expect(configuration.reader.string(ConfigKeys.Database.name) == "config")
            #expect(configuration.reader.string(ConfigKeys.Database.password) == "pw")
        }
    }

    @Test func missingFilesAreSkipped() async throws {
        let configuration = try await AppConfiguration.load(
            environment: ["CONFIG_FILES": "/nonexistent/config.json", "DATABASE_HOST": "from-env"],
            logger: Logger(label: "test"))
        #expect(configuration.reader.string(ConfigKeys.Database.host) == "from-env")
    }

    @Test func malformedFileFailsLoading() async throws {
        try await withConfigFiles([(name: "config.json", contents: "{ nope")]) { paths in
            await #expect(throws: AppConfigurationError.self) {
                try await AppConfiguration.load(
                    environment: ["CONFIG_FILES": paths.joined(separator: ",")],
                    logger: Logger(label: "test"))
            }
        }
    }

    @Test func fileArraysAndSecrets() async throws {
        try await withConfigFiles([
            (name: "config.json", contents: #"{"builds": {"gitlab": {"runnerIds": ["x", "y"]}}}"#)
        ]) { paths in
            let configuration = try await AppConfiguration.load(
                environment: ["CONFIG_FILES": paths.joined(separator: ",")],
                logger: Logger(label: "test"))
            #expect(configuration.reader.stringArray(ConfigKeys.Builds.Gitlab.runnerIds) == ["x", "y"])
        }
    }

    @Test func defaultFileLocations() {
        #expect(ConfigFileLocations.resolve([:]) == ["/etc/spi/config.json", "/etc/spi/secrets.json"])
    }

    @Test func configFilesOverridesLocations() {
        #expect(ConfigFileLocations.resolve(["CONFIG_FILES": " /a.json, /b.json ,"]) == ["/a.json", "/b.json"])
        #expect(ConfigFileLocations.resolve(["CONFIG_FILES": " "]) == ["/etc/spi/config.json", "/etc/spi/secrets.json"])
    }

    @Test func environmentClientReadsFromConfiguration() {
        let configuration = AppConfiguration.environmentOnly([
            "SITE_URL": "https://example.com",
            "AWS_BUILD_LOGS_BUCKET": "logs",
            "ALLOW_SOCIAL_POSTS": "false",
            "MASTODON_ACCESS_TOKEN": "tok",
            "MAINTENANCE_MESSAGE": "  ",
            "REDIS_HOST": "localhost",
        ])
        let client = EnvironmentClient.live(configuration: { configuration })
        #expect(client.siteURL() == "https://example.com")
        #expect(client.awsBuildLogsBucket() == "logs")
        #expect(client.allowSocialPosts() == false)
        #expect(client.mastodonCredentials()?.accessToken == "tok")
        #expect(client.maintenanceMessage() == nil)
        #expect(client.redisHostname() == "localhost")
        #expect(client.buildTimeout() == 10)
        #expect(client.gitlabPipelineLimit() == 200)
        #expect(client.gitlabProjectId() == 19564054)
    }

    @Test func environmentClientParsesAllowListAndFailureMode() {
        let id = UUID()
        let client = EnvironmentClient.live(configuration: {
            .environmentOnly(["BUILD_TRIGGER_ALLOW_LIST": "[\"\(id.uuidString)\"]",
                              "FAILURE_MODE": "{\"invalidURL\": 1}"])
        })
        #expect(client.buildTriggerAllowList() == [id])
        #expect(client.shouldFail(.invalidURL))
        #expect(!client.shouldFail(.repositorySaveFailed))
    }

    @Test func databaseSettingsFromReader() {
        let reader = reader([
            "DATABASE_HOST": "h", "DATABASE_PORT": "1", "DATABASE_USERNAME": "u",
            "DATABASE_PASSWORD": "p", "DATABASE_NAME": "n", "DATABASE_USE_TLS": "true",
        ])
        let settings = DatabaseSettings.load(from: reader)
        #expect(settings == .init(host: "h", port: 1, username: "u", password: "p", name: "n", useTLS: true))
    }

    @Test func databaseSettingsOverridesWinForHostAndPort() {
        let reader = reader(["DATABASE_HOST": "h", "DATABASE_PORT": "1", "DATABASE_USERNAME": "u",
                             "DATABASE_PASSWORD": "p", "DATABASE_NAME": "n"])
        let settings = DatabaseSettings.load(from: reader, host: "override", port: 2)
        #expect(settings?.host == "override")
        #expect(settings?.port == 2)
        #expect(settings?.useTLS == false)
    }

    @Test func incompleteDatabaseSettingsReportMissingWithoutPassword() {
        let reader = reader(["DATABASE_HOST": "h", "DATABASE_PASSWORD": "hunter2"])
        #expect(DatabaseSettings.load(from: reader) == nil)
        let report = DatabaseSettings.describeMissing(from: reader)
        #expect(report.contains("DATABASE_HOST = h"))
        #expect(report.contains("DATABASE_PORT = unset"))
        #expect(!report.contains("hunter2"))
    }
}


extension AllTests.AppConfigurationTests {

    private func flattenedKeys(of file: String) throws -> Set<String> {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent(file))
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        func walk(_ object: [String: Any], prefix: String) -> [String] {
            object.flatMap { name, value -> [String] in
                let key = prefix.isEmpty ? name : "\(prefix).\(name)"
                guard let nested = value as? [String: Any] else { return [key] }
                return walk(nested, prefix: key)
            }
        }
        return Set(walk(json, prefix: ""))
    }

    @Test func exampleFilesDeclareEveryKey() throws {
        let declared = try flattenedKeys(of: "config.example.json").union(flattenedKeys(of: "secrets.example.json"))
        #expect(declared == Set(ConfigKeys.all.map(\.key)))
    }

    @Test func secretsExampleHoldsExactlyTheSecrets() throws {
        #expect(try flattenedKeys(of: "secrets.example.json") == ConfigKeys.secretKeys)
        #expect(try flattenedKeys(of: "config.example.json").isDisjoint(with: ConfigKeys.secretKeys))
    }
}
