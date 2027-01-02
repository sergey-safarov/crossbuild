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

- `wisteriabg-rust-1.103-x86_64-rustc`
- `wisteriabg-rust-1.103-x86_64-cargo`
- `wisteriabg-rust-1.103-x86_64-aarch64-unknown-linux-gnu-std`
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

First pair: build `x86_64`, target `aarch64`, C with `clang` and `lld`. That pair passed. The GitLab LLVM jobs add the Fedora 45 `aarch64` to `x86_64` pair and the CentOS Stream 10 pairs from `x86_64` and `aarch64` to `ppc64le`. Fedora LLVM stays limited to `x86_64` and `aarch64`. CentOS Stream 9, Rocky Linux, AlmaLinux, and RHEL follow later.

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

The patched spec builds host `clang` and `lld` with default target `aarch64-redhat-linux` and `LLVM_TARGETS_TO_BUILD` set to the host backend, the pair target, and `BPF`, then builds aarch64 `compiler-rt` with that `clang`. Clang's default target stays the pair target. The extra backends let the Rust collection compile host build scripts and BPF programs with the same `libLLVM`. A clang config file sets `--target`, `-fuse-ld=lld`, and the target compiler-rt resource directory. Distro clang uses libgcc for unwind. The aarch64 sysroot and the verify container supply that libgcc.

Build-architecture glibc and host libraries are packaged as `wisteriabg-llvm-23-x86_64-buildroot` under `/opt/crossbuild/llvm/aarch64-x86_64/buildroot`. Collection LLVM shared libraries stay under `root/usr/lib`. The compiler interpreter is the buildroot loader, and `RPATH` searches `root/usr/lib` and the buildroot.

Fedora 45 and CentOS Stream 10 share `patches/llvm/llvm23.patch`. CentOS Stream 10 has no packaged sysroot, so its build script unpacks the target `glibc`, `glibc-devel`, `kernel-headers`, and `libgcc` RPMs into `/usr/<target-arch>-redhat-linux/sys-root/el10/`.

For `ppc64le`, the collection uses the `PowerPC` backend, the IEEE 128-bit `long double` ABI, and the EL10 CPU baseline `-mcpu=power9 -mtune=power10`. `compiler-rt` builds as `powerpc64le-redhat-linux`, and its output moves to `ppc64le-redhat-linux`, where `clang` looks for it.

# llvm2 distro LLVM unpack

The GitHub Actions `llvm` workflow unpacks distro LLVM binary RPMs instead of rebuilding the source RPM. One build-arch RPM set serves every pipeline target of that distro. Fedora 45 keeps the `X86`, `AArch64`, and `BPF` static backends. The EL10 family also keeps `PowerPC` and `SystemZ`. Distro `libLLVM.so` still contains the distro backend list.

The collection major follows the distro LLVM RPM. Fedora 45 and CentOS Stream 10 ship LLVM 23. AlmaLinux 10, Rocky Linux 10, and RHEL 10 ship LLVM 22.

- Install prefix: `/opt/crossbuild/llvm-<major>/root/usr/bin/clang`
- Enable script: `/opt/crossbuild/llvm-<major>/enable`
- Buildroot: `/opt/crossbuild/llvm-<major>/buildroot/lib64`
- Output: `out/<dist_name>/<dist_release>/llvm2/<build-arch>/`

Packages follow the distro LLVM split:

- `wisteriabg-llvm-<major>-filesystem`
- `wisteriabg-llvm-<major>-libs`
- `wisteriabg-llvm-<major>-llvm`
- `wisteriabg-llvm-<major>-devel`
- `wisteriabg-llvm-<major>-static`
- `wisteriabg-llvm-<major>-clang`
- `wisteriabg-llvm-<major>-clang-libs`
- `wisteriabg-llvm-<major>-clang-devel`
- `wisteriabg-llvm-<major>-clang-resource-filesystem`
- `wisteriabg-llvm-<major>-clang-analyzer`
- `wisteriabg-llvm-<major>-clang-tools-extra`
- `wisteriabg-llvm-<major>-lld`
- `wisteriabg-llvm-<major>-lld-libs`
- `wisteriabg-llvm-<major>-lld-devel`
- `wisteriabg-llvm-<major>-compiler-rt`
- `wisteriabg-llvm-<major>-runtime`
- `wisteriabg-llvm-<major>-buildroot`

