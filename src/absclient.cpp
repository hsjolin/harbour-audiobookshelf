#include "absclient.h"

#include <QNetworkRequest>
#include <QBuffer>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>
#include <QJsonValue>
#include "settingsstore.h"

AbsClient::AbsClient(QObject *parent)
    : QObject(parent), m_nextId(1), m_refreshing(false),
      m_resumePending(false), m_reloginPending(false), m_logoutRequested(false),
      m_loginInFlight(false)
{
    loadSession();
    // Sessionen återupptas med tokens: en sparad access-token gäller direkt,
    // annars förnyas den med refresh-token. Lösenord sparas aldrig på disk,
    // så ingen inloggning med användarnamn/lösenord sker automatiskt vid start.
    // Sker här så att den inte beror på vilken QML-sida som först skapas.
    if (!m_logoutRequested && m_token.isEmpty() && !m_refreshToken.isEmpty())
        resumeSession();
}

void AbsClient::loadSession()
{
    QSettings s(appSettingsPath(), QSettings::IniFormat);
    m_serverUrl = s.value("server/url").toString();
    m_token = s.value("auth/token").toString();
    m_refreshToken = s.value("auth/refreshtoken").toString();
    m_userName = s.value("auth/username").toString();
    // Lösenord sparas inte längre — rensa eventuellt lösenord från äldre versioner.
    if (s.contains("auth/password")) {
        s.remove("auth/password");
        s.sync();
    }
    emit serverUrlChanged();
    emit userNameChanged();
    emit loggedInChanged();
}

void AbsClient::saveSession()
{
    QSettings s(appSettingsPath(), QSettings::IniFormat);
    s.setValue("server/url", m_serverUrl);
    s.setValue("auth/token", m_token);
    s.setValue("auth/refreshtoken", m_refreshToken);
    s.setValue("auth/username", m_userName);
    s.sync();
}

bool AbsClient::hasLoginCredentials() const
{
    return !m_serverUrl.isEmpty() && !m_userName.isEmpty() && !m_password.isEmpty();
}

void AbsClient::resumeSession()
{
    m_resumePending = true;
    startTokenRefresh();
}

void AbsClient::forgetCredentials()
{
    m_password.clear();
    m_userName.clear();
    m_logoutRequested = true;
    QSettings s(appSettingsPath(), QSettings::IniFormat);
    s.remove("auth/password");
    s.remove("auth/username");
    s.remove("auth/token");
    s.remove("auth/refreshtoken");
    s.sync();
    emit userNameChanged();
}

