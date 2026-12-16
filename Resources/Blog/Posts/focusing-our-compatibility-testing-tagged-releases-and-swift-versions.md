As we [move toward a public package registry](https://swiftpackageindex.com/blog/swift-package-index-joins-apple) we have just made two changes to Swift Package Index to better fit with how a registry approaches packages, and to align more closely with the Swift project’s guidelines.

Starting today, two things change:

* We only build **tagged releases**, not a package’s default branch.
* We check compatibility with the **last three Swift versions** (currently 6.4, 6.3, and 6.2),

**Do you need to do anything?** If your package has at least one release tag, no. If it doesn’t, push a tag (a pre-release like `1.0.0-beta1` is fine) and your results and documentation will show up in around twelve hours. If you previously used default branch builds to preview documentation changes, push a pre-release tag instead.

Here’s why we’re making these changes.

### Removing default branch builds

With git-based package dependencies, Swift Package Index constantly polls source repositories, checking for new releases. When it finds a new release, it runs [compatibility builds](https://swiftpackageindex.com/apple/swift-argument-parser/builds), and if a package has [opted in](https://swiftpackageindex.com/SwiftPackageIndex/SPIManifest/~/documentation/spimanifest/commonusecases#spiHosting), also generates package documentation. Historically, the build system ran builds for the default git branch as well as the latest semantic version release (for example, `1.0.1`) and the latest pre-release (for example, `1.0.2-beta1`).

This git-based polling approach is necessary for a package index, but doesn’t fit how a package registry works. Packages in a registry don’t need to be hosted in a git repository, and releases are published proactively to the registry rather than discovered through git tags. There is also no concept of a “default branch” in a registry.

As work [toward a public package registry](https://swiftpackageindex.com/blog/swift-package-index-joins-apple) continues, we’re making changes that align with how compatibility testing will work in the package registry. **Tagged releases are now the single source of truth for all Swift Package Index builds.** As of today, we will no longer track package metadata, run compatibility checks, or generate documentation for git branches.

### Testing compatibility with three versions of Swift

We’re also reducing the number of Swift versions we test with from four to three, now supporting testing with Swift 6.4, 6.3, and 6.2.

The reason for this change is straightforward; it’s what the Swift project recommends packages are tested with. From the [GitHub Policies and Administration document](https://github.com/swiftlang/project-operations/blob/main/github-policies.md#principles) in the Swift [project-operations repository](https://github.com/swiftlang/project-operations):

> Packages **should** support the **latest patch releases** of the **last three minor** official Swift releases. For example, if the currently latest Swift release is `6.2.1` then a package would be expected to support `6.2.1`, `6.1.3` and `6.0.3`.

We hope that these changes give both package authors and package users confidence in how releases will fit with the platforms and Swift versions they use.
