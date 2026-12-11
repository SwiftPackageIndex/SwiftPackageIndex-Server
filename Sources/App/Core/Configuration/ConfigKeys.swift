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


struct ConfigEntry: Sendable, Hashable {
    enum ValueType: Sendable, Hashable {
        case string, int, double, bool, stringArray
    }

    let key: String
    let type: ValueType
    let isSecret: Bool
    let defaultValue: ConfigContent?
    let legacyEnvName: String?

    static func string(_ key: String, legacy: String? = nil, secret: Bool = false, default defaultValue: String? = nil) -> Self {
        .init(key: key, type: .string, isSecret: secret, defaultValue: defaultValue.map(ConfigContent.string), legacyEnvName: legacy)
    }

    static func int(_ key: String, legacy: String? = nil, default defaultValue: Int? = nil) -> Self {
        .init(key: key, type: .int, isSecret: false, defaultValue: defaultValue.map(ConfigContent.int), legacyEnvName: legacy)
    }

    static func double(_ key: String, legacy: String? = nil, default defaultValue: Double? = nil) -> Self {
        .init(key: key, type: .double, isSecret: false, defaultValue: defaultValue.map(ConfigContent.double), legacyEnvName: legacy)
    }

    static func bool(_ key: String, legacy: String? = nil, default defaultValue: Bool? = nil) -> Self {
        .init(key: key, type: .bool, isSecret: false, defaultValue: defaultValue.map(ConfigContent.bool), legacyEnvName: legacy)
    }

    static func stringArray(_ key: String, legacy: String? = nil, default defaultValue: [String]? = nil) -> Self {
        .init(key: key, type: .stringArray, isSecret: false, defaultValue: defaultValue.map(ConfigContent.stringArray), legacyEnvName: legacy)
    }
}


enum ConfigKeys {

    enum Site {
        static let url = ConfigEntry.string("site.url", legacy: "SITE_URL", default: "http://localhost:8080")
        static let maintenanceMessage = ConfigEntry.string("site.maintenanceMessage", legacy: "MAINTENANCE_MESSAGE")
        static let hideStagingBanner = ConfigEntry.bool("site.hideStagingBanner", legacy: "HIDE_STAGING_BANNER",
                                                        default: Constants.defaultHideStagingBanner)
        static let processingBuildBacklog = ConfigEntry.bool("site.processingBuildBacklog", legacy: "PROCESSING_BUILD_BACKLOG", default: false)
        static let hideLatestSwiftVersionBuildData = ConfigEntry.bool("site.hideLatestSwiftVersionBuildData",
                                                                      legacy: "HIDE_LATEST_SWIFT_VERSION_BUILD_DATA", default: false)
        static let deployment = ConfigEntry.string("site.deployment", legacy: "DEPLOYMENT")

        static let all = [url, maintenanceMessage, hideStagingBanner, processingBuildBacklog,
                          hideLatestSwiftVersionBuildData, deployment]
    }

    enum Database {
        static let host = ConfigEntry.string("database.host", legacy: "DATABASE_HOST")
        static let port = ConfigEntry.int("database.port", legacy: "DATABASE_PORT")
        static let username = ConfigEntry.string("database.username", legacy: "DATABASE_USERNAME")
        static let password = ConfigEntry.string("database.password", legacy: "DATABASE_PASSWORD", secret: true)
        static let name = ConfigEntry.string("database.name", legacy: "DATABASE_NAME")
        static let useTls = ConfigEntry.bool("database.useTls", legacy: "DATABASE_USE_TLS", default: false)
        static let id = ConfigEntry.string("database.id", legacy: "DATABASE_ID")

        static let all = [host, port, username, password, name, useTls, id]
    }

    enum Redis {
        static let host = ConfigEntry.string("redis.host", legacy: "REDIS_HOST", default: "redis")

        static let all = [host]
    }

    enum Auth {
        static let apiSigningKey = ConfigEntry.string("auth.apiSigningKey", legacy: "API_SIGNING_KEY", secret: true)
        static let builderToken = ConfigEntry.string("auth.builderToken", legacy: "BUILDER_TOKEN", secret: true)

        static let all = [apiSigningKey, builderToken]
    }

    enum Github {
        static let token = ConfigEntry.string("github.token", legacy: "GITHUB_TOKEN", secret: true)

        static let all = [token]
    }

    enum Aws {
        static let region = ConfigEntry.string("aws.region", legacy: "AWS_REGION")
        static let accessKeyId = ConfigEntry.string("aws.accessKeyId", legacy: "AWS_ACCESS_KEY_ID", secret: true)
        static let secretAccessKey = ConfigEntry.string("aws.secretAccessKey", legacy: "AWS_SECRET_ACCESS_KEY", secret: true)
        static let useIamRole = ConfigEntry.bool("aws.useIamRole", legacy: "AWS_USE_IAM_ROLE", default: false)
        static let s3DirectAccess = ConfigEntry.bool("aws.s3DirectAccess", legacy: "AWS_S3_DIRECT_ACCESS", default: false)

        struct Bucket {
            let name: ConfigEntry
            let region: ConfigEntry

            fileprivate init(key: String, legacy: String) {
                name = .string("aws.buckets.\(key).name", legacy: "AWS_\(legacy)_BUCKET")
                region = .string("aws.buckets.\(key).region", legacy: "AWS_\(legacy)_BUCKET_REGION")
            }
        }

