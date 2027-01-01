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
