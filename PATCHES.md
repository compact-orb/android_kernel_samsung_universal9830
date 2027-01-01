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

## SUSFS v2.4.0 (`lineage-24.0-ksun-susfs`)

- **Upstream source**: `JackA1ltman/NonGKI_Kernel_Build_2nd` (`mainline`
  branch, `Patches/Patch/susfs_patch_to_4.19.patch`, SUSFS `v2.4.0`), plus
  KernelSU-Next `legacy` SUSFS glue across `drivers/kernelsu/` (11 files)
  and `CONFIG_KSU_SUSFS_*` options in `arch/arm64/configs/ksu.config`.
- **Verbatim upstream kernel files (15 of 22)**: `block/ioprio.c`,
  `fs/Makefile`, `fs/notify/fdinfo.c`, `fs/proc/base.c`,
  `fs/proc/cmdline.c`, `fs/proc/fd.c`, `fs/readdir.c`, `fs/stat.c`,
  `fs/statfs.c`, `fs/super.c`, `include/linux/susfs.h`,
  `include/linux/susfs_def.h`, `kernel/sys.c`, `mm/memory.c`, and
  `scripts/link-vmlinux.sh` match `susfs_patch_to_4.19.patch` verbatim.

### Local fixes and adaptations over upstream SUSFS v2.4.0

7 kernel files and 2 KernelSU-Next glue files carry local fixes or 4.19
tree adaptations:

- **`fs/namei.c` (`lookup_fast`)**: Removed the dead
  `if (d_in_lookup(dentry)) d_lookup_done(dentry);` block in the non-RCU
  `lookup_fast` `sus_path` branch (dentries returned by `__d_lookup()` are
  not in parallel-lookup state).
- **`fs/namespace.c` (`vfs_create_mount`,
  `susfs_get_non_sus_mnt_id_from_mnt`,
  `susfs_get_non_sus_vfsmnt_from_vfsmnt`)**:
  - Tree adaptation: passed `fc->source ?: "none"` instead of
    `name ?: "none"` because LineageOS 4.19 backports `fs_context`.
  - Bugfix in `susfs_get_non_sus_mnt_id_from_mnt()`: guarded
    `mnt ? mnt->mnt_id : orig_mnt->mnt_id` after the parent walk loop.
  - Bugfix in `susfs_get_non_sus_vfsmnt_from_vfsmnt()`: in the
    `!mnt->mnt.mnt_root || IS_ERR(mnt->mnt.mnt_root)` fallback path
    returning `vfsmnt`, added `mntget(vfsmnt)` and a NULL/`IS_ERR`-guarded
    `dget(vfsmnt->mnt_root)` to uphold the caller's refcount contract.
- **`fs/proc/task_mmu.c` (`pagemap_read`)**: Added
  `vma->vm_start <= start_vaddr` before treating a `find_vma()` result as
  covering `start_vaddr` (`find_vma()` returns the first VMA with
  `vm_end > addr`, which may lie above an unmapped gap).
- **`fs/proc_namespace.c` (`show_vfsmnt`, `show_mountinfo`)**: Tree
  adaptation — dropped the `sb->s_op->show_options2` branch and kept
  `sb->s_op->show_options`, as this 4.19 tree does not define
  `show_options2`.
- **`fs/susfs.c` (`susfs_init`)**: Removed a stray trailing `\` after
  `void susfs_init(void) {`.
- **`scripts/kallsyms.c` (`symbol_valid`)**: Added prefix filters
  (`ksu_`, `susfs_`, `kernelsu_`, and exact `ksuver_override`) ahead of
  upstream's static `ksu_susfs_prefixes[]` list so newer KernelSU-Next
  `legacy` symbols are also stripped when
  `CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS=y`.
- **`security/selinux/avc.c` (`avc_dump_query`) &
  `drivers/kernelsu/selinux/selinux.c` (`susfs_is_current_ksu_domain`,
  `susfs_is_current_init_domain`)**: Added `susfs_ksu_sid &&` and
  `susfs_init_sid &&` zero-SID guards so an uninitialized early-boot `0`
  SID cannot falsely match `tsid` or `current_sid()`.
- **`drivers/kernelsu/hook/setuid_hook.c`
  (`is_zygote_isolated_service_uid`)**: Widened the check to
  `uid >= 90000 && uid < 100000` to cover both `app_zygote` isolated
  processes (`90000-98999`) and standard isolated services (`99000-99999`).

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
