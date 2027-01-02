%{!?llvm_release:%{error:llvm_release must be defined}}
%define crossbuild_root /opt/crossbuild/llvm-%{llvm_release}
%define crossbuild_prefix %{crossbuild_root}/root/usr
%define crossbuild_libdir %{crossbuild_root}/buildroot/lib64
%define clang_resourcedir %{crossbuild_prefix}/lib/clang/%{llvm_release}
%global debug_package %{nil}
%global __os_install_post %{nil}
# Distro compiler-rt already owns these links in the verify container.
%global _build_id_links none

Name:           wisteriabg-llvm-%{llvm_release}-runtime
Version:        %{llvm2_version}
Release:        1%{?dist}
Summary:        Enable script for the LLVM %{llvm_release} collection
License:        Apache-2.0 WITH LLVM-exception OR NCSA
BuildArch:      %{_arch}
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-filesystem = %{version}-%{release}

%description
Enable script for the unpacked distro LLVM %{llvm_release} collection.

%package -n wisteriabg-llvm-%{llvm_release}-filesystem
Summary:        Directories for the LLVM %{llvm_release} collection
AutoReqProv:    no

%description -n wisteriabg-llvm-%{llvm_release}-filesystem
Collection prefix directories shared by the LLVM %{llvm_release} packages.

%package -n wisteriabg-llvm-%{llvm_release}-llvm
Summary:        LLVM %{llvm_release} tools for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-libs = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-buildroot = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-llvm
Collection LLVM tools relocated under %{crossbuild_prefix}.

%package -n wisteriabg-llvm-%{llvm_release}-libs
Summary:        Shared LLVM %{llvm_release} libraries for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-filesystem = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-libs
Collection libLLVM, libLTO, and libRemarks under %{crossbuild_prefix}/lib.

%package -n wisteriabg-llvm-%{llvm_release}-devel
Summary:        LLVM %{llvm_release} development files for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-llvm = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-libs = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-static = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-devel
Collection llvm-config, LLVM headers, and the unversioned libLLVM.so.

%package -n wisteriabg-llvm-%{llvm_release}-static
Summary:        Static LLVM %{llvm_release} libraries for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-filesystem = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-static
Collection static LLVM archives for the kept backends.

%package -n wisteriabg-llvm-%{llvm_release}-clang
Summary:        Clang %{llvm_release} compiler for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-clang-libs = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-clang-resource-filesystem = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-lld = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-compiler-rt = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-runtime = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-buildroot = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-clang
Collection clang relocated under %{crossbuild_prefix}.
The clang postinstall writes clang.cfg for the container architecture.

%package -n wisteriabg-llvm-%{llvm_release}-clang-libs
Summary:        Shared Clang %{llvm_release} libraries for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-clang-resource-filesystem = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-libs = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-clang-libs
Collection libclang, libclang-cpp, and clang resource headers.

%package -n wisteriabg-llvm-%{llvm_release}-clang-devel
Summary:        Clang %{llvm_release} development files for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-clang = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-clang-libs = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-clang-tools-extra = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-devel = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-clang-devel
Collection clang headers, clang-tblgen, and unversioned clang libraries.

%package -n wisteriabg-llvm-%{llvm_release}-clang-resource-filesystem
Summary:        Clang %{llvm_release} resource directories for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-filesystem = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-clang-resource-filesystem
Collection directories for the clang resource tree.

%package -n wisteriabg-llvm-%{llvm_release}-clang-analyzer
Summary:        Clang %{llvm_release} static analyzer tools for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-clang = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-clang-analyzer
Collection scan-build and related analyzer tools.

%package -n wisteriabg-llvm-%{llvm_release}-clang-tools-extra
Summary:        Extra Clang %{llvm_release} tools for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-clang-libs = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-clang-tools-extra
Collection clang-format, clang-tidy, clangd, and related extra tools.

%package -n wisteriabg-llvm-%{llvm_release}-lld
Summary:        LLD %{llvm_release} linker for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-lld-libs = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-buildroot = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-lld
Collection lld relocated under %{crossbuild_prefix}.

%package -n wisteriabg-llvm-%{llvm_release}-lld-libs
Summary:        Shared LLD %{llvm_release} libraries for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-libs = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-lld-libs
Collection versioned LLD shared libraries.

%package -n wisteriabg-llvm-%{llvm_release}-lld-devel
Summary:        LLD %{llvm_release} development files for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-lld = %{version}-%{release}
Requires:       wisteriabg-llvm-%{llvm_release}-lld-libs = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-lld-devel
Collection LLD headers and unversioned LLD libraries.

%package -n wisteriabg-llvm-%{llvm_release}-compiler-rt
Summary:        Compiler-rt %{llvm_release} builtins for the collection
AutoReqProv:    no
Requires:       wisteriabg-llvm-%{llvm_release}-clang-resource-filesystem = %{version}-%{release}

