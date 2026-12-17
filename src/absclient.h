#ifndef ABSCLIENT_H
#define ABSCLIENT_H

#include <QObject>
#include <QString>
#include <QVariantMap>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QList>

/**
 * AbsClient — asynkron klient för Audiobookshelf-serverns REST-API.
 *
 * Varje anrop returnerar ett heltals-id. Resultatet skickas via signalerna
 * requestFinished(int id, QVariantMap resultat) eller
 * requestFailed(int id, QString felmeddelande), så att QML kan para ihop
 * anrop och svar utan nästlade callbacks.
 *
 * Autentisering sker med Bearer-token (JWT) som sparas i QSettings.
 * Sedan server v2.26 upphör access-tokenen efter ~1 timme; en refresh-token
 * används då för att förnya den automatiskt (POST /auth/refresh).
 */
class AbsClient : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString serverUrl READ serverUrl WRITE setServerUrl NOTIFY serverUrlChanged)
    Q_PROPERTY(QString userName READ userName NOTIFY userNameChanged)
    Q_PROPERTY(bool loggedIn READ loggedIn NOTIFY loggedInChanged)

public:
    explicit AbsClient(QObject *parent = 0);

    QString serverUrl() const { return m_serverUrl; }
    void setServerUrl(const QString &url);
    QString userName() const { return m_userName; }
    bool loggedIn() const { return !m_token.isEmpty(); }

    // Ladda/spara sparad session från QSettings (lösenord sparas aldrig)
    Q_INVOKABLE void loadSession();
    Q_INVOKABLE void logout();

    // Sant om användarnamn och lösenord finns i minnet (efter inloggning i
    // denna session) — möjliggör tyst ominloggning om refresh-tokenen går ut
    // medan appen används.
    Q_INVOKABLE bool hasLoginCredentials() const;
    // Ta bort sparad inloggning (användarnamn, tokens; server-url behålls)
    Q_INVOKABLE void forgetCredentials();

    // Autentisering. POST /login med x-return-tokens: true
    Q_INVOKABLE int login(const QString &url, const QString &username, const QString &password);

    // Generiska API-anrop (kräver inloggning). path börjar med "/api/..."
    Q_INVOKABLE int apiGet(const QString &path);
    Q_INVOKABLE int apiPost(const QString &path, const QVariantMap &body);
    Q_INVOKABLE int apiPatch(const QString &path, const QVariantMap &body);

    // Hjälpmetoder för vanliga anrop
    Q_INVOKABLE int getLibraries();
    // Startsidans hyllor: "Fortsätt lyssna", "Senast tillagda avsnitt",
    // "Senast tillagda" (poddar) och "Lyssna igen" (GET /api/libraries/:id/personalized)
    Q_INVOKABLE int getPersonalized(const QString &libraryId);
    Q_INVOKABLE int getLibraryItems(const QString &libraryId);
    Q_INVOKABLE int getContinueListening();
    Q_INVOKABLE int getItem(const QString &itemId);
    Q_INVOKABLE int getMediaProgress(const QString &itemId, const QString &episodeId = QString());
    // Alla användarens progresser i ett anrop (GET /api/me/progress),
    // array wrappas som { "array": [...] } — används av poddsidan
    Q_INVOKABLE int getAllProgress();
    Q_INVOKABLE int startPlaybackSession(const QString &itemId, const QString &episodeId = QString());
    Q_INVOKABLE int updateMediaProgress(const QString &itemId, double time, double duration,
                                         const QString &episodeId = QString());
    // Markera avsnittet som klart/oklart på servern (isFinished; PATCH på
    // samma progress-resurs som vanlig positionsynk) — används av
    // inställningen "Markera avsnitt slutfört automatiskt" och av knapparna
    // för att markera ett avsnitt som spelat/ospelat
    Q_INVOKABLE int markEpisodeFinished(const QString &itemId, const QString &episodeId,
                                        bool finished = true);

    // Bygg full URL för omslag (token i query så Image kan ladda den)
    Q_INVOKABLE QString coverUrl(const QString &itemId) const;
    // Bygg ström-URL för en ljudfil (ino) med token i query (äldre servrar)
    Q_INVOKABLE QString streamUrl(const QString &itemId, const QString &ino) const;
    // Publik session-track-URL för direktuppspelning (server >= 2.22, ingen token behövs)
    Q_INVOKABLE QString sessionTrackUrl(const QString &sessionId, int trackIndex) const;

    QString token() const { return m_token; }

signals:
    void serverUrlChanged();
    void userNameChanged();
    void loggedInChanged();
    void requestFinished(int id, const QVariantMap &result);
    void requestFailed(int id, const QString &message);
    void loginSucceeded();
    void loginFailed(const QString &message);
    // Sessionen återupptogs med refresh-token vid appstart (inget nytt
    // inloggningsförsök behövdes).
    void sessionRestored();

private slots:
    void onReplyFinished();
    void onRefreshFinished();

private:
    // En begäran som väntar på att köras igen efter en token-förnyelse
    struct PendingRetry {
        int requestId;
        QNetworkAccessManager::Operation op;
        QString path;
        QVariantMap body;
    };

    int sendRequest(QNetworkAccessManager::Operation op,
                    const QString &path,
                    const QVariantMap &body,
                    bool authRequired);
    QNetworkReply *sendRequestWithId(QNetworkAccessManager::Operation op,
                                     const QString &path,
                                     const QVariantMap &body,
                                     bool authRequired,
                                     int requestId,
                                     bool isRetry);
    void startTokenRefresh();
    // Förnya access-token med refresh-token vid appstart (session-återupptagning)
    void resumeSession();
    void resendRefreshQueue();
    void failQueuedRequests(const QString &message);
    QString normalizedUrl(const QString &path) const;
    void saveSession();

    QNetworkAccessManager m_nam;
    QString m_serverUrl;
    QString m_token;
    QString m_refreshToken;
    QString m_userName;
    QString m_password;
    int m_nextId;
    bool m_refreshing;
    // true när en refresh pågår som session-återupptagning vid appstart
    bool m_resumePending;
    // true när begäranden väntar på en ominloggning efter misslyckad token-förnyelse
    bool m_reloginPending;
    // true efter att användaren aktivt valt "Logga ut" — hindra auto-inloggning
    bool m_logoutRequested;
    // true medan en inloggning pågår (hindrar dubbla försök)
    bool m_loginInFlight;
    QList<PendingRetry> m_refreshQueue;
};

#endif // ABSCLIENT_H
