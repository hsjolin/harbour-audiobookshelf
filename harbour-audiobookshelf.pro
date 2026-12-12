# Audiobookshelf client for Sailfish OS
# Built with the Sailfish OS SDK (Qt 5.6 / QtQuick 2.6)

TARGET = harbour-audiobookshelf

CONFIG += c++11

QT += network multimedia quick qml dbus

# sailfishapp lib (SailfishApp::application/createView/pathTo) without its
# auto qml deployment — that rule ignores DESTDIR and fails in sb2 builds.
INCLUDEPATH += /usr/include/sailfishapp
LIBS += -lsailfishapp

SOURCES += \
    src/main.cpp \
    src/absclient.cpp \
    src/playercontroller.cpp \
    src/mpris.cpp \
    src/appsettings.cpp

HEADERS += \
    src/absclient.h \
    src/playercontroller.h \
    src/mpris.h \
    src/appsettings.h

# Explicit deployment (respects DESTDIR, works under mb2/sb2)
target.path = /usr/bin
INSTALLS += target

qml.files = qml
qml.path = /usr/share/$$TARGET
INSTALLS += qml

translations.files = translations
translations.path = /usr/share/$$TARGET
INSTALLS += translations

TRANSLATIONS += translations/harbour-audiobookshelf-sv.ts

desktop.files = harbour-audiobookshelf.desktop
desktop.path = /usr/share/applications
INSTALLS += desktop

icon86.files = icons/harbour-audiobookshelf-86.png
icon86.path = /usr/share/icons/hicolor/86x86/apps
INSTALLS += icon86

icon108.files = icons/harbour-audiobookshelf.png
icon108.path = /usr/share/icons/hicolor/108x108/apps
INSTALLS += icon108

OTHER_FILES += \
    qml/harbour-audiobookshelf.qml \
    qml/pages/*.qml \
    harbour-audiobookshelf.desktop \
    rpm/harbour-audiobookshelf.spec