These names omit the build arch. The llvm2 RPMs are published separately from the current `wisteriabg-llvm-23-<build-arch>-*` rebuild packages. `filesystem` owns the collection prefix directories. `libs` owns `libLLVM.so.*`, `libLLVM-<major>.so`, `libLTO.so*`, `libRemarks.so*`, and `LLVMgold.so`. EL9 and EL10 also ship the compat `libLLVM.so.22.1` in `libs`. `runtime` owns the enable script.

The clang RPM postinstall reads the container architecture from `/usr/bin/bash` and writes `clang.cfg` with `--target=<container-arch>-redhat-linux`, `-fuse-ld=lld`, `--sysroot=/`, and the collection resource directory. EL10 `ppc64le` also gets `-mcpu=power9 -mtune=power10`. Host libraries needed to run the build-arch tools are copied into the buildroot, and the relocated ELFs use that loader and `RPATH`.

# gcc2 build-arch GCC rebuild

The GitHub Actions `gcc2` workflow rebuilds GCC and binutils source RPMs. One build-arch RPM set serves every pipeline target of that distro. GCC is a single-target compiler, so each non-native target gets its own cross `gcc`, `cc1`, `libgcc`, and binutils in the same prefix.

The collection major follows the rebuilt GCC RPM. Fedora 45 ships GCC 16. CentOS Stream 9, AlmaLinux 9, Rocky Linux 9, RHEL 9, CentOS Stream 10, AlmaLinux 10, Rocky Linux 10, and RHEL 10 rebuild gcc-toolset-15, so those collections use GCC 15.

- Install prefix: `/opt/crossbuild/gcc-<major>/root/usr/bin/<target>-redhat-linux-gcc`
- Enable script: `/opt/crossbuild/gcc-<major>/enable`
- Buildroot: `/opt/crossbuild/gcc-<major>/buildroot/lib64`
- Output: `out/<dist_name>/<dist_release>/gcc2/<build-arch>/`

Packages:

- `wisteriabg-gcc-<major>-runtime`
- `wisteriabg-gcc-<major>-buildroot`

These names omit the build arch. The gcc2 RPMs are published separately from the current `wisteriabg-gcc-<major>-<build-arch>-*` pair packages.

The staged prefix keeps triplet tool names. The runtime RPM postinstall reads the container architecture from `/usr/bin/bash` and, when that target compiler is present, links unprefixed `gcc`, `cc`, `as`, `ld`, and the other collection tools to the matching triplet names. Host libraries needed to run the build-arch tools are copied into the buildroot, and the collection ELFs use that loader and `RPATH`. Fedora 45 uses the packaged `sysroot-<arch>-fc45-glibc`. The EL9 family unpacks each target `glibc`, `glibc-devel`, `kernel-headers`, `libgcc`, and `glibc-headers` when that package exists, into `/usr/<target-arch>-redhat-linux/sys-root/el9/`. EL10 unpacks each target `glibc`, `glibc-devel`, `kernel-headers`, and `libgcc` into `/usr/<target-arch>-redhat-linux/sys-root/el10/`. EL9 `ppc64le` keeps the power9/power9 defaults, and `s390x` keeps z14/z15. EL10 `ppc64le` keeps the power9/power10 defaults, and `s390x` keeps z14/z16.

# Rust 1.103 nightly collection

Rust is one compiler for every target. The GCC and LLVM collections stay per target pair. The Rust collection installs beside the stock `rust` RPM, and an enable script selects it. `rustc` and `cargo` are build-arch binaries. Target code is produced with `--target`, the matching std package, collection LLVM for codegen, and the collection GCC linker.

Packaged `rustc`, `cargo`, and `bpf-linker` use and Require the crossbuild GCC and LLVM packages from `anycast-lb` at `https://repo.anycast-lb.net/rpm`.

## Sources and pins

