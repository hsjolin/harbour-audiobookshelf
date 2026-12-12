#include <QGuiApplication>
#include <QQuickView>
#include <QQmlContext>
#include <QScopedPointer>
#include <QSettings>

#include <sailfishapp.h>

#include "absclient.h"
#include "playercontroller.h"
#include "mpris.h"
#include "appsettings.h"

int main(int argc, char *argv[])
{
    QGuiApplication *app = SailfishApp::application(argc, argv);
    QGuiApplication::setApplicationName("harbour-audiobookshelf");
    QGuiApplication::setOrganizationName("harbour");
    QSettings::setDefaultFormat(QSettings::IniFormat);

    AbsClient *client = new AbsClient(app);
    PlayerController *player = new PlayerController(client, app);
    Mpris *mpris = new Mpris(player, app);
    AppSettings *settings = new AppSettings(app);

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    view->rootContext()->setContextProperty("absClient", client);
    view->rootContext()->setContextProperty("player", player);
    view->rootContext()->setContextProperty("mpris", mpris);
    view->rootContext()->setContextProperty("settings", settings);
    view->setSource(SailfishApp::pathTo(QStringLiteral("qml/harbour-audiobookshelf.qml")));
    view->show();

    return app->exec();
}
