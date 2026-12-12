#ifndef APPSETTINGS_H
#define APPSETTINGS_H

#include <QObject>
#include <QSettings>

/**
 * AppSettings — användarens inställningar, sparade i QSettings (samma
 * ini-fil som sessionen). Inställningssidans kontroller binder direkt
 * mot egenskaperna.
 *
 *   autoPlayNext  starta nästa avsnitt i kön automatiskt vid spårslut
 *   queueSort     hur uppspelningskön sorteras
 *                 (0=avsnitt stig., 1=avsnitt fall., 2=tillagd stig.,
 *                  3=tillagd fall., 4=titel stig., 5=titel fall.)
 *   autoMarkFinished   markera avsnitt slutfört på servern vid spårslut
 *   syncIntervalSec    hur ofta positionen synkas mot servern
 *   defaultFilter/defaultSort   standard på poddsidans avsnittslista
 */
class AppSettings : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool autoPlayNext READ autoPlayNext WRITE setAutoPlayNext NOTIFY autoPlayNextChanged)
    Q_PROPERTY(int queueSort READ queueSort WRITE setQueueSort NOTIFY queueSortChanged)
    Q_PROPERTY(bool autoMarkFinished READ autoMarkFinished WRITE setAutoMarkFinished
               NOTIFY autoMarkFinishedChanged)
    Q_PROPERTY(int syncIntervalSec READ syncIntervalSec WRITE setSyncIntervalSec
               NOTIFY syncIntervalSecChanged)
    // Standardfilter/sortering på poddsidans avsnittslista
    Q_PROPERTY(int defaultFilter READ defaultFilter WRITE setDefaultFilter
               NOTIFY defaultFilterChanged)
    Q_PROPERTY(int defaultSort READ defaultSort WRITE setDefaultSort
               NOTIFY defaultSortChanged)

public:
    explicit AppSettings(QObject *parent = 0);

    bool autoPlayNext() const { return m_autoPlayNext; }
    void setAutoPlayNext(bool value);

    int queueSort() const { return m_queueSort; }
    void setQueueSort(int value);

    bool autoMarkFinished() const { return m_autoMarkFinished; }
    void setAutoMarkFinished(bool value);

    int syncIntervalSec() const { return m_syncIntervalSec; }
    void setSyncIntervalSec(int sec);

    int defaultFilter() const { return m_defaultFilter; }
    void setDefaultFilter(int value);

    int defaultSort() const { return m_defaultSort; }
    void setDefaultSort(int value);

signals:
    void autoPlayNextChanged();
    void queueSortChanged();
    void autoMarkFinishedChanged();
    void syncIntervalSecChanged();
    void defaultFilterChanged();
    void defaultSortChanged();

private:
    QSettings m_settings;
    bool m_autoPlayNext;
    int m_queueSort;
    bool m_autoMarkFinished;
    int m_syncIntervalSec;
    int m_defaultFilter;
    int m_defaultSort;
};

#endif // APPSETTINGS_H
