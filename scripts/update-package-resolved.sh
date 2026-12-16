#!/usr/bin/env bash
#
# Keep Package.resolved (what SwiftPM resolves on macOS) and Package.resolved.linux (what it resolves on
# Linux) in step. Some dependencies differ by platform (combine-schedulers only needs OpenCombine on Linux),
# so one file cannot serve both, and the Docker build, which runs with --force-resolved-versions, reads the
# Linux one.
#
#   ./scripts/update-package-resolved.sh             # resolve: keep the pins, add or drop what changed
#   ./scripts/update-package-resolved.sh --update    # move every dependency to its newest allowed version
#
# 1. macOS: `swift package resolve` (or `update`) here, which writes Package.resolved.
# 2. Linux: a throwaway container from the image the Dockerfile builds in resolves a copy of the repository
#    that starts with the macOS pins, so both files agree wherever a package exists on both, and prints the
#    result. Package.resolved.linux is only replaced when that worked. The repository is mounted read-only.
#
# Needs swift and a running Docker daemon, and a login to registry.gitlab.com for the build image.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

MODE=resolve
case "${1:-}" in
	"") ;;
	--update) MODE=update ;;
	*) echo "Usage: ${0##*/} [--update]" >&2; exit 64 ;;
esac

IMAGE="$(awk '$1 == "FROM" && $NF == "build" && $(NF - 1) == "AS" { print $2; exit }' Dockerfile)"
[ -n "${IMAGE}" ] || { echo "no 'FROM <image> AS build' in the Dockerfile" >&2; exit 1; }

echo "macOS: swift package ${MODE}" >&2
swift package "${MODE}"

echo "Linux: resolving in ${IMAGE}" >&2
RESULT="$(mktemp)"
trap 'rm -f "${RESULT}"' EXIT
docker run --rm -v "${ROOT}:/src:ro" "${IMAGE}" bash -c '
	set -euo pipefail
	mkdir /work
	cd /src
	tar --exclude=./.build --exclude=./node_modules --exclude=./.git -cf - . | tar -xf - -C /work
	cd /work
	rm -f Package.resolved.linux
	swift package resolve >&2
	cat Package.resolved
' > "${RESULT}"

grep -q '"pins"' "${RESULT}" || { echo "the container did not print a Package.resolved, leaving Package.resolved.linux alone" >&2; exit 1; }
mv "${RESULT}" Package.resolved.linux
echo "wrote Package.resolved and Package.resolved.linux" >&2
