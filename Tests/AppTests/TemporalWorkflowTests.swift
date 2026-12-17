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
import Temporal
import Testing


extension AllTests.TemporalWorkflowTests {

    @Test func theBuildWorkflowIsStartedByName() {
        #expect(TemporalWorkflow.buildWorkflowName == "BuildWorkflow")
    }

    @Test func pendingAndRunningAreCountedAmongTheWorkflowsThatAreStillOpen() {
        #expect(TemporalWorkflow.countQuery(state: .queued) == "ExecutionStatus = 'Running' AND BuildState = 'queued'")
        #expect(TemporalWorkflow.countQuery(state: .running) == "ExecutionStatus = 'Running' AND BuildState = 'running'")
        #expect(TemporalWorkflow.countQuery(state: .reporting) == "ExecutionStatus = 'Running' AND BuildState = 'reporting'")
    }

    @Test func aStartedWorkflowIsQueuedAndLabelledWithItsPlatformAndQueue() {
        let attributes = TemporalWorkflow.startAttributes(platform: "ios", queue: "spi-build-mac")
        #expect(attributes[.keyword(BuildSearchAttribute.state)] == "queued")
        #expect(attributes[.keyword(BuildSearchAttribute.platform)] == "ios")
        #expect(attributes[.keyword(BuildSearchAttribute.queue)] == "spi-build-mac")
        #expect(attributes.count == 3)
    }

    @Test func theClientUsesTheConfiguredNamespaceNotTheSDKsDefault() {
        let settings = TemporalSettings(host: "temporal", port: 7233, namespace: "builds", serverTaskQueue: "spi-server",
                                        defaultBuildTaskQueue: "spi-build", buildTaskQueues: [:])
        let configuration = TemporalConnection.configuration(for: settings)
        #expect(configuration.namespace == "builds")
    }

    @Test func withoutSettingsTheConnectionScopeJustRunsTheBody() async throws {
        let result = try await TemporalConnection.scope(settings: nil) { 42 }
        #expect(result == 42)
    }
}
