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

import Dependencies
import GRPCNIOTransportHTTP2Posix
import Temporal


enum TemporalConnectionError: Error, Equatable {
    case notConfigured
}


enum TemporalConnection {
    @TaskLocal static var current: TemporalClient?

    nonisolated(nonsending) static func scope<Result: Sendable>(settings: TemporalSettings?,
                                                                _ body: () async throws -> sending Result) async throws -> sending Result {
        guard let settings else { return try await body() }
        return try await connect(settings) { client in
            try await $current.withValue(client) { try await body() }
        }
    }

    nonisolated(nonsending) static func perform<Result: Sendable>(_ operation: (TemporalClient) async throws -> sending Result) async throws -> sending Result {
        if let client = current { return try await operation(client) }
        @Dependency(\.environment) var environment
        guard let settings = environment.temporalSettings() else { throw TemporalConnectionError.notConfigured }
        return try await connect(settings, operation)
    }

    private nonisolated(nonsending) static func connect<Result: Sendable>(_ settings: TemporalSettings,
                                                                          _ body: (TemporalClient) async throws -> sending Result) async throws -> sending Result {
        try await TemporalClient.connect(
            transport: .http2NIOPosix(target: .dns(host: settings.host, port: settings.port),
                                      transportSecurity: .plaintext),
            configuration: configuration(for: settings),
            body
        )
    }

    static func configuration(for settings: TemporalSettings) -> TemporalClient.Configuration {
        .init(instrumentation: .init(serverHostname: settings.host), namespace: settings.namespace)
    }
}
