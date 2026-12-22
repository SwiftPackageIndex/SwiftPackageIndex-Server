# Configuration

The server reads its configuration through [swift-configuration](https://github.com/apple/swift-configuration). Every setting is declared once in `Sources/App/Core/Configuration/ConfigKeys.swift`.

## Where values come from

Highest priority first:

1. `secrets.json`
2. `config.json`
3. Environment variables, under their existing names (`DATABASE_HOST`, `AWS_DOCS_BUCKET`, `BUILD_TRIGGER_ALLOW_LIST`, ...)
4. Defaults in `ConfigKeys`

The files default to `/etc/spi/config.json` and `/etc/spi/secrets.json`. Set `CONFIG_FILES` to a comma-separated list of paths to use others; later files override earlier ones. A file that does not exist is skipped with an info log, so a deployment without files runs from environment variables exactly as before. A file that exists but is not valid JSON fails startup.

`config.example.json` and `secrets.example.json` list every key. `secrets.json` holds the keys marked secret in `ConfigKeys`, and a test keeps both examples in sync with the catalog.

## Build backend and Temporal

`builds.backend` (`BUILD_BACKEND`) chooses where builds run: `gitlab` (the default, and what an unknown value
falls back to) or `temporal`. `builds.pipelineLimit` (`GITLAB_PIPELINE_LIMIT`) is the limit on pending builds
for either backend.

| Key | Default | Environment variable |
| --- | --- | --- |
| `temporal.host` | none; Temporal is off without it | `TEMPORAL_HOST` |
| `temporal.port` | `7233` | `TEMPORAL_PORT` |
| `temporal.namespace` | `spi` | `TEMPORAL_NAMESPACE` |
| `temporal.serverTaskQueue` | `spi-server` | `TEMPORAL_SERVER_TASK_QUEUE` |
| `temporal.defaultBuildTaskQueue` | `spi-build` | `TEMPORAL_DEFAULT_BUILD_TASK_QUEUE` |
| `temporal.buildTaskQueues.<platform>` | the default build queue | none, a file key only |

`temporal.buildTaskQueues` maps a platform name (`ios`, `linux`, ...) to the task queue its builds go to.
Platforms can share a queue, so the queues usually follow where a build executes: `config.example.json` sends
the Apple platforms to `spi-build-mac` and `linux`, `android` and `wasm` to `spi-build-linux`, so each pool of
workers can be watched and scaled on its own. A platform with no entry, or a blank one, uses
`temporal.defaultBuildTaskQueue`. A platform added to `Build.Platform` gets its key automatically.

## A short package list for local development

`packageList.urls` (`PACKAGE_LIST_URLS`, a JSON array in the environment) is a list of package URLs. When it is
not empty, `reconcile` uses it as the whole package list instead of fetching the public one from GitHub, with no
deny list and no custom collections, and nothing else about the pipeline changes: `ingest`, `analyze` and the
build trigger then work on those packages as they would on the full list. Leave it empty or unset to use the
public list.

The setting only works in a **DEBUG build**, which is what the local stack builds. A release build, which is
what EKS and production run, ignores it and uses the public list, so no configuration can switch it on there.

`reconcile` makes the database match the list, so it **deletes any package that is not in it**, along with
that package's versions, builds and documentation records (not the objects in S3). That is what you want for a
short local list, and not for a database you care about.

## Why files rather than environment variables

- **Environment variables leak.** They show up in process listings and crash or debug dumps, and every child process inherits them. The server shells out to `git` and other tools, and each of them receives every secret.
- **Files can be protected.** A file is guarded by ordinary permissions: mount it read-only, owned by the service user, mode `0400`. Only the process that needs it can read it, and it is not passed on to children.
- **Files keep their types.** JSON distinguishes numbers, booleans, strings, lists and nested objects. An environment variable is always a string, so every value has to be parsed from text, and a mistake such as `yes`, `1` or `true` for a flag only shows up as a wrong default. In a file, `"timeoutMinutes": 10` is a number and `"triggersEnabled": false` is a boolean.
- **Files hold structured values.** Lists, nested objects and multi-line values such as private keys are plain JSON, rather than JSON or newlines squeezed into a string variable.
- **Live reload becomes possible.** An environment variable cannot change for a running process. swift-configuration can watch a file and deliver new values when it changes (`ReloadingFileProvider`). This change reads the files once at startup; reloading is a follow-up that this layout makes possible.

## Moving from environment variables

Nothing has to change to adopt this. To move a deployment over, put non-secret settings in `config.json` and secrets in `secrets.json`, mount them at `/etc/spi`, and remove the matching environment variables. Where both a file and an environment variable set a key, the file wins.
