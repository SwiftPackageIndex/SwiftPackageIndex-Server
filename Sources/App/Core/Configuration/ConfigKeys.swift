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


protocol ConfigSection: CaseIterable {
    var entry: ConfigEntry { get }
}


extension ConfigSection {
    static var entries: [ConfigEntry] { allCases.map(\.entry) }
}


enum ConfigKeys {

    enum Site: ConfigSection {
        case url
        case maintenanceMessage
        case hideStagingBanner
        case processingBuildBacklog
        case hideLatestSwiftVersionBuildData
        case deployment

        var entry: ConfigEntry {
            switch self {
                case .url:
                    .string("site.url", legacy: "SITE_URL", default: "http://localhost:8080")
                case .maintenanceMessage:
                    .string("site.maintenanceMessage", legacy: "MAINTENANCE_MESSAGE")
                case .hideStagingBanner:
                    .bool("site.hideStagingBanner", legacy: "HIDE_STAGING_BANNER", default: Constants.defaultHideStagingBanner)
                case .processingBuildBacklog:
                    .bool("site.processingBuildBacklog", legacy: "PROCESSING_BUILD_BACKLOG", default: false)
                case .hideLatestSwiftVersionBuildData:
                    .bool("site.hideLatestSwiftVersionBuildData", legacy: "HIDE_LATEST_SWIFT_VERSION_BUILD_DATA", default: false)
                case .deployment:
                    .string("site.deployment", legacy: "DEPLOYMENT")
            }
        }
    }

    enum Database: ConfigSection {
        case host
        case port
        case username
        case password
        case name
        case useTls
        case id

        var entry: ConfigEntry {
            switch self {
                case .host:
                    .string("database.host", legacy: "DATABASE_HOST")
                case .port:
                    .int("database.port", legacy: "DATABASE_PORT")
                case .username:
                    .string("database.username", legacy: "DATABASE_USERNAME")
                case .password:
                    .string("database.password", legacy: "DATABASE_PASSWORD", secret: true)
                case .name:
                    .string("database.name", legacy: "DATABASE_NAME")
                case .useTls:
                    .bool("database.useTls", legacy: "DATABASE_USE_TLS", default: false)
                case .id:
                    .string("database.id", legacy: "DATABASE_ID")
            }
        }
    }

    enum Redis: ConfigSection {
        case host

        var entry: ConfigEntry {
            switch self {
                case .host:
                    .string("redis.host", legacy: "REDIS_HOST", default: "redis")
            }
        }
    }

    enum Auth: ConfigSection {
        case apiSigningKey
        case builderToken

        var entry: ConfigEntry {
            switch self {
                case .apiSigningKey:
                    .string("auth.apiSigningKey", legacy: "API_SIGNING_KEY", secret: true)
                case .builderToken:
                    .string("auth.builderToken", legacy: "BUILDER_TOKEN", secret: true)
            }
        }
    }

    enum Github: ConfigSection {
        case token

        var entry: ConfigEntry {
            switch self {
                case .token:
                    .string("github.token", legacy: "GITHUB_TOKEN", secret: true)
            }
        }
    }

    enum Aws: ConfigSection {
        case region
        case accessKeyId
        case secretAccessKey
        case useIamRole
        case s3DirectAccess

        var entry: ConfigEntry {
            switch self {
                case .region:
                    .string("aws.region", legacy: "AWS_REGION")
                case .accessKeyId:
                    .string("aws.accessKeyId", legacy: "AWS_ACCESS_KEY_ID", secret: true)
                case .secretAccessKey:
                    .string("aws.secretAccessKey", legacy: "AWS_SECRET_ACCESS_KEY", secret: true)
                case .useIamRole:
                    .bool("aws.useIamRole", legacy: "AWS_USE_IAM_ROLE", default: false)
                case .s3DirectAccess:
                    .bool("aws.s3DirectAccess", legacy: "AWS_S3_DIRECT_ACCESS", default: false)
            }
        }

        enum Buckets: CaseIterable {
            case buildLogs
            case docs
            case docsInbox
            case readme

            var name: ConfigEntry { .string("aws.buckets.\(key).name", legacy: "AWS_\(legacyInfix)_BUCKET") }
            var region: ConfigEntry { .string("aws.buckets.\(key).region", legacy: "AWS_\(legacyInfix)_BUCKET_REGION") }

            static var entries: [ConfigEntry] { allCases.flatMap { [$0.name, $0.region] } }

            private var key: String {
                switch self {
                    case .buildLogs: "buildLogs"
                    case .docs: "docs"
                    case .docsInbox: "docsInbox"
                    case .readme: "readme"
                }
            }

            private var legacyInfix: String {
                switch self {
                    case .buildLogs: "BUILD_LOGS"
                    case .docs: "DOCS"
                    case .docsInbox: "DOCS_INBOX"
                    case .readme: "README"
                }
            }
        }

        enum PresignedUrls: ConfigSection {
            case buildLogsEnabled
            case packageUploadEnabled
            case packageUploadExpirationSeconds

            var entry: ConfigEntry {
                switch self {
                    case .buildLogsEnabled:
                        .bool("aws.presignedUrls.buildLogsEnabled", legacy: "ENABLE_BUILD_LOGS_PRESIGNED_URLS", default: false)
                    case .packageUploadEnabled:
                        .bool("aws.presignedUrls.packageUploadEnabled", legacy: "ENABLE_PACKAGE_UPLOAD_PRESIGNED_URLS", default: false)
                    case .packageUploadExpirationSeconds:
                        .int("aws.presignedUrls.packageUploadExpirationSeconds",
                             legacy: "PACKAGE_UPLOAD_PRESIGNED_URL_EXPIRATION", default: 86400)
                }
            }
        }
    }

