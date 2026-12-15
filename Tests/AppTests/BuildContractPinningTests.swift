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
import Testing


extension AllTests.BuildContractPinningTests {

    @Test func docsFolderIsTheFolderTheServerReadsDocumentationFrom() {
        let references: [Reference] = [.branch("main"), .branch("Release/1.x"), .tag(1, 2, 3), .tag(2, 0, 0, "beta.1")]
        for reference in references {
            let route = DocRoute(owner: "Apple", repository: "Swift-NIO", docVersion: .reference("\(reference)"), fragment: .documentation)
            #expect(BuildStorageLayout.docsFolder(owner: "Apple", repository: "Swift-NIO", reference: "\(reference)") == route.baseURL)
        }
    }

    @Test func platformsAreTheOnesTheServerKnows() {
        #expect(BuildPlatform.allCases.map(\.rawValue).sorted() == Build.Platform.allCases.map(\.rawValue).sorted())
        #expect(Build.Platform.allCases.allSatisfy { BuildPlatform(rawValue: $0.rawValue) != nil })
    }
}
