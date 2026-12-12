#include "mpris.h"
#include "playercontroller.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>

// ---------------------------------------------------------------
// Rot-adaporn (org.mpris.MediaPlayer2)
// ---------------------------------------------------------------
MprisRootAdaptor::MprisRootAdaptor(Mpris *mpris)
    : QDBusAbstractAdaptor(mpris), m_mpris(mpris)
{
}

void MprisRootAdaptor::Quit()
{
    // Mpris-objektet ligger som barn under QGuiApplication och släpper
    // D-Bus-registreringen själv i destruktorn.
    QCoreApplication::quit();
}

// ---------------------------------------------------------------
// Spelar-adaporn (org.mpris.MediaPlayer2.Player)
// ---------------------------------------------------------------
MprisPlayerAdaptor::MprisPlayerAdaptor(Mpris *mpris)
    : QDBusAbstractAdaptor(mpris), m_mpris(mpris)
{
}

bool MprisPlayerAdaptor::canPlay() const
{
    return m_mpris->playerController()->hasItem();
}

bool MprisPlayerAdaptor::canPause() const
{
    return m_mpris->playerController()->hasItem();
}

bool MprisPlayerAdaptor::canSeek() const
{
    return m_mpris->playerController()->hasItem();
}

void MprisPlayerAdaptor::Play()
{
    PlayerController *player = m_mpris->playerController();
    if (player->hasItem() && !player->playing())
        player->togglePlayPause();
}

void MprisPlayerAdaptor::Pause()
{
    PlayerController *player = m_mpris->playerController();
    if (player->hasItem() && player->playing())
        player->togglePlayPause();
}

void MprisPlayerAdaptor::PlayPause()
{
    PlayerController *player = m_mpris->playerController();
    if (player->hasItem())
        player->togglePlayPause();
}

void MprisPlayerAdaptor::Stop()
{
    m_mpris->playerController()->stop();
}

void MprisPlayerAdaptor::Next()
{
    if (m_mpris->canGoNext())
        m_mpris->requestNext();
}

void MprisPlayerAdaptor::Previous()
{
    if (m_mpris->canGoPrevious())
        m_mpris->requestPrevious();
}

void MprisPlayerAdaptor::Seek(qint64 offsetUs)
{
    PlayerController *player = m_mpris->playerController();
    if (player->hasItem())
        player->seekRelative(offsetUs / 1000);
}

void MprisPlayerAdaptor::SetPosition(const QDBusObjectPath &trackId,
                                     qint64 positionUs)
{
    Q_UNUSED(trackId)
    PlayerController *player = m_mpris->playerController();
    if (player->hasItem())
        player->seek(positionUs / 1000);
}

void MprisPlayerAdaptor::OpenUri(const QString &uri)
{
    Q_UNUSED(uri)
}

// ---------------------------------------------------------------
// Mpris
// ---------------------------------------------------------------
Mpris::Mpris(PlayerController *player, QObject *parent)
    : QObject(parent),
      m_player(player),
      m_durationMs(0),
      m_canGoNext(false),
      m_canGoPrevious(false),
      m_trackCounter(0)
{
    new MprisRootAdaptor(this);
    new MprisPlayerAdaptor(this);

    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.registerObject(QStringLiteral("/org/mpris/MediaPlayer2"), this);
    bus.registerService(QStringLiteral("org.mpris.MediaPlayer2.harbour.audiobookshelf"));

    connect(m_player, SIGNAL(playingChanged()), this, SLOT(onPlayingChanged()));
    connect(m_player, SIGNAL(hasItemChanged()), this, SLOT(onHasItemChanged()));
    connect(m_player, SIGNAL(seeked(qint64)), this, SLOT(onSeeked(qint64)));
}

void Mpris::setTrack(const QString &title, const QString &author,
                     qint64 durationMs, const QString &artUrl)
{
    m_title = title;
    m_author = author;
    m_artUrl = artUrl;
    m_durationMs = durationMs;
    m_canGoNext = false;
    m_canGoPrevious = false;
    m_trackCounter++;

    QVariantMap props;
    props.insert(QStringLiteral("Metadata"), metadata());
    props.insert(QStringLiteral("CanGoNext"), false);
    props.insert(QStringLiteral("CanGoPrevious"), false);
    emitPropertiesChanged(QStringLiteral("org.mpris.MediaPlayer2.Player"), props);
}

