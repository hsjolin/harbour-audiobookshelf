#ifndef APPSETTINGS_H
#define APPSETTINGS_H

#include <QObject>
#include <QSettings>
#include "settingsstore.h"

/**
 * AppSettings — användarens inställningar, sparade i QSettings (samma
 * ini-fil som sessionen). Inställningssidans kontroller binder direkt
 * mot egenskaperna.
 *
 *   autoPlayNext  starta nästa avsnitt i kön automatiskt vid spårslut
 *   queueSort     hur uppspelningskön sorteras
 *                 (0=avsnitt stig., 1=avsnitt fall., 2=tillagd stig.,
 *                  3=tillagd fall., 4=titel stig., 5=titel fall.)
 *   skipPlayedEpisodes  hoppa över redan slutförda avsnitt när nästa
 *                       avsnitt startas automatiskt (kräver autoPlayNext)
 *   autoMarkFinished   markera avsnitt slutfört på servern vid spårslut
 *   syncIntervalSec    hur ofta positionen synkas mot servern
 *   defaultFilter/defaultSort   standard på poddsidans avsnittslista
 */
class AppSettings : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool autoPlayNext READ autoPlayNext WRITE setAutoPlayNext NOTIFY autoPlayNextChanged)
    Q_PROPERTY(int queueSort READ queueSort WRITE setQueueSort NOTIFY queueSortChanged)
    Q_PROPERTY(bool skipPlayedEpisodes READ skipPlayedEpisodes WRITE setSkipPlayedEpisodes
               NOTIFY skipPlayedEpisodesChanged)
    Q_PROPERTY(bool autoMarkFinished READ autoMarkFinished WRITE setAutoMarkFinished
               NOTIFY autoMarkFinishedChanged)
    Q_PROPERTY(int syncIntervalSec READ syncIntervalSec WRITE setSyncIntervalSec
               NOTIFY syncIntervalSecChanged)
    // Standardfilter/sortering på poddsidans avsnittslista
    Q_PROPERTY(int defaultFilter READ defaultFilter WRITE setDefaultFilter
               NOTIFY defaultFilterChanged)
    Q_PROPERTY(int defaultSort READ defaultSort WRITE setDefaultSort
               NOTIFY defaultSortChanged)
    // Appens språk: "" = systemspråket, annars en QLocale-kod ("en", "sv")
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)

public:
    explicit AppSettings(QObject *parent = 0);

    bool autoPlayNext() const { return m_autoPlayNext; }
    void setAutoPlayNext(bool value);

    int queueSort() const { return m_queueSort; }
    void setQueueSort(int value);

    bool skipPlayedEpisodes() const { return m_skipPlayedEpisodes; }
    void setSkipPlayedEpisodes(bool value);

    bool autoMarkFinished() const { return m_autoMarkFinished; }
    void setAutoMarkFinished(bool value);

    int syncIntervalSec() const { return m_syncIntervalSec; }
    void setSyncIntervalSec(int sec);

    int defaultFilter() const { return m_defaultFilter; }
    void setDefaultFilter(int value);

    int defaultSort() const { return m_defaultSort; }
    void setDefaultSort(int value);

    QString language() const { return m_language; }
    void setLanguage(const QString &value);

signals:
    void autoPlayNextChanged();
    void queueSortChanged();
    void skipPlayedEpisodesChanged();
    void autoMarkFinishedChanged();
    void syncIntervalSecChanged();
    void defaultFilterChanged();
    void defaultSortChanged();
    void languageChanged();

private:
    QSettings m_settings;  // öppnad med appSettingsPath() i konstruktorn
    bool m_autoPlayNext;
    int m_queueSort;
    bool m_skipPlayedEpisodes;
    bool m_autoMarkFinished;
    int m_syncIntervalSec;
    int m_defaultFilter;
    int m_defaultSort;
    QString m_language;
};

#endif // APPSETTINGS_H
