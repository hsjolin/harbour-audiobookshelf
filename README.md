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
- **Lagring:** `QSettings` (server-URL, JWT-token, användarnamn) i
  `~/.config/com.familjensjolin/audiobookshelf/settings.ini` — appens
  sandboxprivata katalog. Sailjail whitelistar endast `~/.config/
  <OrganizationName>/<ApplicationName>` (ur `[X-Sailjail]` i desktop-filen)
  och döljer alla andra sökvägar under `$HOME`, så QSettings-filen måste ligga
  där för att inloggningen ska överleva omstarter i sandlådeläget
- **Översättningar:** Qt Linguist-flödet (`translations/*.ts` → `.qm` med
  `lrelease`). Appen laddar systemspråket automatiskt vid start och faller
  tillbaka på de engelska källsträngarna för ospråkade språk. Källsträngarna
  i QML (`qsTr`) och C++ (`tr()`) är engelska; svenska översättningar ligger
  i `translations/harbour-audiobookshelf-sv.ts`. `.qm`-filerna är
  incheckade färdigkompilerade eftersom CI-bygget saknar `lrelease` —
  generera om dem med
  `lrelease translations/harbour-audiobookshelf-sv.ts -qm translations/harbour-audiobookshelf-sv.qm`
  efter ändringar i `.ts`-filen (eller i källsträngarna).
- **Rättigheter:** desktop-filens `[X-Sailjail]`-grupp deklarerar
  `Permissions=Audio;Internet` — appen ber vid första uppstart bara om
  uppspelning (inkl. MPRIS-ägandet på D-Bus) och nätverk, inget annat.
  (Rättigheterna måste ligga i `[X-Sailjail]`-sektionen; en `Permissions=`
  i huvudsektionen ignoreras och appen hamnar i kompatibilitetsläge
  med standardprofilens alla rättigheter.)

## Funktioner

- Inloggning med användarnamn/lösenord (`POST /login`, Bearer-token sparas)
- Server-URL, användarnamn och tokens (access + refresh) sparas i appens
  QSettings-fil; **lösenordet sparas aldrig på disk** utan hålls bara i
  minnet under pågående session. Sessionen återupptas automatiskt vid start:
  access-token gäller direkt, annars förnyas den med refresh-tokenen
  (kan rensas med "Glöm sparad inloggning" på inloggningssidan).
- Lista över bibliotek (`GET /api/libraries`)
- Huvudsida med tre vyer som växlas via en sidomeny (hamburgerikonen högst
  upp till vänster; Silicas pulldown-menyer fungerar inte ihop med fast
  navigation och systemets kantgester äter svep):
  - **Startsidan:** fyra horisontellt scrollbara hyllor med omslag och namn
    (`GET /api/libraries/:id/personalized` — samma endpoint som webbappen):
    "Fortsätt lyssna" (påbörjade avsnitt, senast uppspelad först),
    "Senast tillagda avsnitt", "Senast tillagda poddar" och
    "Lyssna igen" (avslutade avsnitt, senast uppspelad först)
  - **Bibliotek:** alla poddar, filter på Genre/Tagg/Språk och sortering på
    Titel, Författare, Tillagd, Storlek, Antal avsnitt, Skapad, Ändrad
    (`GET /api/libraries/:id/items?limit=0`); klick öppnar poddsidan
  - **Senaste:** senast spelade avsnitt från alla poddar, sorterat på senast
    uppspelat (`GET /api/me/progress`, titlar via `GET /api/items/:id`);
    klick öppnar avsnittet
- Sidomenyn innehåller även Uppdatera (aktuell vy) och Logga ut
- Globala marginaler i AppGlobals: ~3 mm sidmarginal, ~8 mm toppmarginal
  (kameraön), ~4 mm bottenmarginal, radavstånd och miniatyrstorlek i listor
- Podd-sida med metadata-sammanfattning, sorterbar/filterbar avsnittslista
- Knapp för att markera ett avsnitt som spelat/ospelat — i avsnittslistan
  på poddsidan (bock-ikon, fylld = spelat) och på detaljsidan; statusen
  sparas på servern (PATCH på progress-resursen med `isFinished`) och
  uppdateras direkt i listan
- Biblioteksvy med omslag (`GET /api/libraries/:id/items`, omslag via `/api/items/:id/cover?token=…`)
- Detaljsida med omslagsbild, podd- och avsnittsnamn, upphovsperson,
  typ, genre, språk, längd, storlek och avsnittsnummer, med en
  uppspelningsknapp (`GET /api/items/:id`)
