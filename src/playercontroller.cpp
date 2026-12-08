#include "playercontroller.h"
#include "absclient.h"

#include <QVariantList>

PlayerController::PlayerController(AbsClient *client, QObject *parent)
    : QObject(parent),
      m_client(client),
      m_player(new QMediaPlayer(this)),
      m_pendingSessionRequest(-1),
      m_pendingResumeTime(-1),
      m_durationSec(0),
      m_speed(1.0)
{
    connect(m_player, SIGNAL(positionChanged(qint64)), this, SLOT(onPositionChanged(qint64)));
    connect(m_player, SIGNAL(stateChanged(QMediaPlayer::State)), this, SLOT(onStateChanged(QMediaPlayer::State)));
    connect(m_player, SIGNAL(error(QMediaPlayer::Error)), this, SLOT(onError(QMediaPlayer::Error)));

    // Synka progress mot servern var 15:e sekund under uppspelning
    m_syncTimer.setInterval(15000);
    connect(&m_syncTimer, SIGNAL(timeout()), this, SLOT(syncProgress()));

    connect(m_client, SIGNAL(requestFinished(int,QVariantMap)),
            this, SLOT(onSessionStarted(int,QVariantMap)));
    connect(m_client, SIGNAL(requestFailed(int,QString)),
            this, SLOT(onSessionFailed(int,QString)));
}

bool PlayerController::playing() const
{
    return m_player->state() == QMediaPlayer::PlayingState;
}

qint64 PlayerController::position() const
{
    return m_player->position();
}

qint64 PlayerController::duration() const
{
    return m_player->duration();
}

void PlayerController::setSpeed(double speed)
{
    if (speed < 0.5)
        speed = 0.5;
    if (speed > 3.0)
        speed = 3.0;
    if (qAbs(speed - m_speed) > 0.001) {
        m_speed = speed;
        m_player->setPlaybackRate(speed);
        emit speedChanged();
    }
}

void PlayerController::setItemInfo(const QString &itemId, const QString &title, const QString &author)
{
    m_itemId = itemId;
    m_title = title;
    m_author = author;
    m_coverUrl = m_client->coverUrl(itemId);
    emit hasItemChanged();
    emit titleChanged();
}

void PlayerController::play(const QString &itemId, const QString &title,
                            const QString &author, double resumeTime,
                            const QString &episodeId)
{
    // Stoppa eventuell pågående uppspelning först
    m_player->stop();
    m_syncTimer.stop();
    m_sessionId.clear();
    emit sessionIdChanged();

    setItemInfo(itemId, title, author);
    m_episodeId = episodeId;

    m_pendingResumeTime = resumeTime;
    m_pendingSessionRequest = m_client->startPlaybackSession(itemId, episodeId);
}

void PlayerController::onSessionStarted(int id, const QVariantMap &result)
{
    if (id != m_pendingSessionRequest)
        return;
    m_pendingSessionRequest = -1;

    m_sessionId = result.value("id").toString();
    emit sessionIdChanged();

    // currentTime från sessionen (serverns sparade position)
    double serverTime = result.value("currentTime").toDouble();
    double startTime = (m_pendingResumeTime >= 0) ? m_pendingResumeTime : serverTime;

    QVariantList tracks = result.value("audioTracks").toList();
    if (tracks.isEmpty()) {
        emit playbackError(tr("Objektet saknar ljudspår."));
        return;
    }

    // playMethod: 0 = direktuppspelning, 2 = transkodning (HLS)
    int playMethod = result.value("playMethod").toInt();
    if (playMethod == 2) {
        emit playbackError(tr("Servern omkodade ljudet (HLS), vilket appen inte kan spela."));
        return;
    }

    QVariantMap track = tracks.first().toMap();
    m_durationSec = track.value("duration").toDouble();
    m_ino = track.value("ino").toString();

    // Ström-URL: spela filen via den publika session-rutten (server >= 2.22).
    // Ingen token behövs och URL:en överlever att access-tokenen upphör.
    QString url = m_client->sessionTrackUrl(m_sessionId, track.value("index").toInt());

    // Äldre servrar (< 2.22): strömma filen direkt med token i URL:en
    if (url.isEmpty()) {
        if (!m_ino.isEmpty()) {
            url = m_client->streamUrl(m_itemId, m_ino);
        } else {
            QString contentUrl = track.value("contentUrl").toString();
            if (contentUrl.startsWith("http"))
                url = contentUrl;
            else if (!contentUrl.isEmpty())
                url = m_client->serverUrl() + contentUrl
                        + (contentUrl.contains('?') ? "&" : "?") + "token=" + m_client->token();
        }
    }
    if (url.isEmpty()) {
        emit playbackError(tr("Kunde inte skapa någon ström-URL för ljudspåret."));
        return;
    }

    m_player->setMedia(QUrl(url));
    m_player->setPlaybackRate(m_speed);
    if (startTime > 0)
        m_player->setPosition(qint64(startTime * 1000));
    m_player->play();
    m_syncTimer.start();
}

void PlayerController::onSessionFailed(int id, const QString &message)
{
    if (id != m_pendingSessionRequest)
        return;
    m_pendingSessionRequest = -1;
    // 404 från /play betyder att objektet saknar ljudspår (t.ex. e-bok)
    if (message.contains("HTTP 404"))
        emit playbackError(tr("Objektet saknar ljudspår och kan inte spelas upp (kan vara en e-bok)."));
    else
        emit playbackError(message);
}

void PlayerController::togglePlayPause()
{
    if (m_player->state() == QMediaPlayer::PlayingState)
        pause();
    else
        m_player->play();
}

void PlayerController::pause()
{
    m_player->pause();
    saveProgress();
}

void PlayerController::seek(qint64 positionMs)
{
    m_player->setPosition(positionMs);
    emit positionChanged();
}

void PlayerController::seekRelative(qint64 deltaMs)
{
    qint64 target = m_player->position() + deltaMs;
    if (target < 0)
        target = 0;
    if (m_player->duration() > 0 && target > m_player->duration())
        target = m_player->duration();
    seek(target);
}

void PlayerController::stop()
{
    m_syncTimer.stop();
    m_player->stop();
    saveProgress();
    m_itemId.clear();
    m_episodeId.clear();
    m_sessionId.clear();
    emit hasItemChanged();
    emit sessionIdChanged();
}

void PlayerController::onPositionChanged(qint64)
{
    emit positionChanged();
}

void PlayerController::onStateChanged(QMediaPlayer::State state)
{
    Q_UNUSED(state);
    emit playingChanged();
    emit positionChanged();
    emit durationChanged();
}

void PlayerController::onError(QMediaPlayer::Error)
{
    emit playbackError(m_player->errorString());
}

void PlayerController::syncProgress()
{
    saveProgress();
}

void PlayerController::saveProgress()
{
    if (m_itemId.isEmpty() || m_player->duration() <= 0)
        return;
    m_client->updateMediaProgress(m_itemId,
                                  m_player->position() / 1000.0,
                                  m_player->duration() / 1000.0,
                                  m_episodeId);
}