        enum Buckets {
            static let buildLogs = Bucket(key: "buildLogs", legacy: "BUILD_LOGS")
            static let docs = Bucket(key: "docs", legacy: "DOCS")
            static let docsInbox = Bucket(key: "docsInbox", legacy: "DOCS_INBOX")
            static let readme = Bucket(key: "readme", legacy: "README")

            static let all = [buildLogs, docs, docsInbox, readme].flatMap { [$0.name, $0.region] }
        }

        enum PresignedUrls {
            static let buildLogsEnabled = ConfigEntry.bool("aws.presignedUrls.buildLogsEnabled",
                                                           legacy: "ENABLE_BUILD_LOGS_PRESIGNED_URLS", default: false)
            static let packageUploadEnabled = ConfigEntry.bool("aws.presignedUrls.packageUploadEnabled",
                                                               legacy: "ENABLE_PACKAGE_UPLOAD_PRESIGNED_URLS", default: false)
            static let packageUploadExpirationSeconds = ConfigEntry.int("aws.presignedUrls.packageUploadExpirationSeconds",
                                                                        legacy: "PACKAGE_UPLOAD_PRESIGNED_URL_EXPIRATION", default: 86400)

            static let all = [buildLogsEnabled, packageUploadEnabled, packageUploadExpirationSeconds]
        }

        static let all = [region, accessKeyId, secretAccessKey, useIamRole, s3DirectAccess]
            + Buckets.all + PresignedUrls.all
    }

    enum Builds {
        static let triggersEnabled = ConfigEntry.bool("builds.triggersEnabled", legacy: "ALLOW_BUILD_TRIGGERS",
                                                      default: Constants.defaultAllowBuildTriggering)
        static let timeoutMinutes = ConfigEntry.int("builds.timeoutMinutes", legacy: "BUILD_TIMEOUT", default: 10)
        static let triggerAllowList = ConfigEntry.stringArray("builds.triggerAllowList", legacy: "BUILD_TRIGGER_ALLOW_LIST")
        static let triggerDownscaling = ConfigEntry.double("builds.triggerDownscaling", legacy: "BUILD_TRIGGER_DOWNSCALING", default: 1.0)
        static let latestSwiftVersionTriggerDownscaling = ConfigEntry.double(
            "builds.latestSwiftVersionTriggerDownscaling", legacy: "BUILD_TRIGGER_LATEST_SWIFT_VERSION_DOWNSCALING", default: 1.0)
        static let checkoutsDirectory = ConfigEntry.string("builds.checkoutsDirectory", legacy: "CHECKOUTS_DIR")

        enum Gitlab {
            static let apiToken = ConfigEntry.string("builds.gitlab.apiToken", legacy: "GITLAB_API_TOKEN", secret: true)
            static let pipelineToken = ConfigEntry.string("builds.gitlab.pipelineToken", legacy: "GITLAB_PIPELINE_TOKEN", secret: true)
            static let pipelineLimit = ConfigEntry.int("builds.gitlab.pipelineLimit", legacy: "GITLAB_PIPELINE_LIMIT",
                                                       default: Constants.defaultGitlabPipelineLimit)
            static let projectId = ConfigEntry.int("builds.gitlab.projectId", legacy: "GITLAB_PROJECT_ID", default: 19564054)
            static let runnerIds = ConfigEntry.stringArray("builds.gitlab.runnerIds", legacy: "RUNNER_IDS")

            static let all = [apiToken, pipelineToken, pipelineLimit, projectId, runnerIds]
        }

        static let all = [triggersEnabled, timeoutMinutes, triggerAllowList, triggerDownscaling,
                          latestSwiftVersionTriggerDownscaling, checkoutsDirectory] + Gitlab.all
    }

    enum Social {
        static let postsEnabled = ConfigEntry.bool("social.postsEnabled", legacy: "ALLOW_SOCIAL_POSTS",
                                                   default: Constants.defaultAllowSocialPosts)
        static let mastodonAccessToken = ConfigEntry.string("social.mastodon.accessToken", legacy: "MASTODON_ACCESS_TOKEN", secret: true)

        static let all = [postsEnabled, mastodonAccessToken]
    }

    enum CollectionSigning {
        static let privateKey = ConfigEntry.string("collectionSigning.privateKey", legacy: "COLLECTION_SIGNING_PRIVATE_KEY", secret: true)

        static let all = [privateKey]
    }

    enum Observability {
        static let pushgatewayUrl = ConfigEntry.string("observability.metrics.pushgatewayUrl", legacy: "METRICS_PUSHGATEWAY_URL")

        static let all = [pushgatewayUrl]
    }

    static func failureMode(_ mode: EnvironmentClient.FailureMode) -> ConfigEntry {
        .double("failureMode.\(mode.rawValue)")
    }

    static let failureModes = EnvironmentClient.FailureMode.allCases.map(failureMode)

    static let all: [ConfigEntry] = Site.all + Database.all + Redis.all + Auth.all + Github.all + Aws.all
        + Builds.all + Social.all + CollectionSigning.all + Observability.all + failureModes

    static var secretKeys: Set<String> { Set(all.filter(\.isSecret).map(\.key)) }
}