%description -n wisteriabg-llvm-%{llvm_release}-compiler-rt
Collection compiler-rt builtins and sanitizer headers.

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

%post -n wisteriabg-llvm-%{llvm_release}-clang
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
    echo "wisteriabg-llvm-%{llvm_release}-clang: unsupported container arch $container_arch" >&2
    exit 1
    ;;
esac
cfg=%{crossbuild_prefix}/bin/clang.cfg
mkdir -p %{crossbuild_prefix}/bin
{
  echo "--target=${container_arch}-redhat-linux"
  echo "-fuse-ld=lld"
  echo "--sysroot=/"
  echo "-resource-dir=%{clang_resourcedir}"
%if 0%{?rhel} >= 10
  if [ "$container_arch" = ppc64le ]; then
    echo "-mcpu=power9"
    echo "-mtune=power10"
  fi
%endif
} > "$cfg"
cp -a "$cfg" %{crossbuild_prefix}/bin/clang++.cfg

%postun -n wisteriabg-llvm-%{llvm_release}-clang
if [ "$1" -eq 0 ]; then
  rm -f %{crossbuild_prefix}/bin/clang.cfg %{crossbuild_prefix}/bin/clang++.cfg
fi

%files
%{crossbuild_root}/enable

%files -n wisteriabg-llvm-%{llvm_release}-filesystem
%dir %{crossbuild_root}
%dir %{crossbuild_root}/root
%dir %{crossbuild_prefix}
%dir %{crossbuild_prefix}/bin
%dir %{crossbuild_prefix}/include
%dir %{crossbuild_prefix}/lib
%{crossbuild_prefix}/lib64
%dir %{crossbuild_prefix}/lib/cmake
%dir %{crossbuild_prefix}/libexec
%dir %{crossbuild_prefix}/share

%files -n wisteriabg-llvm-%{llvm_release}-llvm
%{crossbuild_prefix}/bin/llvm-*
%exclude %{crossbuild_prefix}/bin/llvm-config
%{crossbuild_prefix}/bin/FileCheck*
%{crossbuild_prefix}/bin/UnicodeNameMappingGenerator*
%{crossbuild_prefix}/bin/dsymutil*
%{crossbuild_prefix}/bin/llc*
%{crossbuild_prefix}/bin/lli*
%{crossbuild_prefix}/bin/obj2yaml*
%{crossbuild_prefix}/bin/opt*
%{crossbuild_prefix}/bin/reduce-chunk-list*
%{crossbuild_prefix}/bin/sancov*
%{crossbuild_prefix}/bin/sanstats*
%{crossbuild_prefix}/bin/split-file*
%{crossbuild_prefix}/bin/verify-uselistorder*
%{crossbuild_prefix}/bin/yaml2obj*
%if %{llvm_release} >= 23
%{crossbuild_prefix}/bin/llubi*
%else
%{crossbuild_prefix}/bin/bugpoint*
%endif
%{crossbuild_prefix}/share/opt-viewer

%files -n wisteriabg-llvm-%{llvm_release}-libs
%{crossbuild_prefix}/lib/libLLVM.so.*
%{crossbuild_prefix}/lib/libLLVM-%{llvm_release}.so
%{crossbuild_prefix}/lib/libLTO.so*
%{crossbuild_prefix}/lib/libRemarks.so*
%{crossbuild_prefix}/lib/LLVMgold.so

%files -n wisteriabg-llvm-%{llvm_release}-devel
%{crossbuild_prefix}/bin/llvm-config
%{crossbuild_prefix}/include/llvm
%{crossbuild_prefix}/include/llvm-c
%{crossbuild_prefix}/lib/libLLVM.so
%{crossbuild_prefix}/lib/cmake/llvm

%files -n wisteriabg-llvm-%{llvm_release}-static
%{crossbuild_prefix}/lib/libLLVM*.a

%files -n wisteriabg-llvm-%{llvm_release}-clang
%{crossbuild_prefix}/bin/clang
%{crossbuild_prefix}/bin/clang-%{llvm_release}
%{crossbuild_prefix}/bin/clang++
%{crossbuild_prefix}/bin/clang++-%{llvm_release}
%{crossbuild_prefix}/bin/clang-cl*
%{crossbuild_prefix}/bin/clang-cpp*
%{crossbuild_prefix}/bin/clang-scan-deps*
%{crossbuild_prefix}/bin/cc
%{crossbuild_prefix}/share/llvm-pgo.profdata

