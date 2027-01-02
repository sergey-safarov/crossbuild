%{!?gcc_major:%{error:gcc_major must be defined}}
%{!?gcc2_version:%{error:gcc2_version must be defined}}
%define crossbuild_root /opt/crossbuild/gcc-%{gcc_major}
%define crossbuild_prefix %{crossbuild_root}/root/usr
%define crossbuild_libdir %{crossbuild_root}/buildroot/lib64
%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none

Name:           wisteriabg-gcc-%{gcc_major}-runtime
Version:        %{gcc2_version}
Release:        1%{?dist}
Summary:        Cross GCC %{gcc_major} collection for every pipeline target
License:        GPL-3.0-or-later AND LGPL-3.0-or-later
BuildArch:      %{_arch}
AutoReqProv:    no
Requires:       wisteriabg-gcc-%{gcc_major}-buildroot = %{version}-%{release}

%description
Cross GCC and binutils for every non-native pipeline target, installed under
%{crossbuild_root}. The runtime postinstall links unprefixed tools to the
container architecture.

%package -n wisteriabg-gcc-%{gcc_major}-buildroot
Summary:        %{_arch} runtime used to execute the GCC %{gcc_major} collection
AutoReqProv:    no

%description -n wisteriabg-gcc-%{gcc_major}-buildroot
Build-architecture glibc and host libraries installed beside the target root.

%prep

%build

%install
rm -rf %{buildroot}
test -n "%{getenv:GCC2_STAGE}"
mkdir -p %{buildroot}%{crossbuild_root}
cp -a "%{getenv:GCC2_STAGE}"%{crossbuild_root}/. %{buildroot}%{crossbuild_root}/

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
    echo "wisteriabg-gcc-%{gcc_major}-runtime: unsupported container arch $container_arch" >&2
    exit 1
    ;;
esac
prefix=%{crossbuild_prefix}
triple="${container_arch}-redhat-linux"
if [ -e "$prefix/bin/${triple}-gcc" ]; then
  for tool in gcc cpp gcc-ar gcc-nm gcc-ranlib gcov \
    as ld ld.bfd ar nm objcopy objdump ranlib strip readelf \
    addr2line c++filt elfedit size strings; do
    if [ -e "$prefix/bin/${triple}-${tool}" ]; then
      ln -sfn "${triple}-${tool}" "$prefix/bin/${tool}"
    fi
  done
  ln -sfn gcc "$prefix/bin/cc"
fi

%postun
if [ "$1" -eq 0 ]; then
  prefix=%{crossbuild_prefix}
  rm -f "$prefix/bin/gcc" "$prefix/bin/cc" "$prefix/bin/cpp" \
    "$prefix/bin/gcc-ar" "$prefix/bin/gcc-nm" "$prefix/bin/gcc-ranlib" \
    "$prefix/bin/gcov" "$prefix/bin/as" "$prefix/bin/ld" "$prefix/bin/ld.bfd" \
    "$prefix/bin/ar" "$prefix/bin/nm" "$prefix/bin/objcopy" \
    "$prefix/bin/objdump" "$prefix/bin/ranlib" "$prefix/bin/strip" \
    "$prefix/bin/readelf" "$prefix/bin/addr2line" "$prefix/bin/c++filt" \
    "$prefix/bin/elfedit" "$prefix/bin/size" "$prefix/bin/strings"
fi

%files
%dir %{crossbuild_root}
%{crossbuild_root}/enable
%{crossbuild_root}/root

%files -n wisteriabg-gcc-%{gcc_major}-buildroot
%{crossbuild_libdir}

%changelog
* Fri Jan 01 2027 crossbuild <crossbuild@localhost> - 16.2.1-1
- Package rebuilt cross GCC for the gcc2 collection
