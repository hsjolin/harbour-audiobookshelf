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

%prep
%setup -q

%build
qmake harbour-audiobookshelf.pro
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
%make_install

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}/
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/86x86/apps/%{name}.png
