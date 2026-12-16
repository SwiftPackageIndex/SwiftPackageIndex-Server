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


struct TemporalSettings: Sendable, Equatable {
    let host: String
    let port: Int
    let namespace: String
    let serverTaskQueue: String
    let defaultBuildTaskQueue: String
    let buildTaskQueues: [String: String]
    let uiURL: String?

    init(host: String,
         port: Int,
         namespace: String,
         serverTaskQueue: String,
         defaultBuildTaskQueue: String,
         buildTaskQueues: [String: String],
         uiURL: String? = nil) {
        self.host = host
        self.port = port
        self.namespace = namespace
        self.serverTaskQueue = serverTaskQueue
        self.defaultBuildTaskQueue = defaultBuildTaskQueue
        self.buildTaskQueues = buildTaskQueues
        self.uiURL = uiURL
    }

    func buildTaskQueue(for platform: String) -> String {
        buildTaskQueues[platform] ?? defaultBuildTaskQueue
    }

    func jobURL(buildId: UUID) -> String {
        guard let uiURL else { return "temporal://\(host):\(port)/\(namespace)/\(buildId.uuidString)" }
        let base = uiURL.hasSuffix("/") ? String(uiURL.dropLast()) : uiURL
        return "\(base)/namespaces/\(namespace)/workflows/\(buildId.uuidString)"
    }

    static func load(from reader: ConfigReader) -> TemporalSettings? {
        guard let host = reader.string(ConfigKeys.Temporal.host), !host.isEmpty else { return nil }
        return .init(host: host,
                     port: reader.int(ConfigKeys.Temporal.port) ?? 7233,
                     namespace: reader.string(ConfigKeys.Temporal.namespace) ?? "spi",
                     serverTaskQueue: reader.string(ConfigKeys.Temporal.serverTaskQueue) ?? "spi-server",
                     defaultBuildTaskQueue: reader.string(ConfigKeys.Temporal.defaultBuildTaskQueue) ?? "spi-build",
                     buildTaskQueues: buildTaskQueues(from: reader),
                     uiURL: reader.string(ConfigKeys.Temporal.uiUrl).flatMap { $0.isEmpty ? nil : $0 })
    }

    private static func buildTaskQueues(from reader: ConfigReader) -> [String: String] {
        Dictionary(uniqueKeysWithValues: Build.Platform.allCases.compactMap { platform in
            reader.string(ConfigKeys.buildTaskQueue(for: platform))
                .flatMap { $0.isEmpty ? nil : $0 }
                .map { (platform.rawValue, $0) }
        })
    }
}
