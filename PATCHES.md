# Upstream Patches and Local Deviations

This file records the exact upstream sources vendored into this kernel tree
and every local deviation applied on top of them, so future rebases onto
newer LineageOS/CIP releases or other `universal9830`/4.19 trees can separate
verbatim upstream code from local fixes and kernel adaptations.

## KernelSU-Next (`lineage-24.0-ksun`)

- **Upstream source**: `KernelSU-Next/KernelSU-Next`, `legacy` branch,
  commit `aff55cb161b41be6668079b32db9b8609c7640fa` (v3.4.2 / UAPI 7),
  vendored under `drivers/kernelsu/` (omitting editor files `.clangd` and
  `.vscode/`).
- **Kernel integration**:
  - Wired `drivers/Kconfig` and `drivers/Makefile`.
  - Replaced `arch/arm64/configs/ksu.config` with the `universal9830`
    fragment (`c1s`, `c2s`, `r8s`, `x1s`, `y2s`, `z3s`).
  - Added `atomic_t filter_count` to `struct seccomp` in
    `include/linux/seccomp.h` for KernelSU-Next seccomp cache support.
  - Added `CONFIG_KSU_MANUAL_HOOK` inline call sites in
    `drivers/input/input.c`, `fs/exec.c`, `fs/open.c`, `fs/read_write.c`,
    `fs/stat.c`, and `kernel/reboot.c`.

### Local deviations from upstream KernelSU-Next (`aff55cb`)

Only two files under `drivers/kernelsu/` differ from upstream `aff55cb`:

- **`drivers/kernelsu/Kbuild`**: Added `KSU_VERSION_OVERRIDE ?= 33337`
  (`30000 + 3048 + 289`) and `KSU_VERSION_TAG_OVERRIDE ?= v3.4.2`, and
  changed the fallback `else` branches to `else ifndef KSU_VERSION_OVERRIDE`
  / `else ifndef KSU_VERSION_TAG_OVERRIDE`. Keeps vendored (non-submodule)
  builds reporting the real version without missing-`.git` warnings. Update
  both overrides whenever re-vendoring a newer KernelSU-Next commit.
- **`drivers/kernelsu/runtime/ksud_integration.c` & `fs/stat.c`
  (`vfs_statx_fd`)**: Added `ksu_handle_vfs_fstat(int fd, loff_t
  *kstat_size_ptr)` under `#ifndef KSU_KPROBES_HOOK` for manual-hook
  Android 17 `init.rc` `fstat` size adjustment, and called it in
  `vfs_statx_fd()` *before* `fdput(f)` (only when `!error`) so `fd` is not
  inspected after releasing the file reference. Drop the helper if upstream
  adds manual-hook `vfs_fstat` support natively.

## AmneziaWG Kernel Module (CI out-of-tree)

- **Upstream source**: `amnezia-vpn/amneziawg-linux-kernel-module`, commit
  `63ed35de3d3f135b17e8eae0b84949e7700303be` (version `3.1.20261113-02`),
  pinned by SHA in `.github/workflows/build.yml` and built out-of-tree
  against each device's `Image` + `Module.symvers` (no changes to kernel
  sources or `Image`).
- **Packaging**: Published alongside `AnyKernel3-<device>-<release_tag>.zip`
  as a KernelSU systemless module (`AmneziaWG-<device>-<release_tag>.zip`)
  containing only stripped `amneziawg.ko`, `module.prop`, and
  `post-fs-data.sh` (no userspace tools). `post-fs-data.sh` runs in early
  boot before other modules' `service.sh` and guards `insmod` with an exact
  `uname -r` match so mismatched kernels skip cleanly without blocking boot.

### Local 4.19.325 compat patch

Applied from `.github/amneziawg/0001-compat-4.19-lineageos.patch`:

- **`src/Kbuild` & `src/compat/compat.h`**: Detect
  `include/crypto/chacha20poly1305.h` in the kernel tree and set
  `-DCOMPAT_KERNEL_HAS_CRYPTO_LIB`, skipping the bundled Zinc crypto build
  and linking directly against `vmlinux`'s built-in mainline 5.6+ crypto API
  (`chacha20poly1305_*`, `blake2s_*`, `curve25519_*`).
- **`src/compat/Kbuild.include` & `src/compat/compat.h`**: Auto-detect
  helpers already backported into LineageOS 4.19.325
  (`ktime_get_coarse_boottime_ns`, `ip_tunnel_parse_protocol`,
  `dst_cache_reset_now`, `skb_queue_empty_lockless`) so `compat.h` does not
  redefine them while keeping `ip_tunnel_header_ops` intact.
- **`src/compat/compat.h`**: Guard `DEV_STATS_INC` / `DEV_STATS_ADD` with
  `#ifndef` (upstream omits them for `>= 4.19.296`, which this Samsung
  4.19.325 tree lacks) and map `timer_delete_sync()` to `del_timer_sync()`.
