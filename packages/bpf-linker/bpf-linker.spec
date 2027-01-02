%global crossbuild_collection 1
%{!?target_arch:%{error:target_arch must be defined}}
%global debug_package %{nil}
%global __os_install_post %{nil}

Name:           wisteriabg-rust-1.103-%{_arch}-bpf-linker
Version:        0.13.0
Release:        1%{?dist}
Summary:        Collection BPF static linker
License:        MIT OR Apache-2.0
URL:            https://github.com/aya-rs/bpf-linker
Source0:        bpf-linker-%{version}.crate
ExclusiveArch:  %{_arch}
AutoReqProv:    no
BuildRequires:  gcc
BuildRequires:  gcc-c++
BuildRequires:  file
BuildRequires:  patchelf

%define crossbuild_root /opt/crossbuild/rust/%{target_arch}-%{_arch}
%define crossbuild_prefix %{crossbuild_root}/root/usr
%define crossbuild_libdir %{crossbuild_root}/buildroot/lib64
%define llvm_collection_root /opt/crossbuild/llvm-23
%define llvm_collection_prefix %{llvm_collection_root}/root/usr
%define llvm_collection_libdir %{llvm_collection_root}/buildroot/lib64

Requires:       wisteriabg-llvm-23-filesystem
Requires:       wisteriabg-llvm-23-libs
Requires:       wisteriabg-llvm-23-buildroot
Requires:       wisteriabg-rust-1.103-%{_arch}-rustc

%if "%{_arch}" == "x86_64"
%define crossbuild_interp %{llvm_collection_libdir}/ld-linux-x86-64.so.2
%elif "%{_arch}" == "aarch64"
%define crossbuild_interp %{llvm_collection_libdir}/ld-linux-aarch64.so.1
%else
%{error:unsupported build arch %{_arch}}
%endif

%description
bpf-linker 0.13.0 built with the Rust 1.103 nightly collection and LLVM 23.

%prep
rm -rf %{_builddir}/%{name}-%{version}
mkdir -p %{_builddir}/%{name}-%{version}
tar -xf %{SOURCE0} -C %{_builddir}/%{name}-%{version} --strip-components=1

%build
cd %{name}-%{version}
export PATH="%{crossbuild_prefix}/bin:$PATH"
export LD_LIBRARY_PATH="%{llvm_collection_prefix}/lib:%{llvm_collection_libdir}:%{crossbuild_libdir}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LLVM_PREFIX="%{llvm_collection_prefix}"
export LLVM_CONFIG="%{llvm_collection_prefix}/bin/llvm-config"
# The crate defaults to clang as the linker; the builder gcc is enough here.
mkdir -p .cargo
cat > .cargo/config.toml << 'EOF'
[target.'cfg(target_os = "linux")']
linker = "gcc"
EOF
cargo build --release --locked --features llvm-23

%install
rm -rf %{buildroot}
cd %{name}-%{version}
install -d %{buildroot}%{crossbuild_prefix}/bin
install -m 755 target/release/bpf-linker %{buildroot}%{crossbuild_prefix}/bin/bpf-linker
%{_bindir}/patchelf --set-interpreter %{crossbuild_interp} \
  --set-rpath %{llvm_collection_prefix}/lib:%{llvm_collection_libdir}:%{crossbuild_libdir} \
  %{buildroot}%{crossbuild_prefix}/bin/bpf-linker

%files
%dir %{crossbuild_root}
%dir %{crossbuild_root}/root
%dir %{crossbuild_prefix}
%dir %{crossbuild_prefix}/bin
%{crossbuild_prefix}/bin/bpf-linker

%changelog
* Fri Jan 01 2027 crossbuild <crossbuild@localhost> - 0.13.0-1
- Package bpf-linker 0.13.0 for the Rust 1.103 collection
