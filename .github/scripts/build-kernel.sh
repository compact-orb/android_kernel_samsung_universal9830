#!/usr/bin/env bash
# Build universal9830 kernel Image and Module.symvers matching LineageOS.

set -o errexit
set -o nounset
set -o pipefail

clang_dir=""
device=""
local_version=""
out_dir="out"

while [[ $# -gt 0 ]]; do
	case "$1" in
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
		*)
			printf 'Unknown argument: %s\n' "$1" >&2
			exit 1
			;;
	esac
done

if [[ -z "${clang_dir}" || -z "${device}" ]]; then
	printf 'Usage: %s --clang-dir DIR --device DEV ' "$0" >&2
	printf '[--local-version STR] [--out-dir DIR]\n' >&2
	exit 1
fi

export PATH="${clang_dir}/bin:${PATH}"

jobs="$(nproc)"
make_args=(
	--jobs="${jobs}"
	"O=${out_dir}"
	"ARCH=arm64"
	"LLVM=1"
	"LLVM_IAS=1"
)

make "${make_args[@]}" \
	exynos9830_defconfig "${device}.config" ksu.config

make "${make_args[@]}" \
	"LOCALVERSION=${local_version}" \
	Image modules

image_path="${out_dir}/arch/arm64/boot/Image"
if [[ ! -f "${image_path}" ]]; then
	printf 'Error: kernel Image not found at %s\n' "${image_path}" >&2
	exit 1
fi

symvers_path="${out_dir}/Module.symvers"
if [[ ! -f "${symvers_path}" ]]; then
	printf 'Error: Module.symvers not found at %s\n' "${symvers_path}" >&2
	exit 1
fi

uts_file="${out_dir}/include/generated/utsrelease.h"
if [[ -f "${uts_file}" ]]; then
	cat "${uts_file}"
fi
