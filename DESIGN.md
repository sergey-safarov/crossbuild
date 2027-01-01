# Fedora 45 cross gcc

The use container is the target architecture and runs under qemu. The compiler is a build-architecture binary, so `gcc`, `as`, and `ld` run on the host CPU. Shell, `rpm`, and `make` inside that container stay emulated.

Packaging follows Developer Toolset: the collection installs beside the stock compiler and is selected with an enable script. Sources are Fedora source RPMs. Every change to those source RPMs is a patch file.

## Developer Toolset model

Developer Toolset leaves `/usr/bin/gcc` and the stock `gcc` RPM in place. Collection packages use a name prefix, install under `/opt/rh/<collection>/root/usr`, and an `enable` script prepends that `bin` directory to `PATH`. This project uses the same install and enable mechanism. The collection compiler also emits a different target architecture.

Do not use the `devtoolset-` prefix. That name means a newer compiler for the same architecture.

## Architectures

- Build arch, the CPU that runs the compiler: `x86_64`, `aarch64`.
- Target arch, the CPU of produced binaries and of the container platform: `x86_64`, `aarch64`, `ppc64le`, `s390x`.
- When build arch equals target arch, do not build a collection. Use the stock Fedora `gcc`.

First pair: build `x86_64`, target `aarch64`.

Later pairs:

- `x86_64` -> `ppc64le`, `x86_64` -> `s390x`
- `aarch64` -> `x86_64`, `aarch64` -> `ppc64le`, `aarch64` -> `s390x`

Docker platforms: `linux/amd64`, `linux/arm64`, `linux/ppc64le`, `linux/s390x`.

GNU triplets: `x86_64-redhat-linux`, `aarch64-redhat-linux`, `ppc64le-redhat-linux`, `s390x-redhat-linux`.

A compiler rebuild inside the target container would produce a target-arch `gcc`, which then runs under qemu. Compiler construction therefore runs on the build arch.

## Package naming

GCC packages use `wisteriabg-gcc-<major>-<build-arch>`. The major is the GCC major version: `16` on Fedora 45, `14` on CentOS Stream 10, AlmaLinux 10, Rocky Linux 10, and RHEL 10. The build arch is the worker CPU, so `x86_64` and `aarch64` workers keep independent package versions. The target architecture stays in the output path `out/<dist_name>/<dist_release>/<target-arch>/<build-arch>/` and in the install prefix.

Fedora 45 first-pair packages:

- `wisteriabg-gcc-16-x86_64-runtime`
- `wisteriabg-gcc-16-x86_64-gcc`
- `wisteriabg-gcc-16-x86_64-cpp`
- `wisteriabg-gcc-16-x86_64-binutils`
- `wisteriabg-gcc-16-x86_64-libgcc`
- `wisteriabg-gcc-16-x86_64-buildroot`

When C++ is enabled, the compiler package is `wisteriabg-gcc-16-x86_64-gcc-c++`.

The same family is reserved for the later Rust toolset, and for sysroots shared by GCC, LLVM, and Rust:

- `wisteriabg-rust-1.90-x86_64-rustc`
- `wisteriabg-rust-1.90-x86_64-cargo`
- `wisteriabg-rust-1.90-x86_64-aarch64-linux-gnu-std`
- `wisteriabg-sysroot-x86_64-aarch64-linux-gnu-glibc2.34`

NEVRA stays `Name-Version-Release.Arch`. RPM `Arch` is the build arch, because that is the CPU of the compiler binaries. The package name also includes the build arch.

- Install prefix: `/opt/crossbuild/aarch64-x86_64/root/usr/bin/gcc`
- Enable script: `/opt/crossbuild/aarch64-x86_64/enable`
- Output: `out/fc/45/aarch64/x86_64/`

Inside the aarch64 container, install the collection with `rpm -Uvh --ignorearch`. After enable, `gcc -dumpmachine` prints `aarch64-redhat-linux`. The stock target `gcc` RPM stays installed.

## Automatic selection

The noarch `wisteriabg-gcc` package installs `/usr/bin/wisteriabg-gcc`. That script sources `/opt/crossbuild/<container-arch>-<native-arch>/enable`. The container arch is the target arch and the native arch is the build arch.

- Container arch comes from the ELF header of `/usr/bin/bash`.
- Native arch comes from `/proc/sys/kernel/arch`, which QEMU does not rewrite. On host kernels older than 6.1, such as EL9, the script falls back to the CPU modalias in sysfs, the kernel release string, architecture-specific kernel files, and the available clock sources. `WISTERIABG_NATIVE_ARCH` overrides detection.
- When both architectures match, the script succeeds and keeps the stock `gcc`. When the matching collection is missing, it fails.
- Output: one RPM in `out/<dist_name>/<dist_release>/<target-arch>/`, shared by every pair for that target.

## Source RPMs

- `gcc-16.2.1-3.fc45.src.rpm`
- `binutils-2.47-1.fc45.src.rpm`

glibc is not rebuilt. The builder uses `sysroot-aarch64-fc45-glibc`. The target container keeps its own `glibc` and `glibc-devel`.

Fedora `gcc.spec` already has cross support for the four targets, disabled by `%global build_cross 0`. Fedora `binutils.spec` cross builds are disabled by `%bcond_with crossbuilds`. Those paths are the starting point. The collection still needs its own prefix, unprefixed `gcc` and `cc` after enable, and a runtime sysroot of `/`.

## Patch rule

Keep the patches that ship inside each source RPM. Apply project changes only from `patches/gcc/` and `patches/binutils/`.

