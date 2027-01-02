# crossbuild

Cross compiler collections for Fedora 45, CentOS Stream 9, AlmaLinux 9, Rocky Linux 9, RHEL 9, CentOS Stream 10, AlmaLinux 10, Rocky Linux 10, and RHEL 10. The first pair builds on `x86_64` and targets `aarch64`. Fedora 45 also builds the `aarch64` to `x86_64` pair. CentOS Stream 9, AlmaLinux 9, Rocky Linux 9, RHEL 9, CentOS Stream 10, AlmaLinux 10, Rocky Linux 10, and RHEL 10 also build the `x86_64` to `ppc64le` and `s390x` pairs. CentOS Stream 9, AlmaLinux 9, Rocky Linux 9, RHEL 9, CentOS Stream 10, AlmaLinux 10, Rocky Linux 10, and RHEL 10 also build the `aarch64` to `x86_64`, `ppc64le`, and `s390x` pairs. Fedora 45 also builds the LLVM collection for the `x86_64` to `aarch64` pair. The GitLab LLVM jobs build that pair, the Fedora 45 `aarch64` to `x86_64` pair, and the CentOS Stream 10 `x86_64` and `aarch64` to `ppc64le` pairs. The GitHub Actions `llvm` workflow unpacks the distro LLVM RPMs for Fedora 45 and the EL10 family into `/opt/crossbuild/llvm-<major>`, using the distro LLVM major. The GitHub Actions `gcc2` workflow rebuilds GCC and binutils source RPMs for Fedora 45, CentOS Stream 9, AlmaLinux 9, Rocky Linux 9, RHEL 9, and the EL10 family into `/opt/crossbuild/gcc-<major>`. Fedora 45 uses the distro GCC major. The EL 9 and EL 10 families use gcc-toolset-15. The GitHub Actions `rust` workflow builds the Fedora 45 Rust collection for the `x86_64` to `aarch64` pair and the `aarch64` to `x86_64` pair.