    enum Builds: ConfigSection {
        case backend
        case pipelineLimit
        case triggersEnabled
        case timeoutMinutes
        case triggerAllowList
        case triggerDownscaling
        case latestSwiftVersionTriggerDownscaling
        case checkoutsDirectory

        var entry: ConfigEntry {
            switch self {
                case .backend:
                    .string("builds.backend", legacy: "BUILD_BACKEND", default: "gitlab")
                case .pipelineLimit:
                    .int("builds.pipelineLimit", legacy: "GITLAB_PIPELINE_LIMIT", default: Constants.defaultGitlabPipelineLimit)
                case .triggersEnabled:
                    .bool("builds.triggersEnabled", legacy: "ALLOW_BUILD_TRIGGERS", default: Constants.defaultAllowBuildTriggering)
                case .timeoutMinutes:
                    .int("builds.timeoutMinutes", legacy: "BUILD_TIMEOUT", default: 10)
                case .triggerAllowList:
                    .stringArray("builds.triggerAllowList", legacy: "BUILD_TRIGGER_ALLOW_LIST")
                case .triggerDownscaling:
                    .double("builds.triggerDownscaling", legacy: "BUILD_TRIGGER_DOWNSCALING", default: 1.0)
                case .latestSwiftVersionTriggerDownscaling:
                    .double("builds.latestSwiftVersionTriggerDownscaling",
                            legacy: "BUILD_TRIGGER_LATEST_SWIFT_VERSION_DOWNSCALING", default: 1.0)
                case .checkoutsDirectory:
                    .string("builds.checkoutsDirectory", legacy: "CHECKOUTS_DIR")
            }
        }

        enum Gitlab: ConfigSection {
            case apiToken
            case pipelineToken
            case projectId
            case runnerIds

            var entry: ConfigEntry {
                switch self {
                    case .apiToken:
                        .string("builds.gitlab.apiToken", legacy: "GITLAB_API_TOKEN", secret: true)
                    case .pipelineToken:
                        .string("builds.gitlab.pipelineToken", legacy: "GITLAB_PIPELINE_TOKEN", secret: true)
                    case .projectId:
                        .int("builds.gitlab.projectId", legacy: "GITLAB_PROJECT_ID", default: 19564054)
                    case .runnerIds:
                        .stringArray("builds.gitlab.runnerIds", legacy: "RUNNER_IDS")
                }
            }
        }
    }

    enum Social: ConfigSection {
        case postsEnabled
        case mastodonAccessToken

        var entry: ConfigEntry {
            switch self {
                case .postsEnabled:
                    .bool("social.postsEnabled", legacy: "ALLOW_SOCIAL_POSTS", default: Constants.defaultAllowSocialPosts)
                case .mastodonAccessToken:
                    .string("social.mastodon.accessToken", legacy: "MASTODON_ACCESS_TOKEN", secret: true)
            }
        }
    }

    enum CollectionSigning: ConfigSection {
        case privateKey

        var entry: ConfigEntry {
            switch self {
                case .privateKey:
                    .string("collectionSigning.privateKey", legacy: "COLLECTION_SIGNING_PRIVATE_KEY", secret: true)
            }
        }
    }

    enum PackageList: ConfigSection {
        case urls

        var entry: ConfigEntry {
            switch self {
                case .urls:
                    .stringArray("packageList.urls", legacy: "PACKAGE_LIST_URLS")
            }
        }
    }

    enum Observability: ConfigSection {
        case pushgatewayUrl

        var entry: ConfigEntry {
            switch self {
                case .pushgatewayUrl:
                    .string("observability.metrics.pushgatewayUrl", legacy: "METRICS_PUSHGATEWAY_URL")
            }
        }
    }

    enum Temporal: ConfigSection {
        case host
        case port
        case namespace
        case serverTaskQueue
        case defaultBuildTaskQueue

        var entry: ConfigEntry {
            switch self {
                case .host:
                    .string("temporal.host", legacy: "TEMPORAL_HOST")
                case .port:
                    .int("temporal.port", legacy: "TEMPORAL_PORT", default: 7233)
                case .namespace:
                    .string("temporal.namespace", legacy: "TEMPORAL_NAMESPACE", default: "spi")
                case .serverTaskQueue:
                    .string("temporal.serverTaskQueue", legacy: "TEMPORAL_SERVER_TASK_QUEUE", default: "spi-server")
                case .defaultBuildTaskQueue:
                    .string("temporal.defaultBuildTaskQueue", legacy: "TEMPORAL_DEFAULT_BUILD_TASK_QUEUE", default: "spi-build")
            }
        }
    }

    static func buildTaskQueue(for platform: Build.Platform) -> ConfigEntry {
        .string("temporal.buildTaskQueues.\(platform.rawValue)")
    }

    static let buildTaskQueues = Build.Platform.allCases.map(buildTaskQueue)

    static func failureMode(_ mode: EnvironmentClient.FailureMode) -> ConfigEntry {
        .double("failureMode.\(mode.rawValue)")
    }

    static let failureModes = EnvironmentClient.FailureMode.allCases.map(failureMode)

    static let all: [ConfigEntry] = Site.entries + Database.entries + Redis.entries + Auth.entries + Github.entries
        + Aws.entries + Aws.Buckets.entries + Aws.PresignedUrls.entries
        + Builds.entries + Builds.Gitlab.entries
        + Social.entries + CollectionSigning.entries + Observability.entries + PackageList.entries
        + Temporal.entries + buildTaskQueues + failureModes

    static var secretKeys: Set<String> { Set(all.filter(\.isSecret).map(\.key)) }
}