void AbsClient::logout()
{
    // Meddela servern att sessionen ska avslutas (fire-and-forget)
    if (!m_serverUrl.isEmpty() && !m_refreshToken.isEmpty()) {
        QNetworkRequest req(QUrl(normalizedUrl("/auth/logout")));
        req.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
        req.setRawHeader("x-refresh-token", m_refreshToken.toUtf8());
        QNetworkReply *reply = m_nam.post(req, QByteArray());
        connect(reply, SIGNAL(finished()), reply, SLOT(deleteLater()));
    }
    m_logoutRequested = true;
    m_token.clear();
    m_refreshToken.clear();
    m_password.clear();
    // Användarnamnet och server-url:n behålls så att inloggningsfältena är
    // förifyllda; tokens tas bort så att sessionen inte återupptas.
    QSettings s(appSettingsPath(), QSettings::IniFormat);
    s.remove("auth/token");
    s.remove("auth/refreshtoken");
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

int AbsClient::sendRequest(QNetworkAccessManager::Operation op,
                           const QString &path,
                           const QVariantMap &body,
                           bool authRequired)
{
    int requestId = m_nextId++;
    sendRequestWithId(op, path, body, authRequired, requestId, false);
    return requestId;
}

QNetworkReply *AbsClient::sendRequestWithId(QNetworkAccessManager::Operation op,
                                            const QString &path,
                                            const QVariantMap &body,
                                            bool authRequired,
                                            int requestId,
                                            bool isRetry)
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
        // den en QIODevice* som läses ASYNKRON (först när anslutningen
        // accepterar datan). Bufferten får därför äga en kopia av datan
        // (setData) — inte peka på payload som ligger på anroparens stack,
        // annars blir det use-after-free när QtNetwork läser kroppen senare.
        QBuffer *buffer = new QBuffer();
        buffer->setData(payload);
        buffer->open(QIODevice::ReadOnly);
        reply = m_nam.sendCustomRequest(req, "PATCH", buffer);
        buffer->setParent(reply);
        break;
    }
    reply->setProperty("requestId", requestId);
    reply->setProperty("reqOp", static_cast<int>(op));
    reply->setProperty("reqPath", path);
    reply->setProperty("reqBody", body);
    reply->setProperty("authReq", authRequired);
    reply->setProperty("isRetry", isRetry);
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
    int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    if (isLogin)
        m_loginInFlight = false;

    // Access-tokenen upphör efter ~1 timme (server >= 2.26): förnya den med
    // refresh-tokenen och kör om begäran en gång.
    if (status == 401 && !isLogin && reply->property("authReq").toBool()
            && !reply->property("isRetry").toBool() && !m_refreshToken.isEmpty()) {
        PendingRetry pending;
        pending.requestId = id;
        pending.op = static_cast<QNetworkAccessManager::Operation>(reply->property("reqOp").toInt());
        pending.path = reply->property("reqPath").toString();
        pending.body = reply->property("reqBody").toMap();
        m_refreshQueue.append(pending);
        reply->deleteLater();
        if (!m_refreshing)
            startTokenRefresh();
        return;
    }

    QString errorMsg;
    if (reply->error() != QNetworkReply::NoError)
        errorMsg = reply->errorString();
    if (status > 0 && !errorMsg.isEmpty())
        errorMsg = QString("%1 (HTTP %2)").arg(errorMsg).arg(status);
    reply->deleteLater();

    if (!errorMsg.isEmpty()) {
        QString msg = errorMsg;
        if (isLogin) {
            emit loginFailed(status == 401 || status == 403
                             ? tr("Fel användarnamn eller lösenord.")
                             : msg);
            // Misslyckades även ominloggningen? Ge upp och logga ut.
            if (m_reloginPending) {
                m_reloginPending = false;
                logout();
                failQueuedRequests(tr("Inloggningen har gått ut. Logga in igen."));
            }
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
        m_refreshToken = user.value("refreshToken").toString();
        m_userName = user.value("username").toString();
        m_reloginPending = false;
        saveSession();
        emit userNameChanged();
        emit loggedInChanged();
        emit loginSucceeded();
        // Begäranden som väntade på en förnyad token (via refresh eller
        // ominloggning): kör om dem nu.
        resendRefreshQueue();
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

void AbsClient::startTokenRefresh()
{
    m_refreshing = true;
    QNetworkRequest req(QUrl(normalizedUrl("/auth/refresh")));
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    req.setRawHeader("x-refresh-token", m_refreshToken.toUtf8());
    QNetworkReply *reply = m_nam.post(req, QByteArray());
    connect(reply, SIGNAL(finished()), this, SLOT(onRefreshFinished()));
}

void AbsClient::onRefreshFinished()
{
    QNetworkReply *reply = qobject_cast<QNetworkReply *>(sender());
    if (!reply)
        return;
    reply->deleteLater();
    m_refreshing = false;

    QByteArray data = reply->error() == QNetworkReply::NoError ? reply->readAll() : QByteArray();
    QJsonDocument doc = QJsonDocument::fromJson(data);
    QVariantMap user = doc.object().value("user").toObject().toVariantMap();
    QString accessToken = user.value("accessToken").toString();
    if (accessToken.isEmpty())
        accessToken = user.value("token").toString();

    if (!accessToken.isEmpty()) {
        m_token = accessToken;
        QString refreshToken = user.value("refreshToken").toString();
        if (!refreshToken.isEmpty())
            m_refreshToken = refreshToken; // tokenen roteras vid varje förnyelse
        saveSession();
        // Session-återupptagning vid appstart: meddela QML att appen är
        // inloggad igen utan att användaren behövt skriva lösenordet.
        if (m_resumePending) {
            m_resumePending = false;
            emit loggedInChanged();
            emit sessionRestored();
        }
        // Kör om de begäranden som fick 401, med samma id så att lyssnare
        // fortfarande kan para ihop anrop och svar.
        resendRefreshQueue();
        return;
    }

    // Förnyelsen misslyckades — refresh-tokenen är inte längre giltig.
    // Försök logga in igen med uppgifterna i minnet (endast möjligt om
    // användaren loggat in under denna session) innan vi ger upp.
    if (!m_reloginPending && !m_logoutRequested && hasLoginCredentials()) {
        m_reloginPending = true;
        login(m_serverUrl, m_userName, m_password);
        return;
    }

    m_reloginPending = false;
    bool wasResume = m_resumePending;
    m_resumePending = false;
    logout();
    failQueuedRequests(tr("Inloggningen har gått ut. Logga in igen."));
    if (wasResume)
        emit loginFailed(tr("Sessionen har gått ut. Logga in igen."));
}

void AbsClient::resendRefreshQueue()
{
    QList<PendingRetry> queue = m_refreshQueue;
    m_refreshQueue.clear();
    for (int i = 0; i < queue.size(); ++i) {
        const PendingRetry &pending = queue.at(i);
        sendRequestWithId(pending.op, pending.path, pending.body,
                          true, pending.requestId, true);
    }
}

void AbsClient::failQueuedRequests(const QString &message)
{
    for (int i = 0; i < m_refreshQueue.size(); ++i)
        emit requestFailed(m_refreshQueue.at(i).requestId, message);
    m_refreshQueue.clear();
}

int AbsClient::login(const QString &url, const QString &username, const QString &password)
{
    setServerUrl(url);
    m_userName = username;
    m_password = password;
    m_logoutRequested = false;

    // Cacha server-url och användarnamn direkt (även om inloggningen
    // misslyckas) så att fälten är förifyllda nästa gång. Lösenordet hålls
    // bara i minnet under sessionen och skrivs aldrig till disk.
    QSettings s(appSettingsPath(), QSettings::IniFormat);
    s.setValue("server/url", m_serverUrl);
    s.setValue("auth/username", m_userName);
    s.sync();
    emit userNameChanged();
    m_loginInFlight = true;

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
    return sendRequest(QNetworkAccessManager::GetOperation, path, QVariantMap(), true);
}

int AbsClient::apiPost(const QString &path, const QVariantMap &body)
{
    return sendRequest(QNetworkAccessManager::PostOperation, path, body, true);
}

int AbsClient::apiPatch(const QString &path, const QVariantMap &body)
{
    return sendRequest(QNetworkAccessManager::CustomOperation, path, body, true);
}

int AbsClient::getLibraries()
{
    return apiGet("/api/libraries");
}

int AbsClient::getPersonalized(const QString &libraryId)
{
    // Hyllor för startsidan (samma endpoint som webbappen använder):
    // continue-listening, newest-episodes, recently-added, listen-again.
    // Svaret är en JSON-array och wrappas därför som { "array": [...] }.
    return apiGet("/api/libraries/" + libraryId + "/personalized?limit=20");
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

int AbsClient::getMediaProgress(const QString &itemId, const QString &episodeId)
{
    QString path = "/api/me/progress/" + itemId;
    if (!episodeId.isEmpty())
        path += "/" + episodeId;
    return apiGet(path);
}

int AbsClient::getAllProgress()
{
    return apiGet("/api/me/progress");
}

int AbsClient::startPlaybackSession(const QString &itemId, const QString &episodeId)
{
    QVariantMap deviceInfo;
    deviceInfo.insert("clientName", "Sailfish Audiobookshelf");
    deviceInfo.insert("deviceId", "sailfish-os");
    QVariantMap body;
    body.insert("deviceInfo", deviceInfo);
    body.insert("mediaPlayer", "Sailfish OS App");
    // Direktuppspelning: QMediaPlayer kan inte spela serverns HLS-transkodning,
    // och utan detta väljer moderna servrar alltid transkodning.
    body.insert("forceDirectPlay", true);
    QString path = "/api/items/" + itemId + "/play";
    if (!episodeId.isEmpty())
        path += "/" + episodeId;
    return apiPost(path, body);
}

int AbsClient::updateMediaProgress(const QString &itemId, double time, double duration,
                                   const QString &episodeId)
{
    QVariantMap body;
    // Serverns fält heter currentTime (sekunder) — inte time. OBS: ABS <= 2.11
    // använde "time", men 2.12+ förväntar sig currentTime och tolkar annars
    // positionen som 0 (vilket gjorde att avsnitt försvann ur "Fortsätt lyssna").
    body.insert("currentTime", time);
    body.insert("duration", duration);
    // progress 0..1 krävs av servern när currentTime/duration anges
    if (duration > 0)
        body.insert("progress", time / duration);
    QString path = "/api/me/progress/" + itemId;
    if (!episodeId.isEmpty())
        path += "/" + episodeId;
    return apiPatch(path, body);
}

int AbsClient::markEpisodeFinished(const QString &itemId, const QString &episodeId,
                                   bool finished)
{
    QVariantMap body;
    body.insert("isFinished", finished);
    QString path = "/api/me/progress/" + itemId;
    if (!episodeId.isEmpty())
        path += "/" + episodeId;
    return apiPatch(path, body);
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

QString AbsClient::sessionTrackUrl(const QString &sessionId, int trackIndex) const
{
    if (m_serverUrl.isEmpty() || sessionId.isEmpty())
        return QString();
    // Publik rutt (server >= 2.22): sessions-id:t är den enda behörigheten,
    // URL:en gäller bara medan uppspelningssessionen är öppen på servern.
    return m_serverUrl + "/public/session/" + sessionId + "/track/" + QString::number(trackIndex);
}
