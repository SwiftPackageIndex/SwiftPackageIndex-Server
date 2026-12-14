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

import Foundation


public struct BuildWorkflowInput: Codable, Sendable, Equatable {
    public struct SwiftVersion: Codable, Sendable, Equatable {
        public let major: Int
        public let minor: Int

        public init(major: Int, minor: Int) {
            self.major = major
            self.minor = minor
        }
    }

    public struct LogTarget: Codable, Sendable, Equatable {
        public let bucket: String
        public let region: String
        public let key: String

        public init(bucket: String, region: String, key: String) {
            self.bucket = bucket
            self.region = region
            self.key = key
        }
    }

    public struct DocsTarget: Codable, Sendable, Equatable {
        public let bucket: String
        public let region: String
        public let folder: String

        public init(bucket: String, region: String, folder: String) {
            self.bucket = bucket
            self.region = region
            self.folder = folder
        }

        public func accepts(bucket: String, path: String) -> Bool {
            bucket == self.bucket && path == folder
        }
    }

    public let buildId: UUID
    public let versionId: UUID
    public let cloneURL: String
    public let reference: String
    public let owner: String
    public let repository: String
    public let packageName: String
    public let platform: BuildPlatform
    public let swiftVersion: SwiftVersion
    public let isDocBuild: Bool
    public let timeoutMinutes: Int
    public let logTarget: LogTarget
    public let docsTarget: DocsTarget

    public init(buildId: UUID,
                versionId: UUID,
                cloneURL: String,
                reference: String,
                owner: String,
                repository: String,
                packageName: String,
                platform: BuildPlatform,
                swiftVersion: SwiftVersion,
                isDocBuild: Bool,
                timeoutMinutes: Int,
                logTarget: LogTarget,
                docsTarget: DocsTarget) {
        self.buildId = buildId
        self.versionId = versionId
        self.cloneURL = cloneURL
        self.reference = reference
        self.owner = owner
        self.repository = repository
        self.packageName = packageName
        self.platform = platform
        self.swiftVersion = swiftVersion
        self.isDocBuild = isDocBuild
        self.timeoutMinutes = timeoutMinutes
        self.logTarget = logTarget
        self.docsTarget = docsTarget
    }

    public static func workflowId(buildId: UUID) -> String {
        buildId.uuidString
    }
}
