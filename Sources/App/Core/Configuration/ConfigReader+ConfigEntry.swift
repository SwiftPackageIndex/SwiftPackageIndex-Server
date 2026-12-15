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

import Configuration


extension ConfigReader {

    func string(_ entry: ConfigEntry) -> String? {
        string(forKey: ConfigKey(entry.key), isSecret: entry.isSecret)
            ?? entry.defaultValue.flatMap(\.stringValue)
    }

    func int(_ entry: ConfigEntry) -> Int? {
        int(forKey: ConfigKey(entry.key), isSecret: entry.isSecret)
            ?? entry.defaultValue.flatMap(\.intValue)
    }

    func double(_ entry: ConfigEntry) -> Double? {
        double(forKey: ConfigKey(entry.key), isSecret: entry.isSecret)
            ?? entry.defaultValue.flatMap(\.doubleValue)
    }

    func bool(_ entry: ConfigEntry) -> Bool? {
        bool(forKey: ConfigKey(entry.key), isSecret: entry.isSecret)
            ?? entry.defaultValue.flatMap(\.boolValue)
    }

    func stringArray(_ entry: ConfigEntry) -> [String]? {
        stringArray(forKey: ConfigKey(entry.key), isSecret: entry.isSecret)
            ?? entry.defaultValue.flatMap(\.stringArrayValue)
    }
}


extension ConfigReader {

    func string(_ section: some ConfigSection) -> String? { string(section.entry) }
    func int(_ section: some ConfigSection) -> Int? { int(section.entry) }
    func double(_ section: some ConfigSection) -> Double? { double(section.entry) }
    func bool(_ section: some ConfigSection) -> Bool? { bool(section.entry) }
    func stringArray(_ section: some ConfigSection) -> [String]? { stringArray(section.entry) }
}


private extension ConfigContent {
    var stringValue: String? { if case let .string(value) = self { value } else { nil } }
    var intValue: Int? { if case let .int(value) = self { value } else { nil } }
    var doubleValue: Double? { if case let .double(value) = self { value } else { nil } }
    var boolValue: Bool? { if case let .bool(value) = self { value } else { nil } }
    var stringArrayValue: [String]? { if case let .stringArray(value) = self { value } else { nil } }
}
