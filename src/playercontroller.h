#ifndef PLAYERCONTROLLER_H
#define PLAYERCONTROLLER_H

#include <QObject>
#include <QMediaPlayer>
#include <QTimer>
#include <QVariantMap>

class AbsClient;

/**
 * PlayerController — hanterar uppspelning av en ljudbok via QMediaPlayer.
 *
 * Flöde: play(itemId) startar en playback-session på servern
 * (POST /api/items/:id/play med forceDirectPlay), och spelar första
 * ljudspåret via den publika session-rutten (/public/session/:id/track/:index,
 * ingen token behövs). Position sparas löpande mot servern
 * (PATCH /api/me/progress/:id) så att "Fortsätt lyssna" fungerar
 * även från andra enheter.
 */
class PlayerController : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool playing READ playing NOTIFY playingChanged)
    Q_PROPERTY(bool hasItem READ hasItem NOTIFY hasItemChanged)
    Q_PROPERTY(qint64 position READ position NOTIFY positionChanged)
    Q_PROPERTY(qint64 duration READ duration NOTIFY durationChanged)
    Q_PROPERTY(double speed READ speed WRITE setSpeed NOTIFY speedChanged)
    Q_PROPERTY(int syncIntervalSec READ syncIntervalSec WRITE setSyncIntervalSec
               NOTIFY syncIntervalSecChanged)
    Q_PROPERTY(QString itemId READ itemId NOTIFY hasItemChanged)
    Q_PROPERTY(QString episodeId READ episodeId NOTIFY episodeIdChanged)
    Q_PROPERTY(QString title READ title NOTIFY titleChanged)
    Q_PROPERTY(QString author READ author NOTIFY titleChanged)
    Q_PROPERTY(QString coverUrl READ coverUrl NOTIFY titleChanged)
    Q_PROPERTY(QString sessionId READ sessionId NOTIFY sessionIdChanged)

public:
    explicit PlayerController(AbsClient *client, QObject *parent = 0);

    bool playing() const;
    bool hasItem() const { return !m_itemId.isEmpty(); }
    qint64 position() const;
    qint64 duration() const;
    double speed() const { return m_speed; }
    void setSpeed(double speed);
    int syncIntervalSec() const { return m_syncIntervalSec; }
    void setSyncIntervalSec(int sec);
    QString episodeId() const { return m_episodeId; }
    QString itemId() const { return m_itemId; }
    QString title() const { return m_title; }
    QString author() const { return m_author; }
    QString coverUrl() const { return m_coverUrl; }
    QString sessionId() const { return m_sessionId; }

    // Starta uppspelning av ett biblioteksobjekt (återupptar vid sparad position).
    // episodeId används för poddavsnitt.
    Q_INVOKABLE void play(const QString &itemId, const QString &title,
                          const QString &author, double resumeTime = -1,
                          const QString &episodeId = QString());
    Q_INVOKABLE void togglePlayPause();
    Q_INVOKABLE void pause();
    Q_INVOKABLE void seek(qint64 positionMs);
    Q_INVOKABLE void seekRelative(qint64 deltaMs);
    // Stäng sessionen och stoppa uppspelningen
    Q_INVOKABLE void stop();

signals:
    void playingChanged();
    void hasItemChanged();
    void positionChanged();
    void durationChanged();
    void speedChanged();
    void syncIntervalSecChanged();
    void titleChanged();
    void sessionIdChanged();
    void episodeIdChanged();
    // Positionen har hopats till (seek/spolning) — används av MPRIS
    void seeked(qint64 positionMs);
    // Spåret spelat klart (EOS) — används för automatisk nästa avsnitt
    void endOfTrack();
    void playbackError(const QString &message);

private slots:
    void onSessionStarted(int id, const QVariantMap &result);
    void onSessionFailed(int id, const QString &message);
    void onPositionChanged(qint64 position);
    void onStateChanged(QMediaPlayer::State state);
    void onMediaStatusChanged(QMediaPlayer::MediaStatus status);
    void onError(QMediaPlayer::Error error);
    void syncProgress();

private:
    void setItemInfo(const QString &itemId, const QString &title, const QString &author);
    void saveProgress();

    AbsClient *m_client;
    QMediaPlayer *m_player;
    QTimer m_syncTimer;
    int m_pendingSessionRequest;
    double m_pendingResumeTime;
    QString m_itemId;
    QString m_episodeId;  // poddavsnitt (tomt för böcker)
    QString m_title;
    QString m_author;
    QString m_coverUrl;
    QString m_sessionId;
    QString m_ino;       // filens ino (fallback för servrar utan publika session-rutter)
    bool m_endEmitted;   // endOfTrack redan skickad för detta spår
    qint64 m_durationSec;
    double m_speed;
    int m_syncIntervalSec;
};

#endif // PLAYERCONTROLLER_H