```bash
gitlab-ci-local build-aarch64-x86_64 verify-aarch64-x86_64
gitlab-ci-local build-x86_64-aarch64 verify-x86_64-aarch64
gitlab-ci-local llvm-build-aarch64-x86_64 llvm-verify-aarch64-x86_64
gitlab-ci-local rust-build-aarch64-x86_64 rust-verify-aarch64-x86_64
gitlab-ci-local rust-build-x86_64-aarch64 rust-verify-x86_64-aarch64
gitlab-ci-local rust-build-el9-aarch64-x86_64 rust-verify-el9-aarch64-x86_64
gitlab-ci-local rust-build-el10-aarch64-x86_64 rust-verify-el10-aarch64-x86_64
gitlab-ci-local build-el9-aarch64-x86_64 verify-el9-aarch64-x86_64
gitlab-ci-local build-el9-ppc64le-x86_64 verify-el9-ppc64le-x86_64
gitlab-ci-local build-el9-s390x-x86_64 verify-el9-s390x-x86_64
gitlab-ci-local build-el9-x86_64-aarch64 verify-el9-x86_64-aarch64
gitlab-ci-local build-el9-ppc64le-aarch64 verify-el9-ppc64le-aarch64
gitlab-ci-local build-el9-s390x-aarch64 verify-el9-s390x-aarch64
gitlab-ci-local build-alma9-aarch64-x86_64 verify-alma9-aarch64-x86_64
gitlab-ci-local build-alma9-ppc64le-x86_64 verify-alma9-ppc64le-x86_64
gitlab-ci-local build-alma9-s390x-x86_64 verify-alma9-s390x-x86_64
gitlab-ci-local build-alma9-x86_64-aarch64 verify-alma9-x86_64-aarch64
gitlab-ci-local build-alma9-ppc64le-aarch64 verify-alma9-ppc64le-aarch64
gitlab-ci-local build-alma9-s390x-aarch64 verify-alma9-s390x-aarch64
gitlab-ci-local build-rocky9-aarch64-x86_64 verify-rocky9-aarch64-x86_64
gitlab-ci-local build-rocky9-ppc64le-x86_64 verify-rocky9-ppc64le-x86_64
gitlab-ci-local build-rocky9-s390x-x86_64 verify-rocky9-s390x-x86_64
gitlab-ci-local build-rocky9-x86_64-aarch64 verify-rocky9-x86_64-aarch64
gitlab-ci-local build-rocky9-ppc64le-aarch64 verify-rocky9-ppc64le-aarch64
gitlab-ci-local build-rocky9-s390x-aarch64 verify-rocky9-s390x-aarch64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel9-aarch64-x86_64 verify-rhel9-aarch64-x86_64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel9-ppc64le-x86_64 verify-rhel9-ppc64le-x86_64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel9-s390x-x86_64 verify-rhel9-s390x-x86_64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel9-x86_64-aarch64 verify-rhel9-x86_64-aarch64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel9-ppc64le-aarch64 verify-rhel9-ppc64le-aarch64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel9-s390x-aarch64 verify-rhel9-s390x-aarch64
gitlab-ci-local build-el10-aarch64-x86_64 verify-el10-aarch64-x86_64
gitlab-ci-local build-el10-ppc64le-x86_64 verify-el10-ppc64le-x86_64
gitlab-ci-local build-el10-s390x-x86_64 verify-el10-s390x-x86_64
gitlab-ci-local build-el10-x86_64-aarch64 verify-el10-x86_64-aarch64
gitlab-ci-local build-el10-ppc64le-aarch64 verify-el10-ppc64le-aarch64
gitlab-ci-local build-el10-s390x-aarch64 verify-el10-s390x-aarch64
gitlab-ci-local build-alma10-aarch64-x86_64 verify-alma10-aarch64-x86_64
gitlab-ci-local build-alma10-ppc64le-x86_64 verify-alma10-ppc64le-x86_64
gitlab-ci-local build-alma10-s390x-x86_64 verify-alma10-s390x-x86_64
gitlab-ci-local build-alma10-x86_64-aarch64 verify-alma10-x86_64-aarch64
gitlab-ci-local build-alma10-ppc64le-aarch64 verify-alma10-ppc64le-aarch64
gitlab-ci-local build-alma10-s390x-aarch64 verify-alma10-s390x-aarch64
gitlab-ci-local build-rocky10-aarch64-x86_64 verify-rocky10-aarch64-x86_64
gitlab-ci-local build-rocky10-ppc64le-x86_64 verify-rocky10-ppc64le-x86_64
gitlab-ci-local build-rocky10-s390x-x86_64 verify-rocky10-s390x-x86_64
gitlab-ci-local build-rocky10-x86_64-aarch64 verify-rocky10-x86_64-aarch64
gitlab-ci-local build-rocky10-ppc64le-aarch64 verify-rocky10-ppc64le-aarch64
gitlab-ci-local build-rocky10-s390x-aarch64 verify-rocky10-s390x-aarch64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel10-aarch64-x86_64 verify-rhel10-aarch64-x86_64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel10-ppc64le-x86_64 verify-rhel10-ppc64le-x86_64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel10-s390x-x86_64 verify-rhel10-s390x-x86_64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel10-x86_64-aarch64 verify-rhel10-x86_64-aarch64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel10-ppc64le-aarch64 verify-rhel10-ppc64le-aarch64
gitlab-ci-local --variable RHSM_USERNAME="$RHSM_USERNAME" --variable RHSM_PASSWORD="$RHSM_PASSWORD" build-rhel10-s390x-aarch64 verify-rhel10-s390x-aarch64
```

