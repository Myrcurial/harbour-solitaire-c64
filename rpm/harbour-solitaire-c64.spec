# Pure QML run by sailfish-qml, so one noarch package fits every Sailfish phone.
# Build with ./build.sh

# Gzip payloads install on every Sailfish OS release.
%define _binary_payload w9.gzdio
%define _source_payload w9.gzdio
%define _build_id_links none
%define __os_install_post %{nil}

Name:       harbour-solitaire-c64
Summary:    Retro C64-style solitaire
Version:    1.0.3
Release:    1
License:    MIT and OFL-1.1
URL:        https://github.com/Myrcurial/harbour-solitaire-c64
BuildArch:  noarch
AutoReqProv: no
Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   libsailfishapp-launcher
Requires:   nemo-qml-plugin-configuration-qt5
Requires:   qt5-qtdeclarative-import-multimedia

%description
Klondike with an 8-bit home computer look, for keypad phones such as the
Commodore Callback 8020.

%install
mkdir -p %{buildroot}%{_datadir}/%{name}
cp -r %{_srcdir}/qml %{buildroot}%{_datadir}/%{name}/qml
install -D -m 644 %{_srcdir}/%{name}.desktop %{buildroot}%{_datadir}/applications/%{name}.desktop
for size in 86 108 128 172; do
    install -D -m 644 %{_srcdir}/icons/$size.png \
        %{buildroot}%{_datadir}/icons/hicolor/${size}x${size}/apps/%{name}.png
done

%files
%defattr(644,root,root,755)
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
