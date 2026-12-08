#include "absclient.h"

#include <QNetworkRequest>
#include <QBuffer>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>
#include <QJsonValue>
#include <QSettings>

AbsClient::AbsClient(QObject *parent)
    : QObject(parent), m_nextId(1)
{
    loadSession();
}

void AbsClient::loadSession()
{
    QSettings s;
    m_serverUrl = s.value("server/url").toString();
    m_token = s.value("auth/token").toString();
    m_userName = s.value("auth/username").toString();
    emit serverUrlChanged();
    emit userNameChanged();
    emit loggedInChanged();
}

void AbsClient::saveSession()
{
    QSettings s;
    s.setValue("server/url", m_serverUrl);
    s.setValue("auth/token", m_token);
    s.setValue("auth/username", m_userName);
    s.sync();
}

void AbsClient::logout()
{
    m_token.clear();
    QSettings s;
    s.remove("auth/token");
    s.sync();
    emit loggedInChanged();
}

void AbsClient::setServerUrl(const QString &url)
{
    QString normalized = url.trimmed();
    while (normalized.endsWith('/'))
        normalized.chop(1);
    if (normalized != m_serverUrl) {
        m_serverUrl = normalized;
        emit serverUrlChanged();
    }
}

QString AbsClient::normalizedUrl(const QString &path) const
{
    if (path.startsWith("http://") || path.startsWith("https://"))
        return path;
    return m_serverUrl + path;
}

QNetworkReply *AbsClient::sendRequest(QNetworkAccessManager::Operation op,
                                      const QString &path,
                                      const QVariantMap &body,
                                      bool authRequired)
{
    QUrl url(normalizedUrl(path));
    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    if (authRequired && !m_token.isEmpty())
        req.setRawHeader("Authorization", "Bearer " + m_token.toUtf8());

    QNetworkReply *reply = 0;
    QByteArray payload = QJsonDocument(QJsonObject::fromVariantMap(body)).toJson(QJsonDocument::Compact);
    switch (op) {
    case QNetworkAccessManager::GetOperation:
        reply = m_nam.get(req);
        break;
    case QNetworkAccessManager::PostOperation:
        reply = m_nam.post(req, payload);
        break;
    case QNetworkAccessManager::PutOperation:
        reply = m_nam.put(req, payload);
        break;
    case QNetworkAccessManager::DeleteOperation:
        reply = m_nam.deleteResource(req);
        break;
    default:
        // PATCH skickas som eget verb via sendCustomRequest. I Qt 5.6 tar
        // den en QIODevice*, så payload lindas in i en QBuffer som lever
        // tills svaret är klart (parent = reply).
        QBuffer *buffer = new QBuffer(&payload);
        buffer->open(QIODevice::ReadOnly);
        reply = m_nam.sendCustomRequest(req, "PATCH", buffer);
        buffer->setParent(reply);
        break;
    }
    reply->setProperty("requestId", m_nextId);
    connect(reply, SIGNAL(finished()), this, SLOT(onReplyFinished()));
    return reply;
}

void AbsClient::onReplyFinished()
{
    QNetworkReply *reply = qobject_cast<QNetworkReply *>(sender());
    if (!reply)
        return;
    int id = reply->property("requestId").toInt();
    bool isLogin = reply->property("isLogin").toBool();
    reply->deleteLater();

    if (reply->error() != QNetworkReply::NoError) {
        int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        QString msg = reply->errorString();
        if (status > 0)
            msg = QString("%1 (HTTP %2)").arg(msg).arg(status);
        if (isLogin) {
            emit loginFailed(status == 401 || status == 403
                             ? tr("Fel användarnamn eller lösenord.")
                             : msg);
            return;
        }
        // 401 betyder att token gått ut — logga ut användaren
        if (status == 401) {
            msg = tr("Inloggningen har gått ut. Logga in igen.");
            logout();
        }
        emit requestFailed(id, msg);
        return;
    }

    QByteArray data = reply->readAll();

    // Särskilt fall: lyckad inloggning — spara token från svaret
    if (isLogin) {
        QJsonDocument loginDoc = QJsonDocument::fromJson(data);
        QVariantMap user = loginDoc.object().value("user").toObject().toVariantMap();
        QString accessToken = user.value("accessToken").toString();
        if (accessToken.isEmpty())
            accessToken = user.value("token").toString();
        if (accessToken.isEmpty()) {
            emit loginFailed(tr("Servern returnerade ingen åtkomst-token."));
            return;
        }
        m_token = accessToken;
        m_userName = user.value("username").toString();
        saveSession();
        emit userNameChanged();
        emit loggedInChanged();
        emit loginSucceeded();
        return;
    }
    QJsonDocument doc = QJsonDocument::fromJson(data);
    if (!doc.isObject() && !doc.isArray()) {
        // Vissa svar (t.ex. radering) kan vara tomma eller ren text
        emit requestFinished(id, QVariantMap());
        return;
    }
    QVariantMap result;
    if (doc.isObject())
        result = doc.object().toVariantMap();
    else
        result.insert("array", doc.array().toVariantList());
    emit requestFinished(id, result);
}