The Fedora jobs download `gcc-16.2.1-3.fc45.src.rpm` and `binutils-2.47-1.fc45.src.rpm`. The Fedora LLVM jobs download `llvm-23.1.8-2.fc45.src.rpm`. The Rust jobs download `rust-1.100.1-1.fc45.src.rpm`, the pinned nightly `2026-12-28`, and the `2026-12-22` beta bootstrap, then build `bpf-linker` 0.13.0. Rust build and verify jobs install the matching GCC and LLVM collections from `anycast-lb` with `dnf list --disablerepo=* --enablerepo=anycast-lb`. The CentOS Stream 10 LLVM jobs download `llvm-23.1.3-1.el10.src.rpm`. The CentOS Stream 9 jobs download `gcc-11.5.0-17.el9.src.rpm` and `binutils-2.35.2-73.el9.src.rpm`. The AlmaLinux 9 jobs download `gcc-11.5.0-17.el9_9.alma.1.src.rpm` and `binutils-2.35.2-72.el9.src.rpm`. The Rocky Linux 9 and RHEL 9 jobs download `gcc-11.5.0-17.el9_9.src.rpm` and `binutils-2.35.2-72.el9.src.rpm`. The CentOS Stream 10 jobs download `gcc-14.4.1-5.el10.src.rpm` and `binutils-2.41-66.el10.src.rpm`. The AlmaLinux 10 jobs download `gcc-14.4.1-5.el10_3.alma.3.src.rpm` and `binutils-2.41-66.el10_3.alma.1.src.rpm`. The Rocky Linux 10 and RHEL 10 jobs download `gcc-14.4.1-5.el10_3.src.rpm` and `binutils-2.41-66.el10_3.src.rpm`. The RHEL 9 jobs register with `RHSM_USERNAME` and `RHSM_PASSWORD`, enable the RHEL 9 BaseOS, AppStream, CodeReady Linux Builder, and source repositories for the container architecture, and keep the UBI 9 repositories available for target-architecture sysroot downloads. The RHEL 10 jobs register with `RHSM_USERNAME` and `RHSM_PASSWORD`, enable the RHEL 10 BaseOS, AppStream, CodeReady Linux Builder, and source repositories for the container architecture, and keep the UBI 10 repositories available for target-architecture sysroot downloads. Verify jobs use the matching entitled RHEL repositories when the subscription includes that architecture, and otherwise install the stock compiler from UBI. CentOS Stream 9, AlmaLinux 9, Rocky Linux 9, RHEL 9, CentOS Stream 10, AlmaLinux 10, Rocky Linux 10, and RHEL 10 build `patchelf` 0.19.3 because the EPEL 10 package corrupts the collection linker. Fedora GCC packages use `wisteriabg-gcc-16-<build-arch>-*`. Fedora and CentOS Stream 10 LLVM packages use `wisteriabg-llvm-23-<build-arch>-*`. CentOS Stream 9, AlmaLinux 9, Rocky Linux 9, and RHEL 9 GCC packages use `wisteriabg-gcc-11-<build-arch>-*`. CentOS Stream 10, AlmaLinux 10, Rocky Linux 10, and RHEL 10 GCC packages use `wisteriabg-gcc-14-<build-arch>-*`. The build arch keeps `x86_64` and `aarch64` worker packages independently versioned. Target packages use the same build-arch names, for example `wisteriabg-gcc-16-x86_64-gcc`. The target architecture stays in the output path. Distro identity stays in the RPM Release: CentOS Stream 9 keeps `.el9`, AlmaLinux 9 keeps `.el9.alma.N` from the source spec, Rocky Linux 9 and RHEL 9 keep `.el9`, CentOS Stream 10, Rocky Linux, and RHEL keep `.el10`, AlmaLinux keeps `.el10.alma.N` from the source spec. The jobs apply the matching patches in `patches/`, build the collection RPMs, install them in a target-architecture container of the same distribution, and check that the enabled compiler emits binaries for that target.

The GitLab pipeline defines the build and verify jobs once in `.gitlab-ci/pair.yml`. `.gitlab-ci.yml` includes that file once per pair and passes the pair's parameters as inputs. Both CI systems run the scripts in `scripts/gcc/`, and the LLVM jobs run `scripts/llvm/`. The Rust jobs run `scripts/rust/`. The host that runs GitLab jobs needs QEMU `binfmt_misc` emulation for containers of other architectures.

GitHub Actions runs the same GCC pairs in the `gcc` workflow. The `rust` workflow calls `.github/workflows/rust-pair.yml` for the Fedora 45 Rust pairs. The `llvm` workflow calls `.github/workflows/llvm-build.yml` once per distro. llvm builds one RPM set per distro and build arch by unpacking that distro's LLVM packages, then verifies each pipeline target container. The `gcc2` workflow calls `.github/workflows/gcc2-build.yml` once per distro. gcc2 builds one RPM set per distro and build arch by rebuilding that distro's GCC and binutils source RPMs for every non-native pipeline target, then verifies each pipeline target container. Build and verify jobs use GitHub-hosted `x86_64` or `aarch64` runners that match the build architecture. Verify jobs run the target-architecture container under QEMU on that runner. RHEL jobs register with the repository secrets `RHSM_USERNAME` and `RHSM_PASSWORD`. Those RHEL jobs run on `push` and `workflow_dispatch` in the base repository.

## llvm2

