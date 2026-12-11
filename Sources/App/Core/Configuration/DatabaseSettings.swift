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


struct DatabaseSettings: Equatable {
    let host: String
    let port: Int
    let username: String
    let password: String
    let name: String
    let useTLS: Bool

    static func load(from reader: ConfigReader, host: String? = nil, port: Int? = nil) -> DatabaseSettings? {
        guard
            let host = host ?? reader.string(ConfigKeys.Database.host),
            let port = port ?? reader.int(ConfigKeys.Database.port),
            let username = reader.string(ConfigKeys.Database.username),
            let password = reader.string(ConfigKeys.Database.password),
            let name = reader.string(ConfigKeys.Database.name)
        else { return nil }
        return .init(host: host, port: port, username: username, password: password, name: name,
                     useTLS: reader.bool(ConfigKeys.Database.useTls) ?? false)
    }

    static func describeMissing(from reader: ConfigReader) -> String {
        [ConfigKeys.Database.host, ConfigKeys.Database.port, ConfigKeys.Database.username,
         ConfigKeys.Database.password, ConfigKeys.Database.name]
            .map { "\($0.legacyEnvName ?? $0.key) = \(describe($0, reader: reader))" }
            .joined(separator: "\n")
    }

    private static func describe(_ entry: ConfigEntry, reader: ConfigReader) -> String {
        let value = switch entry.type {
            case .int: reader.int(entry).map(String.init)
            default: reader.string(entry)
        }
        guard let value else { return "unset" }
        return entry.isSecret ? "set" : value
    }
}