- Minispelare i nederkant (appens enda spelare, kvar oav navigation):
  backa 10 s, framåt 30 s, play/paus, föregående/nästa avsnitt,
  miniatyrbild, avsnittets namn, förloppsindikator och stäng
- MPRIS på D-Bus (`org.mpris.MediaPlayer2.harbour.audiobookshelf`): systemets
  mediekontroller kan spela/pausa, spola, byta avsnitt och se metadata
- Inställningssida (via sidomenyn, sparas i QSettings):
  språk (systemspråket är standard, kan överstyras till en specifikt språk),
  spela nästa avsnitt automatiskt + kösortering, hoppa över redan spelade
  (slutförda) avsnitt vid automatisk nästa avsnitt, markera avsnitt slutfört
  vid spårslut, synkningsintervall för position, standardfilter/sortering
  för poddsidans avsnittslista. Språk byts direkt i inställningssidan (utan
  appomstart): Qt 5.6 kan inte översätta om redan skapade QML-bindningar,
  så QML-vyn byggs om med det nya språket — inloggning, uppspelning och
  MPRIS lever kvar och öppna sidor läses in igen
- Startsidan uppdaterar sig varje gång den visas (gamla hyllor syns kvar
  tills nya data kommit, så sidan blinkar inte tom)
- Uppspelning startar en playback-session (`POST /api/items/:id/play` med `forceDirectPlay`)
  och strömmar ljudet från `/public/session/:id/track/:index` — en publik rutt där
  sessions-id:t är den enda behörigheten (server ≥ 2.22)
- Position synkas till servern var 15:e sekund (`PATCH /api/me/progress/:id`)
- Sedan server v2.26 upphör åtkomst-tokenen efter ~1 timme; appen förnyar den
  automatiskt med refresh-tokenen (`POST /auth/refresh`) och gör om misslyckade anrop

> **Serverkrav:** Audiobookshelf ≥ 2.22 (maj 2025) för strömning via playback-sessionen.
> Appen begär alltid direktuppspelning (`forceDirectPlay`) eftersom QMediaPlayer
> inte kan spela serverns HLS-transkodning.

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
./scripts/build-rpm.sh SailfishOS-latest-aarch64
```

## Projektstruktur

```
harbour-audiobookshelf.pro     qmake-projektfil (CONFIG += sailfishapp)
harbour-audiobookshelf.desktop
icons/harbour-audiobookshelf.png
rpm/                           paketeringsfiler för Jolla Store (harbour-*)
src/main.cpp                   app-start, registrerar absClient/player/mpris/settings i QML
src/absclient.{h,cpp}          REST-klient mot Audiobookshelf-API:t
src/playercontroller.{h,cpp}  QMediaPlayer-wrapper med sessions- och progresshantering
src/mpris.{h,cpp}             MPRIS på D-Bus (systemets mediekontroller)
src/appsettings.{h,cpp}      användarens inställningar (QSettings)
qml/harbour-audiobookshelf.qml  app-fönster + minispelare
qml/pages/LoginPage.qml        inloggning
qml/pages/TabsPage.qml         huvudsida: Startsidan/Bibliotek/Senaste + sidomeny
qml/pages/SettingsPage.qml      inställningar (auto-next, slutfört, synkning, standardval)
qml/pages/ValueDialog.qml       delad valsida (lista med bock)
qml/pages/LibrariesPage.qml    bibliotekslista
qml/pages/BookshelfPage.qml    rutnät över objekt i ett bibliotek
qml/pages/BookDetailsPage.qml  detaljer + starta uppspelning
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
| Starta session | `POST /api/items/:id/play` (med `forceDirectPlay: true`) |
| Hämta progress | `GET /api/me/progress/:id` |
| Spara progress | `PATCH /api/me/progress/:id[/:episodeId]` (fältet heter `currentTime`, inte `time` — servrar ≥ 2.12) |
| Markera spelat/ospelat | `PATCH /api/me/progress/:id[/:episodeId]` med `isFinished: true/false` |
| Strömma ljud | `GET /public/session/:id/track/:index` (ingen token, server ≥ 2.22) |
| Förnya token | `POST /auth/refresh` (header `x-refresh-token: …`) |

Servern accepterar JWT både som `Authorization: Bearer` och som `?token=` i URL:en
(används för omslag), men access-tokenen upphör efter ~1 timme på servrar ≥ 2.26.
