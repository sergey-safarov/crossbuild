# wisteriabg/llvm

Distro images with the llvm2 collection installed from GitHub Actions artifacts.

Each tag is a multi-arch manifest for `linux/amd64` and `linux/arm64`. Each platform installs the matching native collection RPMs from the `llvm` workflow:

| Tag | Base image | Artifacts |
| --- | --- | --- |
| `fc45` | `fedora:45` | `llvm2-fc45-x86_64`, `llvm2-fc45-aarch64` |
| `el9` | `quay.io/centos/centos:stream9` | `llvm2-el9-x86_64`, `llvm2-el9-aarch64` |
| `alma9` | `almalinux:9` | `llvm2-alma9-x86_64`, `llvm2-alma9-aarch64` |
| `rocky9` | `rockylinux:9` | `llvm2-rocky9-x86_64`, `llvm2-rocky9-aarch64` |
| `rhel9` | `registry.access.redhat.com/ubi9/ubi:9.9` | `llvm2-rhel9-x86_64`, `llvm2-rhel9-aarch64` |
| `el10` | `quay.io/centos/centos:stream10` | `llvm2-el10-x86_64`, `llvm2-el10-aarch64` |
| `alma10` | `almalinux:10` | `llvm2-alma10-x86_64`, `llvm2-alma10-aarch64` |
| `rocky10` | `rockylinux:10` | `llvm2-rocky10-x86_64`, `llvm2-rocky10-aarch64` |
| `rhel10` | `registry.access.redhat.com/ubi10/ubi:10.3` | `llvm2-rhel10-x86_64`, `llvm2-rhel10-aarch64` |

The collection lives under `/opt/crossbuild/llvm-<major>`, using the LLVM major from those RPMs. `clang`, `clang++`, `llc`, and `ld` from that prefix are first on `PATH`. The image also installs the stock `clang` RPM, so `/usr/bin/clang` remains available. Installing the collection clang RPM writes `clang.cfg` for the container architecture, so `clang -dumpmachine` reports `x86_64-redhat-linux-gnu` or `aarch64-redhat-linux-gnu`.

The image also installs `gcc`, `glibc-devel`, `libgcc`, `make`, and `file` so a small C program can be built with collection `clang`.

```bash
docker pull wisteriabg/llvm:fc45
docker run --rm wisteriabg/llvm:fc45 clang -dumpmachine
docker run --rm -v "$PWD:/work" wisteriabg/llvm:el9 clang hello.c -o hello
```

The first published images used run [53265564279](https://github.com/sergey-safarov/crossbuild/actions/runs/53265564279).
