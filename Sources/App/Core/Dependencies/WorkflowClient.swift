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
import DependenciesMacros
import Temporal


@DependencyClient
struct WorkflowClient {
    var startBuild: @Sendable (_ input: BuildWorkflowInput, _ taskQueue: String) async throws -> Void
    var countBuilds: @Sendable (_ state: BuildState) async throws -> Int
}


extension WorkflowClient: DependencyKey {
    static var liveValue: Self {
        .init(
            startBuild: { input, taskQueue in
                try await TemporalConnection.perform { client in
                    _ = try await client.startWorkflow(
                        name: TemporalWorkflow.buildWorkflowName,
                        options: .init(id: BuildWorkflowInput.workflowId(buildId: input.buildId),
                                       taskQueue: taskQueue,
                                       searchAttributes: TemporalWorkflow.startAttributes(platform: input.platform,
                                                                                          queue: taskQueue)),
                        input: input
                    )
                }
            },
            countBuilds: { state in
                try await TemporalConnection.perform { client in
                    try await client.countWorkflows(query: TemporalWorkflow.countQuery(state: state)).count
                }
            }
        )
    }
}


extension WorkflowClient: TestDependencyKey {
    static var testValue: Self { Self() }
}


extension DependencyValues {
    var workflowClient: WorkflowClient {
        get { self[WorkflowClient.self] }
        set { self[WorkflowClient.self] = newValue }
    }
}
