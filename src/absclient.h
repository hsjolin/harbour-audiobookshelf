#ifndef ABSCLIENT_H
#define ABSCLIENT_H

#include <QObject>
#include <QString>
#include <QVariantMap>
#include <QNetworkAccessManager>
#include <QNetworkReply>

/**
 * AbsClient — asynkron klient för Audiobookshelf-serverns REST-API.
 *
 * Varje anrop returnerar ett heltals-id. Resultatet skickas via signalerna
 * requestFinished(int id, QVariantMap resultat) eller
 * requestFailed(int id, QString felmeddelande), så att QML kan para ihop
 * anrop och svar utan nästlade callbacks.
 *
 * Autentisering sker med Bearer-token (JWT) som sparas i QSettings.
 * Servern accepterar även token som ?token= i URL:en, vilket används
 * för omslag och ljudströmmar.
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

    // Ladda/spara sparad session från QSettings
    Q_INVOKABLE void loadSession();
    Q_INVOKABLE void logout();

    // Autentisering. POST /login med x-return-tokens: true
    Q_INVOKABLE int login(const QString &url, const QString &username, const QString &password);

    // Generiska API-anrop (kräver inloggning). path börjar med "/api/..."
    Q_INVOKABLE int apiGet(const QString &path);
    Q_INVOKABLE int apiPost(const QString &path, const QVariantMap &body);
    Q_INVOKABLE int apiPatch(const QString &path, const QVariantMap &body);

    // Hjälpmetoder för vanliga anrop
    Q_INVOKABLE int getLibraries();
    Q_INVOKABLE int getLibraryItems(const QString &libraryId);
    Q_INVOKABLE int getContinueListening();
    Q_INVOKABLE int getItem(const QString &itemId);
    Q_INVOKABLE int getMediaProgress(const QString &itemId);
    Q_INVOKABLE int startPlaybackSession(const QString &itemId);
    Q_INVOKABLE int updateMediaProgress(const QString &itemId, double time, double duration);

    // Bygg full URL för omslag (token i query så Image kan ladda den)
    Q_INVOKABLE QString coverUrl(const QString &itemId) const;
    // Bygg ström-URL för en ljudfil (ino) med token i query
    Q_INVOKABLE QString streamUrl(const QString &itemId, const QString &ino) const;

    QString token() const { return m_token; }

signals:
    void serverUrlChanged();
    void userNameChanged();
    void loggedInChanged();
    void requestFinished(int id, const QVariantMap &result);
    void requestFailed(int id, const QString &message);
    void loginSucceeded();
    void loginFailed(const QString &message);

private slots:
    void onReplyFinished();

private:
    QNetworkReply *sendRequest(QNetworkAccessManager::Operation op,
                               const QString &path,
                               const QVariantMap &body,
                               bool authRequired);
    QString normalizedUrl(const QString &path) const;
    void saveSession();

    QNetworkAccessManager m_nam;
    QString m_serverUrl;
    QString m_token;
    QString m_userName;
    int m_nextId;
};

#endif // ABSCLIENT_H