The llvm2 jobs run `scripts/llvm2/`. They download the distro `llvm`, `clang`, `lld`, and `compiler-rt` RPMs, unpack them into `/opt/crossbuild/llvm-<major>/root/usr`, keep the static backends for every pipeline target plus `BPF`, copy host libraries into `/opt/crossbuild/llvm-<major>/buildroot/lib64`, and `patchelf` the relocated tools to that buildroot. Fedora 45 and CentOS Stream 10 use LLVM 23. AlmaLinux 10, Rocky Linux 10, and RHEL 10 use LLVM 22. The packages follow the distro LLVM split: `filesystem`, `libs`, `llvm`, `devel`, `static`, `clang`, `clang-libs`, `clang-devel`, `clang-resource-filesystem`, `clang-analyzer`, `clang-tools-extra`, `lld`, `lld-libs`, `lld-devel`, `compiler-rt`, plus the collection `runtime` enable script and `buildroot`. Those RPMs are published separately from the current `wisteriabg-llvm-23-<build-arch>-*` rebuild packages. Installing the clang RPM writes `clang.cfg` for the container architecture. Output goes to `out/<dist_name>/<dist_release>/llvm2/<build-arch>/`.

The `wisteriabg/llvm` tags are multi-arch builds of those llvm2 RPMs for Fedora 45, CentOS Stream 9/10, AlmaLinux 9/10, Rocky Linux 9/10, and RHEL 9/10. `scripts/llvm2/fc45-image.sh` downloads the matching `llvm2-<distro>-x86_64` and `llvm2-<distro>-aarch64` artifacts from an `llvm` run, installs the matching native packages, smoke-tests `linux/amd64` and `linux/arm64`, and can push `wisteriabg/llvm:<distro>`. The GitHub Actions `llvm-image` workflow does the same from a `run_id` for every distro, then updates the Docker Hub description from [`docker/llvm/README.md`](docker/llvm/README.md). The first published image used run `53265564279`.

```bash
bash scripts/llvm2/fc45-image.sh --run-id 53265564279
bash scripts/llvm2/fc45-image.sh --distro el9 --run-id 53265564279 --push
```

## gcc2

The gcc2 jobs run `scripts/gcc2/`. Fedora 45 downloads the distro `gcc` and `binutils` source RPMs. CentOS Stream 9, AlmaLinux 9, Rocky Linux 9, RHEL 9, CentOS Stream 10, AlmaLinux 10, Rocky Linux 10, and RHEL 10 download the `gcc-toolset-15-gcc` and `gcc-toolset-15-binutils` source RPMs. The jobs rebuild a cross compiler and binutils for every pipeline target other than the build arch, install those tools under `/opt/crossbuild/gcc-<major>/root/usr`, copy host libraries into `/opt/crossbuild/gcc-<major>/buildroot/lib64`, and `patchelf` the collection tools to that buildroot. Fedora 45 uses GCC 16. The EL 9 and EL 10 families use GCC 15. The packages are `wisteriabg-gcc-<major>-runtime` and `wisteriabg-gcc-<major>-buildroot`. Those RPMs are published separately from the current `wisteriabg-gcc-<major>-<build-arch>-*` pair packages. The staged tree keeps triplet names such as `aarch64-redhat-linux-gcc`. Installing the runtime RPM links unprefixed `gcc`, `as`, and `ld` to the container architecture. Output goes to `out/<dist_name>/<dist_release>/gcc2/<build-arch>/`.

## wisteriabg-gcc

`packages/wisteriabg-gcc/` builds a noarch RPM with the `wisteriabg-gcc` script. The script detects the native CPU architecture and the container architecture, then sources `/opt/crossbuild/<container-arch>-<native-arch>/enable`. Install it in the container next to the matching GCC collection.

```bash
rpmbuild -bb --define "_sourcedir $PWD/packages/wisteriabg-gcc" packages/wisteriabg-gcc/wisteriabg-gcc.spec

. wisteriabg-gcc                 # enable the collection in the current shell
wisteriabg-gcc gcc -dumpmachine  # run one command with the collection enabled
wisteriabg-gcc                   # start a shell with the collection enabled
```

Both CI systems run `scripts/gcc/wisteriabg-gcc-build.sh` once per distribution. It places one `wisteriabg-gcc` RPM in `out/<dist_name>/<dist_release>/<target-arch>/`, shared by all pairs for that target. For example, `out/el/9/s390x/` holds the RPM for both `el9-s390x-x86_64` and `el9-s390x-aarch64`. The GitLab jobs are named `build-wisteriabg-gcc-<dist>`, such as `gitlab-ci-local build-wisteriabg-gcc-fc45`. The GitHub Actions `gcc` workflow uploads the same RPMs as `wisteriabg-gcc-<dist>` artifacts. The RHEL jobs for this package use the UBI repositories and need no subscription.

See [DESIGN.md](DESIGN.md) for architecture roles, glibc, and package names.
