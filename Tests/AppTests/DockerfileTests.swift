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
import Testing


extension AllTests.DockerfileTests {

    private static let buildsTheServer = "swift build -c ${COMPILATION_MODE}"
    private static let swiftPMCache = "--mount=type=cache,id=swiftpm-cache,target=/root/.cache/org.swift.swiftpm"
    private static let buildCache = "--mount=type=cache,id=spi-server-build,target=/build/.build"

    @Test func theBuildKeepsSwiftPMsBuildDirectoryBetweenBuilds() throws {
        let build = try #require(try Self.runInstructions().first { $0.contains(Self.buildsTheServer) })
        #expect(build.contains(Self.buildCache))
    }

    @Test func resolvingAndBuildingShareTheSameCachesSoNothingIsFetchedTwice() throws {
        let runs = try Self.runInstructions()
        let resolve = try #require(runs.first { $0.contains("swift package resolve") })
        let build = try #require(runs.first { $0.contains(Self.buildsTheServer) })
        for step in [resolve, build] {
            #expect(step.contains(Self.buildCache))
            #expect(step.contains(Self.swiftPMCache))
            #expect(step.contains("--cache-path /root/.cache/org.swift.swiftpm"))
        }
    }

    @Test func buildCacheMountsAreLockedAndOnlyTheTwoKnownCachesAreUsed() throws {
        let mounts = try Self.runInstructions()
            .flatMap { $0.split(separator: " ") }
            .filter { $0.hasPrefix("--mount=type=cache") }
        #expect(!mounts.isEmpty)
        let ids = ["id=spi-server-build", "id=swiftpm-cache"]
        #expect(mounts.allSatisfy { mount in
            mount.contains("sharing=locked") && ids.contains { mount.contains($0) }
        })
    }

    @Test func theBinaryAndItsResourcesAreCopiedOutInTheStepThatBuildsThem() throws {
        let build = try #require(try Self.runInstructions().first { $0.contains(Self.buildsTheServer) })
        #expect(build.contains("--show-bin-path"))
        #expect(build.contains(#"cp "$BIN_PATH/Run" /staging/"#))
        #expect(build.contains(".resources"))
    }

    @Test func noStepReadsTheBuildCacheAfterTheBuild() throws {
        let runs = try Self.runInstructions()
        let build = try #require(runs.firstIndex { $0.contains(Self.buildsTheServer) })
        #expect(runs[(build + 1)...].allSatisfy { !$0.contains("--mount=type=cache") })
    }

    @Test func theStagingDirectoryExistsBeforeTheBuildCopiesIntoIt() throws {
        let runs = try Self.runInstructions()
        let makeStaging = try #require(runs.firstIndex { $0.contains("mkdir /staging") })
        let build = try #require(runs.firstIndex { $0.contains(Self.buildsTheServer) })
        #expect(makeStaging < build)
    }

    /// Each `RUN` instruction on one line: comment lines dropped, as Docker drops them inside a
    /// continuation, then backslash-newline continuations joined.
    static func runInstructions() throws -> [String] {
        let dockerfile = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Dockerfile")
        return try String(contentsOf: dockerfile, encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("#") }
            .joined(separator: "\n")
            .replacingOccurrences(of: "\\\n", with: " ")
            .split(separator: "\n")
            .map(String.init)
            .filter { $0.hasPrefix("RUN ") }
            .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
    }

}
