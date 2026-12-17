#include <QGuiApplication>
#include <QQuickView>
#include <QQmlContext>
#include <QQmlEngine>
#include <QScopedPointer>
#include <QSettings>
#include <QTimer>
#include <QTranslator>
#include <QLocale>

#include <sailfishapp.h>

#include "absclient.h"
#include "playercontroller.h"
#include "mpris.h"
#include "appsettings.h"
#include "settingsstore.h"

// Installerar translatorn för det valda språket. System locale som standard;
// en explicit språkinställning vinner, och ospråkade språk faller tillbaka
// på de engelska källsträngarna (load misslyckas -> tom translator).
static void applyLanguage(QGuiApplication *app, QTranslator *translator)
{
    app->removeTranslator(translator);
    QSettings settings(appSettingsPath(), QSettings::IniFormat);
    const QString lang = settings.value(QStringLiteral("settings/language")).toString();
    const QLocale locale = lang.isEmpty() ? QLocale::system() : QLocale(lang);
    const QUrl trUrl = SailfishApp::pathTo(QStringLiteral("translations"));
    const QString trPath = trUrl.isLocalFile() ? trUrl.toLocalFile() : trUrl.toString();
    translator->load(locale, QStringLiteral("harbour-audiobookshelf"),
                     QStringLiteral("-"), trPath, QStringLiteral(".qm"));
    app->installTranslator(translator);
}

int main(int argc, char *argv[])
{
    QGuiApplication *app = SailfishApp::application(argc, argv);
    // Måste stämma med [X-Sailjail] i desktop-filen: sailjail whitelistar
    // ~/.config/<OrganizationName>/<ApplicationName> för sandlådeappen och
    // döljer övriga sökvägar under $HOME — QSettings-filen måste ligga där
    // (se settingsstore.h) för att sessionen ska överleva omstarter.
    QGuiApplication::setOrganizationName(QStringLiteral("com.familjensjolin"));
    QGuiApplication::setApplicationName(QStringLiteral("audiobookshelf"));

    AbsClient *client = new AbsClient(app);
    PlayerController *player = new PlayerController(client, app);
    Mpris *mpris = new Mpris(player, app);
    AppSettings *settings = new AppSettings(app);

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    view->rootContext()->setContextProperty("absClient", client);
    view->rootContext()->setContextProperty("player", player);
    view->rootContext()->setContextProperty("mpris", mpris);
    view->rootContext()->setContextProperty("settings", settings);

    QTranslator *translator = new QTranslator(app);
    applyLanguage(app, translator);

    const QUrl mainQml = SailfishApp::pathTo(QStringLiteral("qml/harbour-audiobookshelf.qml"));

    // Språkbyte från inställningssidan: byt translator och bygg om QML-vyn.
    // Qt 5.6 kan inte översätta om redan skapade QML-bindningar (det kom
    // först i Qt 5.10), men en nybyggd vy använder det nya språket. Bara
    // vyn byts ut — processen, inloggningen, uppspelningen och MPRIS lever
    // kvar. Ombygget skjuts upp en eventloop-iteration med en timer så att
    // den QML-kod som satte egenskapen hinner kör klart innan dess objekt
    // (hela sidstacken) rivs.
    QQuickView *viewPtr = view.data();
    QObject::connect(settings, &AppSettings::languageChanged, [app, viewPtr, translator, mainQml]() {
        applyLanguage(app, translator);
        QTimer::singleShot(0, viewPtr, [viewPtr, mainQml]() {
            viewPtr->engine()->clearComponentCache();
            viewPtr->setSource(mainQml);
        });
    });

    view->setSource(mainQml);
    view->show();

    return app->exec();
}
