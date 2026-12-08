# Audiobookshelf för Sailfish OS

En native klient för [Audiobookshelf](https://github.com/advplyr/audiobookshelf)
byggd för Sailfish OS (Jolla) enligt Jollas rekommendationer:
**Qt 5 / QML med Silica-komponenter** och C++ för nätverk och uppspelning.

Appen efterliknar kärnfunktionaliteten i den officiella webbappen
(`audiobookshelf-app`): inloggning mot en server, bläddring i bibliotek,
"Fortsätt lyssna", detaljsidor och en ljudspelare med progress-synkronisering.

## Teknik

- **Språk:** QML (QtQuick 2.6, ES5-syntax för Qt 5.6-kompatibilitet) + C++11
- **UI:** Sailfish.Silica 1.0
- **Nätverk:** `QNetworkAccessManager` i `AbsClient` (src/absclient.cpp)
- **Uppspelning:** `QMediaPlayer` i `PlayerController` (src/playercontroller.cpp)
- **Lagring:** `QSettings` (server-URL, JWT-token, användarnamn)

## Funktioner

- Inloggning med användarnamn/lösenord (`POST /login`, Bearer-token sparas)
- Lista över bibliotek (`GET /api/libraries`)
- "Fortsätt lyssna" (`GET /api/me/items-in-progress`)
- Biblioteksvy med omslag (`GET /api/libraries/:id/items`, omslag via `/api/items/:id/cover?token=…`)
- Detaljsida med metadata och förlopp (`GET /api/items/:id`, `GET /api/me/progress/:id`)
- Spelare: play/paus, seek, ±15 s/30 s, hastighet 0.75–2.0×
- Uppspelning startar en playback-session (`POST /api/items/:id/play`) och strömmar
  direkt från `/api/items/:id/file/:ino?token=…`
- Position synkas till servern var 15:e sekund (`PATCH /api/me/progress/:id`)

## Bygga och köra

Kräver [Sailfish OS SDK](https://docs.sailfishos.org/Develop/):

```sh
cd audiobookshelf-app-sailfish
sfdk config            # välj target, t.ex. SailfishOS-latest-aarch64
sfdk build             # eller: mb2 -t SailfishOS-latest-aarch64 build
sfdk deploy            # installerar på telefonen via USB/WLAN
```

Alternativt klassiskt:

```sh
mb2 -t SailfishOS-latest-armv7hl -s rpm/harbour-audiobookshelf.spec build
```

## Deploya direkt från GitHub via Harpoon

[Harpoon](https://github.com/JuhaniLehtimaeki/Harpoon) är en uppdaterare för
Sailfish OS som hämtar appar direkt från GitHub-releases. Så här släpper du
appen utan egen server:

1. **Pusha projektet till ett GitHub-repo** (t.ex. `github.com/dittnamn/audiobookshelf-app-sailfish`)
2. **Tagga en release:** `git tag v0.1.0 && git push origin v0.1.0`
   - GitHub Actions (`.github/workflows/release.yml`) bygger då RPM-filer för
     `aarch64` och `armv7hl` i Sailfish SDK (Docker) och bifogar dem till releasen
3. **På telefonen:** installera **Harpoon**, öppna den → "Add another app" →
   klistra in repo-URL:en. Harpoon väljer automatiskt rätt RPM för din telefon
   och din Sailfish-version, och uppdaterar appen när du pushar nya taggar

Bygg lokalt innan du taggar, för att vara säker på att releasen fungerar:

```sh
./scripts/build-rpm.sh SailfishOS-5.2.0.15-aarch64
```

## Projektstruktur

```
harbour-audiobookshelf.pro     qmake-projektfil (CONFIG += sailfishapp)
harbour-audiobookshelf.desktop
icons/harbour-audiobookshelf.png
rpm/                           paketeringsfiler för Jolla Store (harbour-*)
src/main.cpp                   app-start, registrerar absClient/player i QML
src/absclient.{h,cpp}          REST-klient mot Audiobookshelf-API:t
src/playercontroller.{h,cpp}  QMediaPlayer-wrapper med sessions- och progresshantering
qml/harbour-audiobookshelf.qml  app-fönster
qml/pages/LoginPage.qml        inloggning
qml/pages/LibrariesPage.qml    fortsätt lyssna + bibliotek
qml/pages/BookshelfPage.qml    rutnät över objekt i ett bibliotek
qml/pages/BookDetailsPage.qml  detaljer + starta uppspelning
qml/pages/PlayerPage.qml       spelare
```

## API-referens (från audiobookshelf-servern)

| Användning | Endpoint |
|---|---|
| Logga in | `POST /login` (header `x-return-tokens: true`) |
| Bibliotek | `GET /api/libraries` |
| Objekt i bibliotek | `GET /api/libraries/:id/items` |
| Fortsätt lyssna | `GET /api/me/items-in-progress` |
| Objektdetaljer | `GET /api/items/:id` |
| Omslag | `GET /api/items/:id/cover?token=…` |
| Starta session | `POST /api/items/:id/play` |
| Hämta progress | `GET /api/me/progress/:id` |
| Spara progress | `PATCH /api/me/progress/:id` |
| Strömma ljud | `GET /api/items/:id/file/:ino?token=…` |

Servern accepterar JWT både som `Authorization: Bearer` och som `?token=` i URL:en.
