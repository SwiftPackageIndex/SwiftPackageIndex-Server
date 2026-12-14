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


public enum BuildStorageLayout {
    public static func logKey(logId: UUID) -> String {
        "\(logId.uuidString).log"
    }

    public static func docsFolder(owner: String, repository: String, reference: String) -> String {
        "\(owner)/\(repository)/\(reference.replacingOccurrences(of: "/", with: "-"))".lowercased()
    }
}
