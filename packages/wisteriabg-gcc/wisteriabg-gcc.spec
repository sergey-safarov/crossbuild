Name:           wisteriabg-gcc
Version:        1.0.0
Release:        1%{?dist}
Summary:        Select the crossbuild GCC collection for this host and container
License:        MIT
Source0:        wisteriabg-gcc
BuildArch:      noarch

Requires:       bash
Requires:       coreutils

%description
wisteriabg-gcc detects the native architecture of the host CPU and the
architecture of the container, then sources the matching GCC collection
enable script at /opt/crossbuild/<container-arch>-<native-arch>/enable.

%prep

%build

%install
install -D -m 0755 %{SOURCE0} %{buildroot}%{_bindir}/wisteriabg-gcc

%check
bash -n %{SOURCE0}

%files
%{_bindir}/wisteriabg-gcc

%changelog
* Wed Dec 30 2026 Sergey Safarov <s.safarov@anycast-lb.net> - 1.0.0-1
- Initial package