1. Download the source RPM.
2. Install it into an rpmbuild tree.
3. Apply the project patches.
4. Run `rpmbuild`.

## glibc

Fedora 45 uses glibc `2.44` on every arch.

Target glibc, `aarch64`, stays the container system glibc:

- `glibc-2.44-2.fc45.aarch64`
- `glibc-devel-2.44-2.fc45.aarch64`
- `/lib/ld-linux-aarch64.so.1`

Build glibc, `x86_64`, runs the collection compiler inside the aarch64 container. It is packaged as `wisteriabg-gcc-16-x86_64-buildroot` under `/opt/crossbuild/aarch64-x86_64/buildroot`, including `ld-linux-x86-64.so.2`. The compiler is linked to that interpreter and `RUNPATH`. x86_64 glibc is not installed into the container `/lib64`.

Build-time sysroot on the x86_64 builder: `/usr/aarch64-redhat-linux/sys-root/fc45/`. The installed compiler searches the target container root.

Two `libgcc` copies exist: x86_64 `libgcc` for the compiler process, from the buildroot, and aarch64 `libgcc` for produced binaries, from `wisteriabg-gcc-16-x86_64-libgcc`.

# Fedora 45 cross LLVM

The LLVM collection follows the same use-container model as GCC. The aarch64 container runs under qemu. Collection `clang` and `lld` are build-architecture binaries. The LLVM collection is rebuilt once per build/target pair.

First pair: build `x86_64`, target `aarch64`, C with `clang` and `lld`. That pair passed. The GitHub Actions `llvm` workflow adds the Fedora 45 `aarch64` to `x86_64` pair and the CentOS Stream 10 pairs from `x86_64` and `aarch64` to `ppc64le`. Fedora LLVM stays limited to `x86_64` and `aarch64`. CentOS Stream 9, Rocky Linux, AlmaLinux, and RHEL follow later.

Stock Fedora `clang` already contains the aarch64 backend. The collection still rebuilds LLVM because the stock compiler runs as the container architecture, its compiler-rt builtins are for that architecture, and after enable plain `clang` must default to the pair target.

## LLVM packages

Fedora 45 LLVM packages use `wisteriabg-llvm-23-<build-arch>`. The target architecture stays in the output path `out/llvm/<dist_name>/<dist_release>/<target-arch>/<build-arch>/` and in the install prefix.

- `wisteriabg-llvm-23-x86_64-runtime`
- `wisteriabg-llvm-23-x86_64-llvm`
- `wisteriabg-llvm-23-x86_64-libs`
- `wisteriabg-llvm-23-x86_64-devel`
- `wisteriabg-llvm-23-x86_64-static`
- `wisteriabg-llvm-23-x86_64-clang`
- `wisteriabg-llvm-23-x86_64-clang-libs`
- `wisteriabg-llvm-23-x86_64-clang-devel`
- `wisteriabg-llvm-23-x86_64-clang-analyzer`
- `wisteriabg-llvm-23-x86_64-clang-tools-extra`
- `wisteriabg-llvm-23-x86_64-lld`
- `wisteriabg-llvm-23-x86_64-lld-libs`
- `wisteriabg-llvm-23-x86_64-lld-devel`
- `wisteriabg-llvm-23-x86_64-compiler-rt`
- `wisteriabg-llvm-23-x86_64-buildroot`

- Install prefix: `/opt/crossbuild/llvm/aarch64-x86_64/root/usr/bin/clang`
- Enable script: `/opt/crossbuild/llvm/aarch64-x86_64/enable`
- Output: `out/llvm/fc/45/aarch64/x86_64/`

The LLVM prefix stays separate from the GCC prefix, so the LLVM enable script does not replace the GCC enable script.

## LLVM source RPM

- `llvm-23.1.8-2.fc45.src.rpm`
- `llvm-23.1.3-1.el10.src.rpm`

That source RPM builds `llvm`, `clang`, `lld`, and `compiler-rt`. Project changes apply only from `patches/llvm/`. The collection patch turns off the spec `fastclang` extras, the test suite, PGO, and LTO.

The patched spec builds host `clang` and `lld` with default target `aarch64-redhat-linux` and `LLVM_TARGETS_TO_BUILD` set to `AArch64`, then builds aarch64 `compiler-rt` with that `clang`. A clang config file sets `--target`, `-fuse-ld=lld`, and the target compiler-rt resource directory. Distro clang uses libgcc for unwind. The aarch64 sysroot and the verify container supply that libgcc.

Build-architecture glibc and host libraries are packaged as `wisteriabg-llvm-23-x86_64-buildroot` under `/opt/crossbuild/llvm/aarch64-x86_64/buildroot`. Collection LLVM shared libraries stay under `root/usr/lib`. The compiler interpreter is the buildroot loader, and `RPATH` searches `root/usr/lib` and the buildroot.

Fedora 45 and CentOS Stream 10 share `patches/llvm/llvm23.patch`. CentOS Stream 10 has no packaged sysroot, so its build script unpacks the target `glibc`, `glibc-devel`, `kernel-headers`, and `libgcc` RPMs into `/usr/<target-arch>-redhat-linux/sys-root/el10/`.

For `ppc64le`, the collection uses the `PowerPC` backend, the IEEE 128-bit `long double` ABI, and the EL10 CPU baseline `-mcpu=power9 -mtune=power10`. `compiler-rt` builds as `powerpc64le-redhat-linux`, and its output moves to `ppc64le-redhat-linux`, where `clang` looks for it.