- Start from `rust-1.100.1-1.fc45.src.rpm` and keep the patches that ship inside it.
- Update that spec to the dated nightly `2026-12-28`: `rustc 1.103.0-nightly (69d1f356e 2026-12-27)`, source `https://static.rust-lang.org/dist/2026-12-28/rustc-nightly-src.tar.xz`.
- Bootstrap from that nightly's stage0 beta dated `2026-12-22`. Fedora 45's own rust `1.100.1` cannot bootstrap 1.103.
- RPM `Version` is `1.103.0~nightly`. The collection name uses `1.103`.
- Every project change to the unpacked Fedora spec stays in `patches/rust/fc45.patch`.
- CentOS Stream 9/10, AlmaLinux 9/10, Rocky Linux 9/10, and RHEL 9/10 rebuild this same Fedora 45 source RPM. The binary RPMs are rebuilt on each distro.
- `bpf-linker` is a separate package, version 0.13.0, built with the collection nightly `rustc` and the collection LLVM.

## Rust packages

- `wisteriabg-rust-1.103-<build-arch>-runtime`
- `wisteriabg-rust-1.103-<build-arch>-rustc`
- `wisteriabg-rust-1.103-<build-arch>-cargo`
- `wisteriabg-rust-1.103-<build-arch>-std`
- `wisteriabg-rust-1.103-<build-arch>-src`
- `wisteriabg-rust-1.103-<build-arch>-<rust-target>-std`
- `wisteriabg-rust-1.103-<build-arch>-bpf-linker`
- `wisteriabg-rust-1.103-<build-arch>-buildroot`

Rust triples:

- `x86_64-unknown-linux-gnu`
- `aarch64-unknown-linux-gnu`
- `powerpc64le-unknown-linux-gnu`
- `s390x-unknown-linux-gnu`
- `bpfel-unknown-none` for little-endian BPF
- `bpfeb-unknown-none` for `s390x`

- Install prefix: `/opt/crossbuild/rust/<target-arch>-<build-arch>/root/usr`
- Enable script: `/opt/crossbuild/rust/<target-arch>-<build-arch>/enable`
- Output: `out/rust/<dist_name>/<dist_release>/<target-arch>/<build-arch>/`

GCC stays at `/opt/crossbuild/<target-arch>-<build-arch>/root/usr`. LLVM stays at `/opt/crossbuild/llvm-23/root/usr`. The three prefixes stay separate.

The Rust enable script prepends the Rust `bin` directory, sources the GCC enable script for that pair, and points `llvm-config` and the `libLLVM` search path at the LLVM collection. Cargo's Linux linker is the collection GCC `cc`. Cargo build scripts and procedural macros use a host linker from the Rust buildroot that emits build-arch binaries.

`rustc` is linked against collection `libLLVM.so.23.1`. Its interpreter and `RUNPATH` use the LLVM collection buildroot and LLVM library directory. `bpf-linker` uses the same LLVM libraries.

RPM Requires:

- `wisteriabg-rust-1.103-<build-arch>-rustc` Requires `wisteriabg-llvm-23-filesystem`, `wisteriabg-llvm-23-libs`, and `wisteriabg-llvm-23-buildroot`
- `wisteriabg-rust-1.103-<build-arch>-bpf-linker` Requires the same LLVM packages and the collection `rustc`
- each Linux `*-std` package Requires `wisteriabg-gcc-<major>-<build-arch>-gcc`
- `wisteriabg-rust-1.103-<build-arch>-runtime` Requires `wisteriabg-gcc`

GCC major is `16` on Fedora 45, `14` on EL10, and `11` on EL9. LLVM collection packages use major `23` and the llvm2 distro-style names, including `wisteriabg-llvm-23-libs` and `wisteriabg-llvm-23-devel`. The `libLLVM` that `rustc` loads is the llvm2 library at `/opt/crossbuild/llvm-23/root/usr/lib/libLLVM.so.23.1`. Cargo's Linux linker is the collection GCC `cc`. The rust patch raises `min_llvm_version` to 22. Building the Rust collection installs `wisteriabg-llvm-23-devel` for `llvm-config`.

BPF needs nightly `rust-src` and `-Z build-std=core`.

The GitHub Actions `rust` workflow builds Fedora 45 Rust for the `x86_64` to `aarch64` pair and the `aarch64` to `x86_64` pair. Build jobs run on a GitHub-hosted runner that matches the build architecture. Verify jobs run the target-architecture container under QEMU on that runner. Output stays in `out/rust/fc/45/<target-arch>/<build-arch>/`.
