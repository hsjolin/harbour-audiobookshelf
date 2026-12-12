#ifndef MPRIS_H
#define MPRIS_H

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantMap>
#include <QDBusAbstractAdaptor>

class QDBusObjectPath;
class PlayerController;

/**
 * Mpris — registrerar appen som MPRIS-mediaspelare på sessionbussen
 * (org.mpris.MediaPlayer2.harbour.audiobookshelf) så att Sailfishs
 * system media-kontroller (volymöverlagret, händelsevyn) kan styra
 * uppspelningen.
 *
 * De två D-Bus-gränssnitten implementeras som adaptorer (nedan). Metadata
 * (titel, upphovsperson, längd, omslag) sätts från QML via setTrack();
 * Next/Previous vidarebefordras som signaler till QML, som äger
 * avsnittslistan.
 */
class Mpris : public QObject
{
    Q_OBJECT

public:
    explicit Mpris(PlayerController *player, QObject *parent = 0);

    // Aktuell metadata + flaggor för nästa/föregående (sätts från QML)
    Q_INVOKABLE void setTrack(const QString &title, const QString &author,
                              qint64 durationMs, const QString &artUrl);
    Q_INVOKABLE void setCanGoNext(bool can);
    Q_INVOKABLE void setCanGoPrevious(bool can);

    PlayerController *playerController() const { return m_player; }

    // Läsvärden för adaptorerna
    QString playbackStatus() const;
    QVariantMap metadata() const;
    qint64 positionUs() const;
    bool canGoNext() const { return m_canGoNext; }
    bool canGoPrevious() const { return m_canGoPrevious; }

    // Signaler på D-Bus
    void emitPropertiesChanged(const QString &interface, const QVariantMap &props);
    void emitSeeked(qint64 positionUs);

    // Anropas av adaptorn när systemet begär nästa/föregående avsnitt
    void requestNext() { emit nextRequested(); }
    void requestPrevious() { emit previousRequested(); }

signals:
    void nextRequested();
    void previousRequested();

private slots:
    void onPlayingChanged();
    void onHasItemChanged();
    void onSeeked(qint64 positionMs);

private:
    PlayerController *m_player;
    QString m_title;
    QString m_author;
    QString m_artUrl;
    qint64 m_durationMs;
    bool m_canGoNext;
    bool m_canGoPrevious;
    int m_trackCounter;
};

/**
 * Rot-gränssnittet org.mpris.MediaPlayer2 (appidentitet, Raise/Quit).
 */
class MprisRootAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2")
    Q_PROPERTY(bool CanQuit READ canQuit)
    Q_PROPERTY(bool CanRaise READ canRaise)
    Q_PROPERTY(bool HasTrackList READ hasTrackList)
    Q_PROPERTY(QString Identity READ identity)
    Q_PROPERTY(QString DesktopEntry READ desktopEntry)
    Q_PROPERTY(QStringList SupportedUriSchemes READ supportedUriSchemes)
    Q_PROPERTY(QStringList SupportedMimeTypes READ supportedMimeTypes)

public:
    MprisRootAdaptor(Mpris *mpris);

    bool canQuit() const { return true; }
    bool canRaise() const { return false; }
    bool hasTrackList() const { return false; }
    QString identity() const { return QStringLiteral("Audiobookshelf"); }
    QString desktopEntry() const { return QStringLiteral("harbour-audiobookshelf"); }
    QStringList supportedUriSchemes() const { return QStringList(); }
    QStringList supportedMimeTypes() const { return QStringList(); }

public slots:
    void Raise() { }   // appen är redan helbild
    void Quit();

private:
    Mpris *m_mpris;
};

/**
 * Uppspelningsgränssnittet org.mpris.MediaPlayer2.Player.
 */
class MprisPlayerAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2.Player")
    Q_PROPERTY(QString PlaybackStatus READ playbackStatus)
    Q_PROPERTY(QString LoopStatus READ loopStatus WRITE setLoopStatus)
    Q_PROPERTY(double Rate READ rate WRITE setRate)
    Q_PROPERTY(bool Shuffle READ shuffle WRITE setShuffle)
    Q_PROPERTY(QVariantMap Metadata READ metadata)
    Q_PROPERTY(double Volume READ volume WRITE setVolume)
    Q_PROPERTY(qint64 Position READ position)
    Q_PROPERTY(bool CanGoNext READ canGoNext)
    Q_PROPERTY(bool CanGoPrevious READ canGoPrevious)
    Q_PROPERTY(bool CanPlay READ canPlay)
    Q_PROPERTY(bool CanPause READ canPause)
    Q_PROPERTY(bool CanSeek READ canSeek)
    Q_PROPERTY(bool CanControl READ canControl)

public:
    MprisPlayerAdaptor(Mpris *mpris);

    QString playbackStatus() const { return m_mpris->playbackStatus(); }
    QString loopStatus() const { return QStringLiteral("None"); }
    void setLoopStatus(const QString &) { }
    double rate() const { return 1.0; }
    void setRate(double) { }
    bool shuffle() const { return false; }
    void setShuffle(bool) { }
    QVariantMap metadata() const { return m_mpris->metadata(); }
    double volume() const { return 1.0; }
    void setVolume(double) { }
    qint64 position() const { return m_mpris->positionUs(); }
    bool canGoNext() const { return m_mpris->canGoNext(); }
    bool canGoPrevious() const { return m_mpris->canGoPrevious(); }
    bool canPlay() const;
    bool canPause() const;
    bool canSeek() const;
    bool canControl() const { return true; }

public slots:
    void Next();
    void Previous();
    void Pause();
    void PlayPause();
    void Stop();
    void Play();
    void Seek(qint64 offsetUs);
    void SetPosition(const QDBusObjectPath &trackId, qint64 positionUs);
    void OpenUri(const QString &uri);

private:
    Mpris *m_mpris;
};

#endif // MPRIS_H