int AbsClient::login(const QString &url, const QString &username, const QString &password)
{
    setServerUrl(url);
    QVariantMap body;
    body.insert("username", username);
    body.insert("password", password);

    QUrl reqUrl(normalizedUrl("/login"));
    QNetworkRequest req(reqUrl);
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    // Be mobilen: returnera tokens i svaret istället för cookie
    req.setRawHeader("x-return-tokens", "true");

    QNetworkReply *reply = m_nam.post(req, QJsonDocument(QJsonObject::fromVariantMap(body)).toJson(QJsonDocument::Compact));
    reply->setProperty("requestId", m_nextId);
    reply->setProperty("isLogin", true);
    connect(reply, SIGNAL(finished()), this, SLOT(onReplyFinished()));
    return m_nextId++;
}

int AbsClient::apiGet(const QString &path)
{
    sendRequest(QNetworkAccessManager::GetOperation, path, QVariantMap(), true);
    return m_nextId++;
}

int AbsClient::apiPost(const QString &path, const QVariantMap &body)
{
    sendRequest(QNetworkAccessManager::PostOperation, path, body, true);
    return m_nextId++;
}

int AbsClient::apiPatch(const QString &path, const QVariantMap &body)
{
    sendRequest(QNetworkAccessManager::CustomOperation, path, body, true);
    return m_nextId++;
}

int AbsClient::getLibraries()
{
    return apiGet("/api/libraries");
}

int AbsClient::getLibraryItems(const QString &libraryId)
{
    return apiGet("/api/libraries/" + libraryId + "/items?limit=0&sort=media.metadata.title");
}

int AbsClient::getContinueListening()
{
    return apiGet("/api/me/items-in-progress?limit=50");
}

int AbsClient::getItem(const QString &itemId)
{
    return apiGet("/api/items/" + itemId);
}

int AbsClient::getMediaProgress(const QString &itemId)
{
    return apiGet("/api/me/progress/" + itemId);
}

int AbsClient::startPlaybackSession(const QString &itemId)
{
    QVariantMap deviceInfo;
    deviceInfo.insert("clientName", "Sailfish Audiobookshelf");
    deviceInfo.insert("deviceId", "sailfish-os");
    QVariantMap body;
    body.insert("deviceInfo", deviceInfo);
    body.insert("mediaPlayer", "Sailfish OS App");
    return apiPost("/api/items/" + itemId + "/play", body);
}

int AbsClient::updateMediaProgress(const QString &itemId, double time, double duration)
{
    QVariantMap body;
    body.insert("time", time);
    body.insert("duration", duration);
    // progress 0..1 krävs av servern när time/duration anges
    if (duration > 0)
        body.insert("progress", time / duration);
    return apiPatch("/api/me/progress/" + itemId, body);
}

QString AbsClient::coverUrl(const QString &itemId) const
{
    if (m_serverUrl.isEmpty() || itemId.isEmpty())
        return QString();
    return m_serverUrl + "/api/items/" + itemId + "/cover?token=" + m_token;
}

QString AbsClient::streamUrl(const QString &itemId, const QString &ino) const
{
    if (m_serverUrl.isEmpty() || itemId.isEmpty() || ino.isEmpty())
        return QString();
    return m_serverUrl + "/api/items/" + itemId + "/file/" + ino + "?token=" + m_token;
}
