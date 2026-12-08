#include <QGuiApplication>
#include <QQuickView>
#include <QQmlContext>
#include <QScopedPointer>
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

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    view->rootContext()->setContextProperty("absClient", client);
    view->rootContext()->setContextProperty("player", player);
    view->setSource(SailfishApp::pathTo(QStringLiteral("qml/harbour-audiobookshelf.qml")));
    view->show();

    return app->exec();
}
