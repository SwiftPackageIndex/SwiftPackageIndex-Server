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

import Configuration
import Dependencies
import DependenciesMacros
import SPIManifest
import Vapor


@DependencyClient
struct EnvironmentClient {
    // See https://swiftpackageindex.com/pointfreeco/swift-dependencies/main/documentation/dependenciesmacros/dependencyclient()#Restrictions
    // regarding the use of XCTFail here.
    // Closures that are throwing or return Void don't need this, because they automatically get the default failing
    // mechanism when they're not set up in a test.
    var allowBuildTriggers: @Sendable () -> Bool = { unimplemented("allowBuildTriggers"); return true }
    var allowSocialPosts: @Sendable () -> Bool = { unimplemented("allowSocialPosts"); return true }
    var apiSigningKey: @Sendable () -> String?
    var appVersion: @Sendable () -> String?
    var awsAccessKeyId: @Sendable () -> String?
    var awsBuildLogsBucket: @Sendable () -> String?
    var awsBuildLogsBucketRegion: @Sendable () -> String?
    var awsDocsBucket: @Sendable () -> String?
    var awsDocsBucketRegion: @Sendable () -> String?
    var awsDocsInboxBucket: @Sendable () -> String?
    var awsDocsInboxBucketRegion: @Sendable () -> String?
    var awsReadmeBucket: @Sendable () -> String?
    var awsReadmeBucketRegion: @Sendable () -> String?
    var awsRegion: @Sendable () -> String?
    var awsSecretAccessKey: @Sendable () -> String?
    var awsUseIamRole: @Sendable () -> Bool = { unimplemented("awsUseIamRole"); return false }
    var awsDirectS3Access: @Sendable () -> Bool = { unimplemented("awsDirectS3Access"); return false }
    var builderToken: @Sendable () -> String?
    var buildBackend: @Sendable () -> BuildBackend = { unimplemented("buildBackend"); return .gitlab }
    var enableBuildLogsPreSignedURLs: @Sendable () -> Bool = { unimplemented("enableBuildLogsPreSignedURLs"); return false }
    var enablePackageUploadPreSignedURLs: @Sendable () -> Bool = { unimplemented("enablePackageUploadPreSignedURLs"); return false }
    var packageUploadPreSignedURLExpiration: @Sendable () -> Int = { unimplemented("packageUploadPreSignedURLExpiration"); return 86400 }
    var buildTimeout: @Sendable () -> Int = { unimplemented("buildTimeout"); return 10 }
    var buildTriggerAllowList: @Sendable () -> [Package.Id] = { unimplemented("buildTriggerAllowList"); return [] }
    var buildTriggerDownscaling: @Sendable () -> Double = { unimplemented("buildTriggerDownscaling"); return 1 }
    var buildTriggerLatestSwiftVersionDownscaling: @Sendable () -> Double = { unimplemented("buildTriggerLatestSwiftVersionDownscaling"); return 1 }
    var collectionSigningCertificateChain: @Sendable () -> [URL] = { unimplemented("collectionSigningCertificateChain"); return [] }
    var collectionSigningPrivateKey: @Sendable () -> Data?
    var current: @Sendable () -> Environment = { unimplemented("current"); return .development }
    var dbId: @Sendable () -> String?
    var deployment: @Sendable () -> String?
    var gitlabApiToken: @Sendable () -> String?
    var gitlabPipelineLimit: @Sendable () -> Int = { unimplemented("gitlabPipelineLimit"); return 100 }
    var gitlabPipelineToken: @Sendable () -> String?
    var gitlabProjectId: @Sendable () -> Int = { unimplemented("gitlabProjectId"); return 19564054 }
    var hideLatestSwiftVersionBuildData: @Sendable () -> Bool = { unimplemented("hideLatestSwiftVersionBuildData"); return false }
    var hideStagingBanner: @Sendable () -> Bool = { unimplemented("hideStagingBanner"); return Constants.defaultHideStagingBanner }
    var loadSPIManifest: @Sendable (String) -> SPIManifest.Manifest?
    var maintenanceMessage: @Sendable () -> String?
    var mastodonCredentials: @Sendable () -> Mastodon.Credentials?
    var metricsPushGatewayUrl: @Sendable () -> String?
    var packageListUrls: @Sendable () -> [URL] = { unimplemented("packageListUrls"); return [] }
    var processingBuildBacklog: @Sendable () -> Bool = { unimplemented("processingBuildBacklog"); return false }
    var random: @Sendable (_ range: ClosedRange<Double>) -> Double = { unimplemented("random"); return Double.random(in: $0) }

