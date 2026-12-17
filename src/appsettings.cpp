#include "appsettings.h"

AppSettings::AppSettings(QObject *parent)
    : QObject(parent),
      m_settings(appSettingsPath(), QSettings::IniFormat)
{
    m_autoPlayNext = m_settings.value(QStringLiteral("settings/autoPlayNext"), false).toBool();
    m_queueSort = m_settings.value(QStringLiteral("settings/queueSort"), 0).toInt();
    m_skipPlayedEpisodes = m_settings.value(QStringLiteral("settings/skipPlayedEpisodes"), false).toBool();
    m_autoMarkFinished = m_settings.value(QStringLiteral("settings/autoMarkFinished"), false).toBool();
    m_syncIntervalSec = m_settings.value(QStringLiteral("settings/syncIntervalSec"), 15).toInt();
    if (m_syncIntervalSec < 1)
        m_syncIntervalSec = 1;
    m_defaultFilter = m_settings.value(QStringLiteral("settings/defaultFilter"), 0).toInt();
    m_defaultSort = m_settings.value(QStringLiteral("settings/defaultSort"), 0).toInt();
    m_language = m_settings.value(QStringLiteral("settings/language")).toString();
}

void AppSettings::setAutoPlayNext(bool value)
{
    if (m_autoPlayNext == value)
        return;
    m_autoPlayNext = value;
    m_settings.setValue(QStringLiteral("settings/autoPlayNext"), value);
    emit autoPlayNextChanged();
}

void AppSettings::setQueueSort(int value)
{
    if (m_queueSort == value)
        return;
    m_queueSort = value;
    m_settings.setValue(QStringLiteral("settings/queueSort"), value);
    emit queueSortChanged();
}

void AppSettings::setSkipPlayedEpisodes(bool value)
{
    if (m_skipPlayedEpisodes == value)
        return;
    m_skipPlayedEpisodes = value;
    m_settings.setValue(QStringLiteral("settings/skipPlayedEpisodes"), value);
    emit skipPlayedEpisodesChanged();
}

void AppSettings::setAutoMarkFinished(bool value)
{
    if (m_autoMarkFinished == value)
        return;
    m_autoMarkFinished = value;
    m_settings.setValue(QStringLiteral("settings/autoMarkFinished"), value);
    emit autoMarkFinishedChanged();
}

void AppSettings::setSyncIntervalSec(int sec)
{
    if (sec < 1)
        sec = 1;
    if (m_syncIntervalSec == sec)
        return;
    m_syncIntervalSec = sec;
    m_settings.setValue(QStringLiteral("settings/syncIntervalSec"), sec);
    emit syncIntervalSecChanged();
}

void AppSettings::setDefaultFilter(int value)
{
    if (m_defaultFilter == value)
        return;
    m_defaultFilter = value;
    m_settings.setValue(QStringLiteral("settings/defaultFilter"), value);
    emit defaultFilterChanged();
}

void AppSettings::setDefaultSort(int value)
{
    if (m_defaultSort == value)
        return;
    m_defaultSort = value;
    m_settings.setValue(QStringLiteral("settings/defaultSort"), value);
    emit defaultSortChanged();
}

void AppSettings::setLanguage(const QString &value)
{
    if (m_language == value)
        return;
    m_language = value;
    m_settings.setValue(QStringLiteral("settings/language"), value);
    emit languageChanged();
}