%files -n wisteriabg-llvm-%{llvm_release}-clang-libs
%{crossbuild_prefix}/lib/libclang.so.*
%{crossbuild_prefix}/lib/libclang-cpp.so.*
%{clang_resourcedir}/include/*
%exclude %{clang_resourcedir}/include/fuzzer
%exclude %{clang_resourcedir}/include/orc
%exclude %{clang_resourcedir}/include/profile
%exclude %{clang_resourcedir}/include/sanitizer
%exclude %{clang_resourcedir}/include/xray

%files -n wisteriabg-llvm-%{llvm_release}-clang-devel
%{crossbuild_prefix}/bin/clang-tblgen*
%{crossbuild_prefix}/include/clang
%{crossbuild_prefix}/include/clang-c
%{crossbuild_prefix}/lib/libclang.so
%{crossbuild_prefix}/lib/libclang-cpp.so
%{crossbuild_prefix}/lib/cmake/clang

%files -n wisteriabg-llvm-%{llvm_release}-clang-resource-filesystem
%dir %{crossbuild_prefix}/lib/clang
%dir %{clang_resourcedir}
%dir %{clang_resourcedir}/bin
%dir %{clang_resourcedir}/include
%dir %{clang_resourcedir}/lib
%dir %{clang_resourcedir}/share

%files -n wisteriabg-llvm-%{llvm_release}-clang-analyzer
%{crossbuild_prefix}/bin/scan-build*
%{crossbuild_prefix}/bin/scan-view*
%{crossbuild_prefix}/bin/analyze-build*
%{crossbuild_prefix}/bin/intercept-build*
%{crossbuild_prefix}/libexec
%{crossbuild_prefix}/share/scan-build
%{crossbuild_prefix}/share/scan-view

%files -n wisteriabg-llvm-%{llvm_release}-clang-tools-extra
%{crossbuild_prefix}/bin/clang-*
%{crossbuild_prefix}/bin/clangd*
%exclude %{crossbuild_prefix}/bin/clang-%{llvm_release}
%exclude %{crossbuild_prefix}/bin/clang-cl*
%exclude %{crossbuild_prefix}/bin/clang-cpp*
%exclude %{crossbuild_prefix}/bin/clang-scan-deps*
%exclude %{crossbuild_prefix}/bin/clang-tblgen*
%{crossbuild_prefix}/bin/amdgpu-arch*
%{crossbuild_prefix}/bin/c-index-test*
%{crossbuild_prefix}/bin/diagtool*
%{crossbuild_prefix}/bin/find-all-symbols*
%{crossbuild_prefix}/bin/hmaptool*
%{crossbuild_prefix}/bin/modularize*
%{crossbuild_prefix}/bin/nvptx-arch*
%{crossbuild_prefix}/bin/offload-arch*
%{crossbuild_prefix}/bin/pp-trace*
%{crossbuild_prefix}/bin/run-clang-tidy*
%{crossbuild_prefix}/share/clang
%{crossbuild_prefix}/share/clang-doc

%files -n wisteriabg-llvm-%{llvm_release}-lld
%{crossbuild_prefix}/bin/lld*
%{crossbuild_prefix}/bin/ld.lld*
%{crossbuild_prefix}/bin/ld64.lld*
%{crossbuild_prefix}/bin/wasm-ld*
%{crossbuild_prefix}/bin/ld

%files -n wisteriabg-llvm-%{llvm_release}-lld-libs
%{crossbuild_prefix}/lib/liblld*.so.*

%files -n wisteriabg-llvm-%{llvm_release}-lld-devel
%{crossbuild_prefix}/include/lld
%{crossbuild_prefix}/lib/liblldCOFF.so
%{crossbuild_prefix}/lib/liblldCommon.so
%{crossbuild_prefix}/lib/liblldELF.so
%{crossbuild_prefix}/lib/liblldMachO.so
%{crossbuild_prefix}/lib/liblldMinGW.so
%{crossbuild_prefix}/lib/liblldWasm.so
%{crossbuild_prefix}/lib/cmake/lld

%files -n wisteriabg-llvm-%{llvm_release}-compiler-rt
%{clang_resourcedir}/bin/*
%{clang_resourcedir}/lib/*
%{clang_resourcedir}/share/*
%{clang_resourcedir}/include/fuzzer
%{clang_resourcedir}/include/orc
%{clang_resourcedir}/include/profile
%{clang_resourcedir}/include/sanitizer
%{clang_resourcedir}/include/xray

%files -n wisteriabg-llvm-%{llvm_release}-buildroot
%{crossbuild_libdir}

%changelog
* Sat Jan 02 2027 crossbuild <crossbuild@localhost> - 23.1.8-1
- Split llvm2 packages to match the distro LLVM package set
* Sat Jan 02 2027 crossbuild <crossbuild@localhost> - 23.1.8-1
- Split LLVM filesystem and libs packages for the llvm2 collection
* Fri Jan 01 2027 crossbuild <crossbuild@localhost> - 23.1.8-1
- Package unpacked distro LLVM for the llvm2 collection