    enum FailureMode: String, CaseIterable {
        case fetchMetadataFailed
        case findOrCreateRepositoryFailed
        case invalidURL
        case noRepositoryMetadata
        case repositorySaveFailed
        case repositorySaveUniqueViolation
    }
    var redisHostname: @Sendable () -> String = { "redis" }
    var runnerIds: @Sendable () -> [String] = { unimplemented("runnerIds"); return [] }
    var shouldFail: @Sendable (_ failureMode: FailureMode) -> Bool = { _ in unimplemented("shouldFail"); return false }
    var siteURL: @Sendable () -> String = { unimplemented("siteURL"); return "" }
    var temporalSettings: @Sendable () -> TemporalSettings? = { unimplemented("temporalSettings"); return nil }
}


extension EnvironmentClient: DependencyKey {
    static var liveValue: EnvironmentClient {
        live(configuration: { AppConfiguration.current })
    }

    static var allowsPackageListOverrideInThisBuild: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    static func live(
        configuration: @escaping @Sendable () -> AppConfiguration,
        allowsPackageListOverride: Bool = allowsPackageListOverrideInThisBuild
    ) -> EnvironmentClient {
        let reader: @Sendable () -> ConfigReader = { configuration().reader }
        return .init(
            allowBuildTriggers: {
                reader().bool(ConfigKeys.Builds.triggersEnabled) ?? Constants.defaultAllowBuildTriggering
            },
            allowSocialPosts: {
                reader().bool(ConfigKeys.Social.postsEnabled) ?? Constants.defaultAllowSocialPosts
            },
            apiSigningKey: { reader().string(ConfigKeys.Auth.apiSigningKey) },
            appVersion: { App.appVersion },
            awsAccessKeyId: { reader().string(ConfigKeys.Aws.accessKeyId) },
            awsBuildLogsBucket: { reader().string(ConfigKeys.Aws.Buckets.buildLogs.name) },
            awsBuildLogsBucketRegion: { reader().string(ConfigKeys.Aws.Buckets.buildLogs.region) },
            awsDocsBucket: { reader().string(ConfigKeys.Aws.Buckets.docs.name) },
            awsDocsBucketRegion: { reader().string(ConfigKeys.Aws.Buckets.docs.region) },
            awsDocsInboxBucket: { reader().string(ConfigKeys.Aws.Buckets.docsInbox.name) },
            awsDocsInboxBucketRegion: { reader().string(ConfigKeys.Aws.Buckets.docsInbox.region) },
            awsReadmeBucket: { reader().string(ConfigKeys.Aws.Buckets.readme.name) },
            awsReadmeBucketRegion: { reader().string(ConfigKeys.Aws.Buckets.readme.region) },
            awsRegion: { reader().string(ConfigKeys.Aws.region) },
            awsSecretAccessKey: { reader().string(ConfigKeys.Aws.secretAccessKey) },
            awsUseIamRole: { reader().bool(ConfigKeys.Aws.useIamRole) ?? false },
            awsDirectS3Access: { reader().bool(ConfigKeys.Aws.s3DirectAccess) ?? false },
            builderToken: { reader().string(ConfigKeys.Auth.builderToken) },
            buildBackend: { reader().string(ConfigKeys.Builds.backend).flatMap(BuildBackend.init(rawValue:)) ?? .gitlab },
            enableBuildLogsPreSignedURLs: { reader().bool(ConfigKeys.Aws.PresignedUrls.buildLogsEnabled) ?? false },
            enablePackageUploadPreSignedURLs: { reader().bool(ConfigKeys.Aws.PresignedUrls.packageUploadEnabled) ?? false },
            packageUploadPreSignedURLExpiration: {
                reader().int(ConfigKeys.Aws.PresignedUrls.packageUploadExpirationSeconds) ?? 86400
            },
            buildTimeout: { reader().int(ConfigKeys.Builds.timeoutMinutes) ?? 10 },
            buildTriggerAllowList: {
                let ids = (reader().stringArray(ConfigKeys.Builds.triggerAllowList) ?? []).map(UUID.init(uuidString:))
                return ids.contains(nil) ? [] : ids.compactMap { $0 }
            },
            buildTriggerDownscaling: { reader().double(ConfigKeys.Builds.triggerDownscaling) ?? 1.0 },
            buildTriggerLatestSwiftVersionDownscaling: {
                reader().double(ConfigKeys.Builds.latestSwiftVersionTriggerDownscaling) ?? 1.0
            },
            collectionSigningCertificateChain: {
                // Can be verified as follows:
                // openssl verify -CAfile AppleIncRootCertificate.cer -untrusted AppleWWDRCAG3.cer package_collections.cer
                [
                    "package_collections.cer",
                    "AppleWWDRCAG3.cer",
                    "AppleIncRootCertificate.cer",
                ].map { SignedCollection.certsDir.appendingPathComponent($0) }
            },
            collectionSigningPrivateKey: {
                reader().string(ConfigKeys.CollectionSigning.privateKey).map { Data($0.utf8) }
            },
            current: { (try? Environment.detect()) ?? .development },
            dbId: { reader().string(ConfigKeys.Database.id) },
            deployment: { reader().string(ConfigKeys.Site.deployment) },
            gitlabApiToken: { reader().string(ConfigKeys.Builds.Gitlab.apiToken) },
            gitlabPipelineLimit: {
                reader().int(ConfigKeys.Builds.pipelineLimit) ?? Constants.defaultGitlabPipelineLimit
            },
            gitlabPipelineToken: { reader().string(ConfigKeys.Builds.Gitlab.pipelineToken) },
            gitlabProjectId: { reader().int(ConfigKeys.Builds.Gitlab.projectId) ?? 19564054 },
            hideLatestSwiftVersionBuildData: {
                reader().bool(ConfigKeys.Site.hideLatestSwiftVersionBuildData) ?? false
            },
            hideStagingBanner: {
                reader().bool(ConfigKeys.Site.hideStagingBanner) ?? Constants.defaultHideStagingBanner
            },
            loadSPIManifest: { path in SPIManifest.Manifest.load(in: path) },
            maintenanceMessage: {
                reader().string(ConfigKeys.Site.maintenanceMessage).flatMap(\.trimmed)
            },
            mastodonCredentials: {
                reader().string(ConfigKeys.Social.mastodonAccessToken)
                    .map(Mastodon.Credentials.init(accessToken:))
            },
            metricsPushGatewayUrl: { reader().string(ConfigKeys.Observability.pushgatewayUrl) },
            packageListUrls: {
                guard allowsPackageListOverride else { return [] }
                return (reader().stringArray(ConfigKeys.PackageList.urls) ?? []).compactMap(URL.init(string:))
            },
            processingBuildBacklog: { reader().bool(ConfigKeys.Site.processingBuildBacklog) ?? false },
            random: { range in Double.random(in: range) },
            redisHostname: {
                // Defaulting this to `redis`, which is the service name in `app.yml`.
                // This is also why `REDIS_HOST` is not set as an env variable in `app.yml`,
                // it's a known value that needs no configuration outside of local use for testing.
                reader().string(ConfigKeys.Redis.host) ?? "redis"
            },
            runnerIds: { reader().stringArray(ConfigKeys.Builds.Gitlab.runnerIds) ?? [] },
            shouldFail: { failureMode in
                guard let rate = reader().double(ConfigKeys.failureMode(failureMode)) else { return false }
                return Double.random(in: 0...1) <= rate
            },
            siteURL: { reader().string(ConfigKeys.Site.url) ?? "http://localhost:8080" },
            temporalSettings: { TemporalSettings.load(from: reader()) }
        )
    }
}


