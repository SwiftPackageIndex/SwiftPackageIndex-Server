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
import Foundation


enum LegacyEnvironment {

    static func values(from environment: [String: String]) -> [AbsoluteConfigKey: ConfigValue] {
        let entryValues = ConfigKeys.all.compactMap { entry in
            entry.legacyEnvName
                .flatMap { environment[$0] }
                .flatMap { content(for: entry, raw: $0) }
                .map { (absoluteKey(entry.key), ConfigValue($0, isSecret: entry.isSecret)) }
        }
        let failureModeValues = failureModeRates(from: environment).map { entry, rate in
            (absoluteKey(entry.key), ConfigValue(.double(rate), isSecret: false))
        }
        return Dictionary(entryValues + failureModeValues, uniquingKeysWith: { first, _ in first })
    }

    private static func absoluteKey(_ key: String) -> AbsoluteConfigKey {
        AbsoluteConfigKey(key.split(separator: ".").map(String.init))
    }

    private static func content(for entry: ConfigEntry, raw: String) -> ConfigContent? {
        switch entry.type {
            case .string: .string(raw)
            case .int: Int(raw).map(ConfigContent.int)
            case .double: Double(raw).map(ConfigContent.double)
            case .bool: raw.asBool.map(ConfigContent.bool)
            case .stringArray: decode(raw, as: [String].self).map(ConfigContent.stringArray)
        }
    }

    private static func failureModeRates(from environment: [String: String]) -> [(ConfigEntry, Double)] {
        guard let rates = environment["FAILURE_MODE"].flatMap({ decode($0, as: [String: Double].self) }) else { return [] }
        return EnvironmentClient.FailureMode.allCases.compactMap { mode in
            rates[mode.rawValue].map { (ConfigKeys.failureMode(mode), $0) }
        }
    }

    private static func decode<T: Decodable>(_ raw: String, as type: T.Type) -> T? {
        try? JSONDecoder().decode(type, from: Data(raw.utf8))
    }
}
