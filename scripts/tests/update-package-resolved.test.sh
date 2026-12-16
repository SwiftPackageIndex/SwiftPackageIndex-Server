#!/usr/bin/env bash
#
# scripts/update-package-resolved.sh keeps Package.resolved (what macOS resolves) and Package.resolved.linux (what Linux resolves)
# in step, and the Dockerfile builds from the Linux one. swift and docker are stubs: nothing is resolved or run for real.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVER="$(cd "${HERE}/../.." && pwd)"

fail() { echo "  assertion failed: $*" >&2; return 1; }
assert_eq() { [ "$1" = "$2" ] || fail "expected [$2], got [$1]${3:+ — $3}"; }
assert_contains() { case "$1" in *"$2"*) return 0 ;; esac; fail "expected to find [$2] in [$1]${3:+ — $3}"; }
assert_not_contains() { case "$1" in *"$2"*) fail "did not expect [$2] in [$1]" ;; esac; return 0; }

calls() { cat "${TEST_TMP}/calls" 2>/dev/null || true; }

LINUX_RESOLVED='{"pins":[{"identity":"opencombine"}],"version":3}'

setup() {
	REPO="${TEST_TMP}/repo"
	mkdir -p "${REPO}/scripts" "${TEST_TMP}/bin"
	cp "${SERVER}/scripts/update-package-resolved.sh" "${REPO}/scripts/"
	printf 'FROM registry.example/spi-base:9.9.9 AS build\nRUN true\nFROM registry.example/spi-base:9.9.9\n' > "${REPO}/Dockerfile"
	echo '{"pins":[],"version":3}' > "${REPO}/Package.resolved"
	echo '// manifest' > "${REPO}/Package.swift"
	cat > "${TEST_TMP}/bin/swift" <<EOT
#!/bin/sh
echo "swift \$* (in \$PWD)" >> "${TEST_TMP}/calls"
EOT
	cat > "${TEST_TMP}/bin/docker" <<EOT
#!/bin/sh
echo "docker \$*" >> "${TEST_TMP}/calls"
echo "resolving..." >&2
[ -z "\${FAIL_DOCKER:-}" ] || exit 1
printf '%s' '${LINUX_RESOLVED}'
EOT
	chmod +x "${TEST_TMP}/bin/swift" "${TEST_TMP}/bin/docker"
	PATH="${TEST_TMP}/bin:/usr/bin:/bin"
	export PATH
}

run_script() { (cd "${REPO}" && "${REPO}/scripts/update-package-resolved.sh" "$@") 2>&1; }

test_it_resolves_on_the_host_first_and_updates_only_when_asked() {
	setup
	run_script >/dev/null
	assert_contains "$(calls)" "swift package resolve (in ${REPO})"
	assert_not_contains "$(calls)" "swift package update"
	: > "${TEST_TMP}/calls"
	run_script --update >/dev/null
	assert_contains "$(calls)" "swift package update (in ${REPO})"
}

test_the_linux_resolve_runs_in_the_image_the_dockerfile_builds_in() {
	setup
	run_script >/dev/null
	assert_contains "$(calls)" "registry.example/spi-base:9.9.9"
	assert_not_contains "$(calls)" "registry.example/spi-base:9.9.9 AS"
}

test_the_container_sees_the_repository_read_only_and_cannot_change_it() {
	setup
	run_script >/dev/null
	assert_contains "$(calls)" "-v ${REPO}:/src:ro"
	assert_contains "$(calls)" "--rm"
}

test_the_container_resolves_from_a_copy_seeded_with_the_macos_pins() {
	setup
	run_script >/dev/null
	local line
	line="$(calls)"
	assert_contains "${line}" "swift package resolve"
	assert_contains "${line}" "rm -f Package.resolved.linux"
	assert_contains "${line}" "--exclude=./.build"
	assert_contains "${line}" "cat Package.resolved"
}

test_the_linux_file_is_what_the_container_printed_and_none_of_its_progress() {
	setup
	run_script >/dev/null
	assert_eq "$(cat "${REPO}/Package.resolved.linux")" "${LINUX_RESOLVED}"
}

test_the_macos_file_is_left_to_swift_and_not_touched_by_the_script() {
	setup
	run_script >/dev/null
	assert_eq "$(cat "${REPO}/Package.resolved")" '{"pins":[],"version":3}'
}

test_a_failed_container_leaves_the_existing_linux_file_and_fails() {
	setup
	echo old > "${REPO}/Package.resolved.linux"
	local rc=0
	FAIL_DOCKER=1 run_script >/dev/null || rc=$?
	assert_eq "${rc}" "1"
	assert_eq "$(cat "${REPO}/Package.resolved.linux")" "old"
}

test_output_that_is_not_a_resolved_file_is_refused() {
	setup
	echo old > "${REPO}/Package.resolved.linux"
	printf '#!/bin/sh\necho "docker $*" >> "%s/calls"\nprintf nonsense\n' "${TEST_TMP}" > "${TEST_TMP}/bin/docker"
	local rc=0
	run_script >/dev/null || rc=$?
	assert_eq "${rc}" "1"
	assert_eq "$(cat "${REPO}/Package.resolved.linux")" "old"
}

test_the_dockerfile_builds_from_the_linux_pins_both_before_and_after_the_full_copy() {
	local dockerfile="${SERVER}/Dockerfile" resolve full copy
	copy="$(grep -n 'Package.resolved.linux' "${dockerfile}" | cut -d: -f1 | tr '\n' ' ')"
	resolve="$(grep -n '^RUN swift package resolve' "${dockerfile}" | head -n1 | cut -d: -f1)"
	full="$(grep -n '^COPY \. \.' "${dockerfile}" | head -n1 | cut -d: -f1)"
	local first="${copy%% *}" last
	last="$(echo "${copy}" | tr ' ' '\n' | grep -v '^$' | tail -n1)"
	[ -n "${first}" ] || fail "the Dockerfile never uses Package.resolved.linux"
	[ "${first}" -lt "${resolve}" ] || fail "Package.resolved.linux is not in place before the resolve step"
	[ "${last}" -gt "${full}" ] || fail "COPY . . brings the macOS Package.resolved back and nothing puts the Linux one over it"
}

test_every_workflow_job_that_builds_in_the_linux_image_uses_the_linux_pins() {
	local file jobs uses
	for file in "${SERVER}"/.github/workflows/*.yml; do
		jobs="$(grep -c 'image: registry.gitlab.com/saguaro1/spi-base' "${file}" || true)"
		uses="$(grep -c 'cp Package.resolved.linux Package.resolved' "${file}" || true)"
		assert_eq "${uses}" "${jobs}" "${file##*/}: jobs in the spi-base image vs steps that use Package.resolved.linux"
	done
}

run_tests() {
	local t log rc failed=0 ran=0
	for t in $(declare -F | awk '{print $3}' | grep '^test_'); do
		ran=$((ran + 1))
		log="$(mktemp)"
		TEST_TMP="$(mktemp -d)"
		export TEST_TMP
		set +e
		( set -euo pipefail; cd "${TEST_TMP}"; "${t}" ) >"${log}" 2>&1
		rc=$?
		if [ "${rc}" -eq 0 ]; then echo "ok   ${t}"; else echo "FAIL ${t}"; sed 's/^/     /' "${log}"; failed=$((failed + 1)); fi
		rm -rf "${TEST_TMP}" "${log}"
	done
	echo "${ran} run, ${failed} failed"
	[ "${failed}" -eq 0 ]
}

run_tests
