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

import SemanticVersion


struct BuildReference: Equatable, Hashable {
    var version: SemanticVersion
    var tagName: String

    init(version: SemanticVersion, tagName: String? = nil) {
        self.version = version
        self.tagName = tagName ?? "\(version)"
    }

    init?(reference: Reference) {
        switch reference {
            case .branch:
                return nil
            case .tag(let version, let tagName):
                self.version = version
                self.tagName = tagName
        }
    }
}
