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
import Plot


enum StagingBanner {
    static func node(liveContent: String, deployment: String?) -> Node<HTML.BodyContext> {
        guard deployment == "local" else {
            return .div(
                .class("staging"),
                .text("This is a staging environment. For live and up-to-date \(liveContent), "),
                .a(
                    .href("https://swiftpackageindex.com"),
                    "visit swiftpackageindex.com"
                ),
                .text(".")
            )
        }
        return .div(
            .class("staging local"),
            .text("This is a local development environment.")
        )
    }

    static func node(liveContent: String) -> Node<HTML.BodyContext> {
        @Dependency(\.environment) var environment
        return node(liveContent: liveContent, deployment: environment.deployment())
    }
}