extension EnvironmentClient {
    var buildTriggerCandidatesWithLatestSwiftVersion: Bool {
        guard buildTriggerLatestSwiftVersionDownscaling() < 1 else { return true }
        return random(0...1) < buildTriggerLatestSwiftVersionDownscaling()
    }

    var buildTriggerDownscalingAccepted: Bool {
        random(0...1) < buildTriggerDownscaling()
    }
}


extension EnvironmentClient: TestDependencyKey {
    static var testValue: Self {
        // sas 2024-11-22:
        // For a few attributes we provide a default value overriding the XCTFail, because their use is too
        // pervasive and would require the vast majority of tests to be wrapped with `withDependencies`.
        // We can do so at a later time once more tests are transitioned over for other dependencies. This is
        // the exact same default behaviour we had with the Current dependency injection. It did not have
        // a "fail if not set" mechanism and relied on default values only. We're simply preserving this
        // mechanism for a few heavily used dependencies at the moment.
        var mock = Self()
        mock.appVersion = { "test" }
        mock.packageListUrls = { [] }
        mock.buildBackend = { .gitlab }
        mock.current = { .development }
        mock.deployment = { nil }
        mock.hideLatestSwiftVersionBuildData = { false }
        mock.hideStagingBanner = { false }
        mock.siteURL = { "http://localhost:8080" }
        mock.shouldFail = { @Sendable _ in false }
        return mock
    }
}


extension DependencyValues {
    var environment: EnvironmentClient {
        get { self[EnvironmentClient.self] }
        set { self[EnvironmentClient.self] = newValue }
    }
}
