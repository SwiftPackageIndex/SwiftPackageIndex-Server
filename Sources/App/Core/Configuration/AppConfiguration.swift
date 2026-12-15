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
import Logging
import Synchronization
import SystemPackage


struct LoadedConfigFile: Sendable {
    let path: String
    let provider: FileProvider<JSONSnapshot>
}


enum AppConfigurationError: Error, Equatable {
    case unreadableFile(path: String, reason: String)
}


struct AppConfiguration: Sendable {
    let reader: ConfigReader
    let files: [LoadedConfigFile]

    static func load(environment: [String: String], logger: Logger) async throws -> AppConfiguration {
        let paths = ConfigFileLocations.resolve(environment)
        let exists = { (path: String) in FileManager.default.fileExists(atPath: path) }
        paths.filter { !exists($0) }.forEach { logger.info("config file \($0) not found, skipping") }
        var files = [LoadedConfigFile]()
        for path in paths.filter(exists) {
            files.append(try await loadFile(path))
        }
        return assemble(files: files, environment: environment)
    }

    static func assemble(files: [LoadedConfigFile], environment: [String: String]) -> AppConfiguration {
        let legacy = InMemoryProvider(name: "legacy-environment", values: LegacyEnvironment.values(from: environment))
        let providers: [any ConfigProvider] = files.reversed().map(\.provider) + [legacy]
        return .init(reader: ConfigReader(providers: providers), files: files)
    }

    static func environmentOnly(_ environment: [String: String]) -> AppConfiguration {
        assemble(files: [], environment: environment)
    }

    private static func loadFile(_ path: String) async throws -> LoadedConfigFile {
        do {
            let provider = try await FileProvider<JSONSnapshot>(
                parsingOptions: .init(secretsSpecifier: .specific(ConfigKeys.secretKeys)),
                filePath: FilePath(path))
            return .init(path: path, provider: provider)
        } catch {
            throw AppConfigurationError.unreadableFile(path: path, reason: "\(error)")
        }
    }
}


extension AppConfiguration {
    private static let installedValue = Mutex<AppConfiguration?>(nil)

    static func install(_ configuration: AppConfiguration) {
        installedValue.withLock { $0 = configuration }
    }

    static var current: AppConfiguration {
        installedValue.withLock { $0 } ?? environmentOnly(ProcessInfo.processInfo.environment)
    }
}
