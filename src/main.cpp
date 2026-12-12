#include <QGuiApplication>
#include <QQuickView>
#include <QQmlContext>
#include <QScopedPointer>
#include <QSettings>
#include <QTranslator>
#include <QLocale>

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

    // System locale by default; an explicit language setting wins and
    // untranslated languages fall back to the English source strings.
    QTranslator *translator = new QTranslator(app);
    {
        QSettings settings;
        const QString lang = settings.value(QStringLiteral("settings/language")).toString();
        const QLocale locale = lang.isEmpty() ? QLocale::system() : QLocale(lang);
        const QUrl trUrl = SailfishApp::pathTo(QStringLiteral("translations"));
        const QString trPath = trUrl.isLocalFile() ? trUrl.toLocalFile() : trUrl.toString();
        translator->load(locale, QStringLiteral("harbour-audiobookshelf"),
                         QStringLiteral("-"), trPath, QStringLiteral(".qm"));
    }
    app->installTranslator(translator);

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
