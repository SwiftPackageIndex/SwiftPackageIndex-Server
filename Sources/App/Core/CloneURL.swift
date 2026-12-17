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


enum CloneURL {
    static func packageName(from cloneURL: String) -> String {
        let url = cloneURL.replacingOccurrences(of: ".git", with: "")
        let components = url.components(separatedBy: "/")
        return components.last ?? "package"
    }

    static func ownerAndRepository(from cloneURL: String) -> (owner: String, repository: String) {
        let url = cloneURL.replacingOccurrences(of: ".git", with: "")
        let components = url.components(separatedBy: "/")

        if components.count >= 2 {
            let repository = components.last ?? "package"
            let owner = components[components.count - 2]
            return (owner: owner, repository: repository)
        }

        return (owner: "unknown", repository: components.last ?? "package")
    }
}
