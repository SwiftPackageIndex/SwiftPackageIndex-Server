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

import BuildContract
import Dependencies
import Fluent
import Foundation
import Vapor


enum TemporalBuildError: Error, Equatable {
    case missingConfiguration(String)
    case notConfigured
}


enum TemporalBuild {

    static func workflowInput(buildId: Build.Id,
                              versionId: Version.Id,
                              cloneURL: String,
                              reference: Reference,
                              platform: Build.Platform,
                              swiftVersion: SwiftVersion,
                              isDocBuild: Bool) throws -> BuildWorkflowInput {
        @Dependency(\.environment) var environment
        @Dependency(\.uuid) var uuid

        guard let logsBucket = environment.awsBuildLogsBucket() else {
            throw TemporalBuildError.missingConfiguration("AWS_BUILD_LOGS_BUCKET")
        }
        guard let docsBucket = environment.awsDocsBucket() else {
            throw TemporalBuildError.missingConfiguration("AWS_DOCS_BUCKET")
        }
        let defaultRegion = environment.awsRegion() ?? "us-east-2"
        let (owner, repository) = CloneURL.ownerAndRepository(from: cloneURL)

        return .init(
            buildId: buildId,
            versionId: versionId,
            cloneURL: cloneURL,
            reference: "\(reference)",
            owner: owner,
            repository: repository,
            packageName: CloneURL.packageName(from: cloneURL),
            platform: platform.rawValue,
            swiftVersion: "\(swiftVersion.major).\(swiftVersion.minor)",
            timeoutMinutes: environment.buildTimeout() + (isDocBuild ? 5 : 0),
            logTarget: .init(bucket: logsBucket,
                             region: environment.awsBuildLogsBucketRegion() ?? defaultRegion,
                             key: BuildStorageLayout.logKey(logId: uuid())),
            docsTarget: .init(bucket: docsBucket,
                              region: environment.awsDocsBucketRegion() ?? defaultRegion,
                              folder: BuildStorageLayout.docsFolder(owner: owner, repository: repository, reference: "\(reference)"))
        )
    }

    static func trigger(on database: Database,
                        buildId: Build.Id,
                        versionId: Version.Id,
                        pair: BuildPair,
                        isDocBuild: Bool) async throws {
        @Dependency(\.environment) var environment
        @Dependency(\.logger) var logger
        @Dependency(\.workflowClient) var workflowClient

        guard let settings = environment.temporalSettings() else { throw TemporalBuildError.notConfigured }

        let version = try await Version.query(on: database)
            .filter(\.$id == versionId)
            .with(\.$package)
            .first()
            .unwrap(or: Abort(.notFound))
        let input = try workflowInput(buildId: buildId,
                                      versionId: versionId,
                                      cloneURL: version.package.url,
                                      reference: version.reference,
                                      platform: pair.platform,
                                      swiftVersion: pair.swiftVersion,
                                      isDocBuild: isDocBuild)

        try await Build.createReplacingExisting(on: database,
                                                id: buildId,
                                                versionId: versionId,
                                                jobUrl: settings.jobURL(buildId: buildId),
                                                platform: pair.platform,
                                                swiftVersion: pair.swiftVersion)
        do {
            try await workflowClient.startBuild(input, settings.buildTaskQueue(for: input.platform))
        } catch {
            logger.error("starting the build workflow for \(buildId) failed: \(error)")
            try await Build.query(on: database).filter(\.$id == buildId).delete()
        }
    }
}
