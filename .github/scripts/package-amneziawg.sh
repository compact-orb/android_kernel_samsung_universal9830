#!/usr/bin/env bash
# Build out-of-tree amneziawg.ko and package a KernelSU systemless module zip.

set -o errexit
set -o nounset
set -o pipefail

amneziawg_dir=""
clang_dir=""
device=""
local_version=""
out_dir="out"
output_zip=""
patch_path=".github/amneziawg/0001-compat-4.19-lineageos.patch"
prop_template=".github/amneziawg/module.prop.in"
script_template=".github/amneziawg/post-fs-data.sh.in"
release_tag=""

while [[ $# -gt 0 ]]; do
	case "$1" in
		--amneziawg-dir)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			amneziawg_dir="$2"
			shift 2
			;;
		--clang-dir)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			clang_dir="$2"
			shift 2
			;;
		--device)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			device="$2"
			shift 2
			;;
		--local-version)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			local_version="$2"
			shift 2
			;;
		--out-dir)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			out_dir="$2"
			shift 2
			;;
		--output)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			output_zip="$2"
			shift 2
			;;
		--patch)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			patch_path="$2"
			shift 2
			;;
		--release-tag)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			release_tag="$2"
			shift 2
			;;
		*)
			printf 'Unknown argument: %s\n' "$1" >&2
			exit 1
			;;
	esac
done

if [[ -z "${amneziawg_dir}" || -z "${clang_dir}" || -z "${device}" \
	|| -z "${output_zip}" || -z "${release_tag}" ]]; then
	printf 'Error: missing required AmneziaWG packaging arguments\n' >&2
	exit 1
fi

uts_file="${out_dir}/include/generated/utsrelease.h"
if [[ ! -f "${uts_file}" ]]; then
	printf 'Error: utsrelease.h not found at %s\n' "${uts_file}" >&2
	exit 1
fi

kernel_release="$(awk -F'"' '/UTS_RELEASE/ { print $2; exit }' "${uts_file}")"
if [[ -z "${kernel_release}" ]]; then
	printf 'Error: could not parse UTS_RELEASE from %s\n' "${uts_file}" >&2
	exit 1
fi

work_dir="$(mktemp --directory)"
trap 'rm --force --recursive "${work_dir}"' EXIT

mkdir --parents "${work_dir}/awg" "${work_dir}/module"
cp --force --recursive "${amneziawg_dir}/src" "${work_dir}/awg/src"

patch_abs="$(realpath --canonicalize-existing "${patch_path}")"
patch --strip=1 --input="${patch_abs}" --force --directory="${work_dir}/awg"

export PATH="${clang_dir}/bin:${PATH}"

jobs="$(nproc)"
make --jobs="${jobs}" \
	"O=${out_dir}" \
	"ARCH=arm64" \
	"LLVM=1" \
	"LLVM_IAS=1" \
	"LOCALVERSION=${local_version}" \
	"M=${work_dir}/awg/src" \
	modules

ko_path="${work_dir}/awg/src/amneziawg.ko"
if [[ ! -f "${ko_path}" ]]; then
	printf 'Error: amneziawg.ko not found at %s\n' "${ko_path}" >&2
	exit 1
fi

llvm-strip --strip-debug "${ko_path}"
cp --force "${ko_path}" "${work_dir}/module/amneziawg.ko"
chmod 0644 "${work_dir}/module/amneziawg.ko"

version_code="$(git show --no-patch --format=%ct HEAD)"

sed_escape() {
	local val="$1"
	val="${val//\\/\\\\}"
	val="${val//&/\\&}"
	val="${val//|/\\|}"
	printf '%s' "${val}"
}

dev_esc="$(sed_escape "${device}")"
rel_esc="$(sed_escape "${release_tag}")"
ver_esc="$(sed_escape "${version_code}")"
krel_esc="$(sed_escape "${kernel_release}")"

sed \
	--expression="s|@DEVICE@|${dev_esc}|g" \
	--expression="s|@RELEASE_TAG@|${rel_esc}|g" \
	--expression="s|@VERSION_CODE@|${ver_esc}|g" \
	--expression="s|@KERNEL_RELEASE@|${krel_esc}|g" \
	"${prop_template}" > "${work_dir}/module/module.prop"
chmod 0644 "${work_dir}/module/module.prop"

sed \
	--expression="s|@KERNEL_RELEASE@|${krel_esc}|g" \
	"${script_template}" > "${work_dir}/module/post-fs-data.sh"
chmod 0755 "${work_dir}/module/post-fs-data.sh"

out_abs="$(realpath --canonicalize-missing "${output_zip}")"
mkdir --parents "$(dirname "${out_abs}")"
rm --force "${out_abs}"

(
	cd "${work_dir}/module"
	zip --recurse-paths --quiet "${out_abs}" .
)

printf 'Packaged %s (kernel %s)\n' "${out_abs}" "${kernel_release}"
