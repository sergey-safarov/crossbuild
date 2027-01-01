%{!?llvm_release:%{error:llvm_release must be defined}}
%define crossbuild_root /opt/crossbuild/llvm-%{llvm_release}
%define crossbuild_prefix %{crossbuild_root}/root/usr
%define crossbuild_libdir %{crossbuild_root}/buildroot/lib64
%global debug_package %{nil}
%global __os_install_post %{nil}
# Distro compiler-rt already owns these links in the verify container.
%global _build_id_links none

Name:           wisteriabg-llvm-%{llvm_release}-runtime
Version:        %{llvm2_version}
Release:        1%{?dist}
Summary:        Unpacked distro LLVM %{llvm_release} collection
License:        Apache-2.0 WITH LLVM-exception OR NCSA
BuildArch:      %{_arch}
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-buildroot = %{version}-%{release}

%description
Distro LLVM, clang, and lld relocated under %{crossbuild_root}.
The runtime postinstall writes clang.cfg for the container architecture.

%package -n wisteriabg-llvm-%{llvm_release}-buildroot
Summary:        %{_arch} runtime used to execute the LLVM %{llvm_release} collection
AutoReqProv:    no

%description -n wisteriabg-llvm-%{llvm_release}-buildroot
Build-architecture glibc and host libraries installed beside the target root.

%prep

%build

%install
rm -rf %{buildroot}
test -n "%{getenv:LLVM2_STAGE}"
mkdir -p %{buildroot}%{crossbuild_root}
cp -a "%{getenv:LLVM2_STAGE}"%{crossbuild_root}/. %{buildroot}%{crossbuild_root}/

%post
container_arch=""
for bin in /usr/bin/bash /usr/bin/env /usr/bin/rpm; do
  [ -r "$bin" ] || continue
  set -- $(od -An -v -tx1 -N20 "$bin" 2>/dev/null)
  [ "${1:-}${2:-}${3:-}${4:-}${5:-}" = 7f454c4602 ] || continue
  case "${6:-}:${19:-}${20:-}" in
    01:3e00) container_arch=x86_64; break ;;
    01:b700) container_arch=aarch64; break ;;
    01:1500) container_arch=ppc64le; break ;;
    02:0016) container_arch=s390x; break ;;
  esac
done
if [ -z "$container_arch" ]; then
  container_arch="$(uname -m)"
fi
case "$container_arch" in
  x86_64|aarch64|ppc64le|s390x) ;;
  *)
    echo "wisteriabg-llvm-%{llvm_release}-runtime: unsupported container arch $container_arch" >&2
    exit 1
    ;;
esac
cfg=%{crossbuild_prefix}/bin/clang.cfg
mkdir -p %{crossbuild_prefix}/bin
{
  echo "--target=${container_arch}-redhat-linux"
  echo "-fuse-ld=lld"
  echo "--sysroot=/"
  echo "-resource-dir=%{crossbuild_prefix}/lib/clang/%{llvm_release}"
%if 0%{?rhel} >= 10
  if [ "$container_arch" = ppc64le ]; then
    echo "-mcpu=power9"
    echo "-mtune=power10"
  fi
%endif
} > "$cfg"
cp -a "$cfg" %{crossbuild_prefix}/bin/clang++.cfg

%postun
if [ "$1" -eq 0 ]; then
  rm -f %{crossbuild_prefix}/bin/clang.cfg %{crossbuild_prefix}/bin/clang++.cfg
fi

%files
%dir %{crossbuild_root}
%{crossbuild_root}/enable
%{crossbuild_root}/root

%files -n wisteriabg-llvm-%{llvm_release}-buildroot
%{crossbuild_libdir}

%changelog
* Fri Jan 01 2027 crossbuild <crossbuild@localhost> - 23.1.8-1
- Package unpacked distro LLVM for the llvm2 collection
