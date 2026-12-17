%define name harbour-audiobookshelf

Name:       %{name}
Version:    0.1.0
Release:    1
Summary:    Audiobookshelf-klient för Sailfish OS
License:    MIT
Source0:    %{name}-%{version}.tar.gz
Requires:   sailfishsilica-qt5
Requires:   qt5-qtmultimedia

%description
En native Sailfish OS-klient (Qt/QML + Silica) för Audiobookshelf.
Logga in mot en Audiobookshelf-server, bläddra i bibliotek, fortsätt
lyssna och spela upp ljudböcker med progress-synkronisering.

%changelog
* Thu Feb 12 2026 hsjolin <hsjolin@users.noreply.github.com> - 0.1.0-1
- Initial release: login, libraries, continue listening, player with progress sync

%prep
%setup -q

%build
qmake harbour-audiobookshelf.pro
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
# qmake's install rules do not honor DESTDIR in this SDK container,
# so install the files explicitly instead of `make install`.
mkdir -p %{buildroot}/usr/bin \
         %{buildroot}/usr/share/%{name}/ \
         %{buildroot}/usr/share/applications \
         %{buildroot}/usr/share/icons/hicolor/86x86/apps \
         %{buildroot}/usr/share/icons/hicolor/108x108/apps
install -m 755 %{name} %{buildroot}/usr/bin/%{name}
cp -r qml %{buildroot}/usr/share/%{name}/
# .qm filen är incheckad som reserv; scripts/build-rpm.sh genererar den
# färskt med lrelease när verktyget finns i SDK-miljön.
mkdir -p %{buildroot}/usr/share/%{name}/translations
install -m 644 translations/*.qm %{buildroot}/usr/share/%{name}/translations/
install -m 644 %{name}.desktop %{buildroot}/usr/share/applications/
install -m 644 icons/%{name}-86.png %{buildroot}/usr/share/icons/hicolor/86x86/apps/%{name}.png
install -m 644 icons/%{name}.png %{buildroot}/usr/share/icons/hicolor/108x108/apps/%{name}.png

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}/
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/86x86/apps/%{name}.png
%{_datadir}/icons/hicolor/108x108/apps/%{name}.png
