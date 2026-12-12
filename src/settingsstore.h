#ifndef SETTINGSSTORE_H
#define SETTINGSSTORE_H

#include <QCoreApplication>
#include <QDir>
#include <QSettings>
#include <QStandardPaths>
#include <QString>

/**
 * Sökväg till appens QSettings-fil. Sailjail-sandlådan (se [X-Sailjail] i
 * desktop-filen) whitelistar endast ~/.config/<OrganizationName>/
 * <ApplicationName> — alla andra sökvägar under $HOME är osynliga för en
 * sandboxad app. Lagrar vi därför inställningarna via QSettings standardplats
 * (organisation "harbour") försvinner de vid varje start och användaren
 * loggas ut. Organisationen/appnamnet i main.cpp styr
 * QStandardPaths::AppConfigLocation och måste stämma med desktop-filen.
 */
inline QString appSettingsPath()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
    QDir().mkpath(dir);
    return dir + QStringLiteral("/settings.ini");
}

#endif // SETTINGSSTORE_H
