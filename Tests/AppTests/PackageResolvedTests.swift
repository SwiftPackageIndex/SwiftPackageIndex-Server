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


extension AllTests.PackageResolvedTests {

    private struct ResolvedFile: Decodable {
        struct Pin: Decodable {
            struct State: Decodable, Equatable {
                var revision: String
                var version: String?
                var branch: String?
            }
            var identity: String
            var state: State
        }
        var pins: [Pin]
    }

    private static func resolved(_ name: String) throws -> ResolvedFile {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try JSONDecoder().decode(ResolvedFile.self, from: Data(contentsOf: root.appendingPathComponent(name)))
    }

    @Test func linuxPinsEveryPackageMacOSPins_atTheSameRevision() throws {
        let macOS = try Self.resolved("Package.resolved")
        let linux = try Self.resolved("Package.resolved.linux")
        let linuxByIdentity = Dictionary(uniqueKeysWithValues: linux.pins.map { ($0.identity, $0.state) })
        let missing = macOS.pins.filter { linuxByIdentity[$0.identity] == nil }.map(\.identity)
        #expect(missing.isEmpty, "Package.resolved.linux lacks \(missing): run scripts/update-package-resolved.sh")
        let mismatched = macOS.pins.filter { pin in linuxByIdentity[pin.identity].map { $0 != pin.state } ?? false }.map(\.identity)
        #expect(mismatched.isEmpty, "Package.resolved.linux pins other versions of \(mismatched): run scripts/update-package-resolved.sh")
    }

    @Test func linuxPinsOpenCombine_whichOnlyALinuxResolveSees() throws {
        let linux = try Self.resolved("Package.resolved.linux")
        #expect(linux.pins.map(\.identity).contains("opencombine"))
    }

}