void Mpris::setCanGoNext(bool can)
{
    if (m_canGoNext == can)
        return;
    m_canGoNext = can;
    QVariantMap props;
    props.insert(QStringLiteral("CanGoNext"), can);
    emitPropertiesChanged(QStringLiteral("org.mpris.MediaPlayer2.Player"), props);
}

void Mpris::setCanGoPrevious(bool can)
{
    if (m_canGoPrevious == can)
        return;
    m_canGoPrevious = can;
    QVariantMap props;
    props.insert(QStringLiteral("CanGoPrevious"), can);
    emitPropertiesChanged(QStringLiteral("org.mpris.MediaPlayer2.Player"), props);
}

QString Mpris::playbackStatus() const
{
    if (!m_player->hasItem())
        return QStringLiteral("Stopped");
    return m_player->playing() ? QStringLiteral("Playing") : QStringLiteral("Paused");
}

QVariantMap Mpris::metadata() const
{
    QVariantMap md;
    if (!m_player->hasItem())
        return md;
    md.insert(QStringLiteral("mpris:trackid"),
              QVariant::fromValue(QDBusObjectPath(
                  QStringLiteral("/org/mpris/MediaPlayer2/Track/%1").arg(m_trackCounter))));
    if (m_durationMs > 0)
        md.insert(QStringLiteral("mpris:length"), m_durationMs * 1000);
    if (!m_title.isEmpty())
        md.insert(QStringLiteral("xesam:title"), m_title);
    if (!m_author.isEmpty()) {
        QStringList artists;
        artists << m_author;
        md.insert(QStringLiteral("xesam:artist"), artists);
        md.insert(QStringLiteral("xesam:albumArtist"), artists);
        md.insert(QStringLiteral("xesam:album"), m_author);
    }
    if (!m_artUrl.isEmpty())
        md.insert(QStringLiteral("mpris:artUrl"), m_artUrl);
    return md;
}

qint64 Mpris::positionUs() const
{
    if (!m_player->hasItem())
        return 0;
    return m_player->position() * 1000;
}

void Mpris::emitPropertiesChanged(const QString &interface, const QVariantMap &props)
{
    QDBusMessage msg = QDBusMessage::createSignal(
        QStringLiteral("/org/mpris/MediaPlayer2"),
        QStringLiteral("org.freedesktop.DBus.Properties"),
        QStringLiteral("PropertiesChanged"));
    msg << interface << props << QStringList();
    QDBusConnection::sessionBus().send(msg);
}

void Mpris::emitSeeked(qint64 positionUs)
{
    QDBusMessage msg = QDBusMessage::createSignal(
        QStringLiteral("/org/mpris/MediaPlayer2"),
        QStringLiteral("org.mpris.MediaPlayer2.Player"),
        QStringLiteral("Seeked"));
    msg << positionUs;
    QDBusConnection::sessionBus().send(msg);
}

void Mpris::onPlayingChanged()
{
    QVariantMap props;
    props.insert(QStringLiteral("PlaybackStatus"), playbackStatus());
    emitPropertiesChanged(QStringLiteral("org.mpris.MediaPlayer2.Player"), props);
}

void Mpris::onHasItemChanged()
{
    QVariantMap props;
    props.insert(QStringLiteral("PlaybackStatus"), playbackStatus());
    props.insert(QStringLiteral("CanPlay"), m_player->hasItem());
    props.insert(QStringLiteral("CanPause"), m_player->hasItem());
    props.insert(QStringLiteral("CanSeek"), m_player->hasItem());
    if (!m_player->hasItem()) {
        m_title.clear();
        m_author.clear();
        m_artUrl.clear();
        m_durationMs = 0;
        props.insert(QStringLiteral("Metadata"), QVariantMap());
    }
    emitPropertiesChanged(QStringLiteral("org.mpris.MediaPlayer2.Player"), props);
}

void Mpris::onSeeked(qint64 positionMs)
{
    emitSeeked(positionMs * 1000);
}
