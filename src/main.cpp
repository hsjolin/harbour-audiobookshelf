#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QSettings>

#include <sailfishapp.h>

#include "absclient.h"
#include "playercontroller.h"

int main(int argc, char *argv[])
{
    QGuiApplication *app = SailfishApp::application(argc, argv);
    QGuiApplication::setApplicationName("harbour-audiobookshelf");
    QGuiApplication::setOrganizationName("harbour");
    QSettings::setDefaultFormat(QSettings::IniFormat);

    AbsClient *client = new AbsClient(app);
    PlayerController *player = new PlayerController(client, app);

    QQmlApplicationEngine *engine = SailfishApp::createView();
    engine->rootContext()->setContextProperty("absClient", client);
    engine->rootContext()->setContextProperty("player", player);
    engine->load(SailfishApp::pathTo(QStringLiteral("qml/harbour-audiobookshelf.qml")));

    return app->exec();
}
