# Audiobookshelf client for Sailfish OS
# Built with the Sailfish OS SDK (Qt 5.6 / QtQuick 2.6)

TARGET = harbour-audiobookshelf

CONFIG += c++11

QT += network multimedia quick qml

# sailfishapp lib (SailfishApp::application/createView/pathTo) without its
# auto qml deployment — that rule ignores DESTDIR and fails in sb2 builds.
INCLUDEPATH += /usr/include/sailfishapp
LIBS += -lsailfishapp

SOURCES += \
    src/main.cpp \
    src/absclient.cpp \
    src/playercontroller.cpp

HEADERS += \
    src/absclient.h \
    src/playercontroller.h

# Explicit deployment (respects DESTDIR, works under mb2/sb2)
target.path = /usr/bin
INSTALLS += target

qml.files = qml
qml.path = /usr/share/$$TARGET
INSTALLS += qml

desktop.files = harbour-audiobookshelf.desktop
desktop.path = /usr/share/applications
INSTALLS += desktop

icon.files = icons/harbour-audiobookshelf.png
icon.path = /usr/share/icons/hicolor/86x86/apps
INSTALLS += icon

OTHER_FILES += \
    qml/harbour-audiobookshelf.qml \
    qml/pages/*.qml \
    harbour-audiobookshelf.desktop \
    rpm/harbour-audiobookshelf.spec
