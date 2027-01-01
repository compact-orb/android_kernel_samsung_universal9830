#!/usr/bin/env bash
# Resolve upstream kernel version, LOCALVERSION suffix, and release metadata.
#
# Tagging convention:
#   <upstream-version>-<variant>-r<N>
# Examples:
#   4.19.325-cip126-st10-ksun-r1
#   4.19.325-cip126-st10-ksun-susfs-r1
#
# How LOCALVERSION works:
#   1. Upstream version combines `make kernelversion` with any tracked
#      `localversion*` files in the tree (e.g. localversion-cip, -st),
#      matching Linux's scripts/setlocalversion.
#   2. On a tag build, the tag MUST match
#      "${upstream_version}-${detected_variant}-r<N>". The suffix after
#      "${upstream_version}" becomes LOCALVERSION (e.g. "-ksun-susfs-r1").
#      Bump -r1 -> -r2 to re-release on the same upstream kernel; reset to
#      -r1 whenever upstream bumps its kernel version.
#   3. On an untagged (workflow_dispatch) build, the variant is detected
#      from arch/arm64/configs/ksu.config and "-dev" is used.
#   4. CONFIG_LOCALVERSION_AUTO=y appends "-g<12-char-sha>" automatically.

set -o errexit
set -o nounset
set -o pipefail

ref_name="${GITHUB_REF_NAME:-}"
ref_type="${GITHUB_REF_TYPE:-}"
ksu_config="arch/arm64/configs/ksu.config"

while [[ $# -gt 0 ]]; do
	case "$1" in
		--ref-name)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			ref_name="$2"
			shift 2
			;;
		--ref-type)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			ref_type="$2"
			shift 2
			;;
		*)
			printf 'Unknown argument: %s\n' "$1" >&2
			exit 1
			;;
	esac
done

base_version="$(make --no-print-directory kernelversion)"
tree_localversion=""
for lv_file in $(LC_ALL=C compgen -G 'localversion*' || true); do
	if [[ -f "${lv_file}" ]]; then
		lv_part="$(tr --delete '\r\n' < "${lv_file}")"
		tree_localversion+="${lv_part}"
	fi
done
upstream_version="${base_version}${tree_localversion}"

if grep --extended-regexp --quiet '^CONFIG_KSU_SUSFS=y$' "${ksu_config}"; then
	detected_variant="ksun-susfs"
else
	detected_variant="ksun"
fi

if [[ "${ref_type}" == "tag" ]]; then
	expected_prefix="${upstream_version}-"
	if [[ "${ref_name}" != "${expected_prefix}"* ]]; then
		printf 'Error: tag "%s" must start with "%s"\n' \
			"${ref_name}" "${expected_prefix}" >&2
		exit 1
	fi
	local_version="${ref_name#"${upstream_version}"}"
	suffix_regex="^-${detected_variant}-r[0-9]+$"
	if [[ ! "${local_version}" =~ ${suffix_regex} ]]; then
		printf 'Error: tag suffix "%s" must match "-%s-r<N>"\n' \
			"${local_version}" "${detected_variant}" >&2
		exit 1
	fi
	release_tag="${ref_name}"
	variant="${detected_variant}"
else
	local_version="-${detected_variant}-dev"
	short_sha="$(git rev-parse --short=12 HEAD)"
	release_tag="${upstream_version}${local_version}-g${short_sha}"
	variant="${detected_variant}"
fi

# utsname.release is capped at 64 bytes (include/uapi/linux/utsname.h).
# Reserve 14 bytes for "-g<12-char-sha>" appended by CONFIG_LOCALVERSION_AUTO.
full_len=$(( ${#upstream_version} + ${#local_version} + 14 ))
if [[ "${full_len}" -gt 64 ]]; then
	printf 'Error: release string would exceed 64 bytes (%d)\n' \
		"${full_len}" >&2
	exit 1
fi

printf 'kernel_version=%s\n' "${upstream_version}"
printf 'local_version=%s\n' "${local_version}"
printf 'release_tag=%s\n' "${release_tag}"
printf 'variant=%s\n' "${variant}"

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
	{
		printf 'kernel_version=%s\n' "${upstream_version}"
		printf 'local_version=%s\n' "${local_version}"
		printf 'release_tag=%s\n' "${release_tag}"
		printf 'variant=%s\n' "${variant}"
	} >> "${GITHUB_OUTPUT}"
fi
