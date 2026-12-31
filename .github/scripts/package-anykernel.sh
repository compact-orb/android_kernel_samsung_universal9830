#!/usr/bin/env bash
# Package a built kernel Image into a flashable AnyKernel3 zip.

set -o errexit
set -o nounset
set -o pipefail

anykernel_dir=""
device=""
image_path=""
kernel_string=""
output_zip=""
template_path=".github/anykernel/anykernel.sh.in"

while [[ $# -gt 0 ]]; do
	case "$1" in
		--anykernel-dir)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			anykernel_dir="$2"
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
		--image)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			image_path="$2"
			shift 2
			;;
		--kernel-string)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			kernel_string="$2"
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
		--template)
			if [[ $# -lt 2 ]]; then
				printf 'Missing value for %s\n' "$1" >&2
				exit 1
			fi
			template_path="$2"
			shift 2
			;;
		*)
			printf 'Unknown argument: %s\n' "$1" >&2
			exit 1
			;;
	esac
done

if [[ -z "${anykernel_dir}" || -z "${device}" || -z "${image_path}" \
	|| -z "${kernel_string}" || -z "${output_zip}" ]]; then
	printf 'Error: missing required packaging arguments\n' >&2
	exit 1
fi

stage_dir="$(mktemp --directory)"
trap 'rm --force --recursive "${stage_dir}"' EXIT

cp --force --recursive "${anykernel_dir}/." "${stage_dir}/"
rm --force --recursive "${stage_dir}/.git" \
	"${stage_dir}/.github" \
	"${stage_dir}/README.md"

cp --force "${image_path}" "${stage_dir}/Image"

ks_esc="${kernel_string//\\/\\\\}"
ks_esc="${ks_esc//&/\\&}"
ks_esc="${ks_esc//|/\\|}"

dev_esc="${device//\\/\\\\}"
dev_esc="${dev_esc//&/\\&}"
dev_esc="${dev_esc//|/\\|}"

sed \
	--expression="s|@KERNEL_STRING@|${ks_esc}|g" \
	--expression="s|@DEVICE@|${dev_esc}|g" \
	"${template_path}" > "${stage_dir}/anykernel.sh"

out_abs="$(realpath --canonicalize-missing "${output_zip}")"
mkdir --parents "$(dirname "${out_abs}")"
rm --force "${out_abs}"

(
	cd "${stage_dir}"
	zip --recurse-paths --quiet "${out_abs}" .
)

printf 'Packaged %s\n' "${out_abs}"
