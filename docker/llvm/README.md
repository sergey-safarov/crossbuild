# wisteriabg/llvm

Fedora 45 image with the llvm2 collection installed from GitHub Actions artifacts.

Tag `fc45` is a multi-arch manifest for `linux/amd64` and `linux/arm64`. Each platform installs the matching native `wisteriabg-llvm-23` RPMs from the `llvm2` workflow:

- `linux/amd64` uses the `llvm2-fc45-x86_64` artifact
- `linux/arm64` uses the `llvm2-fc45-aarch64` artifact

The collection lives under `/opt/crossbuild/llvm-23`. `clang`, `clang++`, `llc`, and `ld` from that prefix are first on `PATH`. The image also installs the stock `clang` RPM, so `/usr/bin/clang` remains available. Installing the collection clang RPM writes `clang.cfg` for the container architecture, so `clang -dumpmachine` reports `x86_64-redhat-linux-gnu` or `aarch64-redhat-linux-gnu`.

The image also installs `gcc`, `glibc-devel`, `libgcc`, `make`, and `file` so a small C program can be built with collection `clang`.

```bash
docker pull wisteriabg/llvm:fc45
docker run --rm wisteriabg/llvm:fc45 clang -dumpmachine
docker run --rm -v "$PWD:/work" wisteriabg/llvm:fc45 clang hello.c -o hello
```

The first published `fc45` image was built from llvm2 run [53265564279](https://github.com/sergey-safarov/crossbuild/actions/runs/53265564279).
