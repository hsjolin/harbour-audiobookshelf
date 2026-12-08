# Audiobookshelf-klient för Sailfish OS
# Byggs med Sailfish OS SDK (Qt 5.6 / QML QtQuick 2.6)

TARGET = harbour-audiobookshelf

CONFIG += sailfishapp
CONFIG += c++11

QT += network multimedia

SOURCES += \
    src/main.cpp \
    src/absclient.cpp \
    src/playercontroller.cpp

HEADERS += \
    src/absclient.h \
    src/playercontroller.h

OTHER_FILES += \
    qml/harbour-audiobookshelf.qml \
    qml/pages/*.qml \
    qml/components/*.qml \
    harbour-audiobookshelf.desktop \
    rpm/harbour-audiobookshelf.spec \
    rpm/harbour-audiobookshelf.yaml
