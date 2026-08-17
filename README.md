<p align="center">
  <img src="assets/dreamfigure-hero.png" alt="Vier droomfiguren verbonden in een kosmische constellatie rond een lichtende drempel" width="100%">
</p>

<h1 align="center">DreamFigureApp</h1>

<p align="center">
  <strong>Ontmoet de figuren uit je dromen. Geef ieder van hen een eigen stem.</strong>
</p>

<p align="center">
  <a href="https://www.apple.com/macos/"><img alt="macOS 13+" src="https://img.shields.io/badge/macOS-13%2B-111827?logo=apple&logoColor=white"></a>
  <a href="https://www.swift.org/"><img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white"></a>
  <img alt="Apple Silicon en Intel" src="https://img.shields.io/badge/Mac-Apple%20Silicon%20%7C%20Intel-6366F1">
  <a href="https://philip-wintrip.nl"><img alt="Website" src="https://img.shields.io/badge/website-philip--wintrip.nl-8B5CF6"></a>
</p>

<p align="center">
  Een native macOS-app waarin droomfiguren samen een visuele constellatie vormen.<br>
  Open een figuur, voer een afzonderlijk blijvend gesprek en keer altijd terug naar het grotere geheel.
</p>

## Een constellatie die terugpraat

DreamFigureApp combineert een rustige deep-space-interface met figuurspecifieke AI-gesprekken. Elk droomfiguur krijgt een eigen archetype, symboliek, emotionele toon en spreekstijl. De app gebruikt die eigenschappen als *voice DNA*, zodat De Maanwachter anders klinkt dan Het Wilde Kind of De Drempelhoeder.

- **Een eigen chat per figuur** — gesprekken blijven strikt van elkaar gescheiden.
- **Terug naar Constellaties** — navigeren wist de context nooit.
- **Figuurspecifieke starters** — ieder gesprek begint vanuit passende symbolen en vragen.
- **Channelingstatus** — subtiele aura's en toestanden voor luisteren, afstemmen en spreken.
- **Lokale continuïteit** — figuren en gesprekken blijven tussen app-sessies bewaard.
- **Veilige sleutels** — Grok- en DeepSeek-sleutels staan uitsluitend in macOS Keychain.
- **Native toegankelijkheid** — semantische kleuren, selecteerbare tekst en reduced-motionondersteuning.

## Zo ziet het eruit

| Constellatie | Gesprek met een droomfiguur |
| --- | --- |
| ![Donkere constellatieweergave met vier droomfiguren](assets/constellation-dark.png) | ![Chatweergave met De Maanwachter](assets/chat-dark.png) |

De interface past zich aan de lichte of donkere macOS-weergave aan en schaalt van een compacte stapelweergave naar een ruime tweekolomsconstellatie.

## Channeling, maar gegrond

De immersieve gespreksopbouw groeide uit een eerder experiment, **DeepSpaceOracle**: een gelaagde persona, recente gesprekscontext en een voelbare overgang tussen stilte en antwoord.

DreamFigureApp presenteert dit nadrukkelijk als een **AI-ondersteunde symbolische interpretatie**. De systeemprompt voorkomt claims over werkelijk spiritcontact, profetie, diagnoses of bovennatuurlijke zekerheid. Het figuur biedt perspectief en open vragen; de gebruiker bepaalt zelf de betekenis.

## Snel starten

Vereisten:

- macOS 13 Ventura of nieuwer
- Xcode Command Line Tools
- Een API-sleutel van [xAI](https://x.ai/) en/of [DeepSeek](https://www.deepseek.com/)

```bash
git clone https://github.com/pwintri2/DreamFigureApp.git
cd DreamFigureApp

# Tests uitvoeren en de universele app bouwen
./build.sh --test

# De gebouwde app openen
open Build/DreamFigureApp.app
```

Of bouw en start in één keer:

```bash
./build.sh --test --run
```

Het script bouwt waar mogelijk één universele app voor Apple Silicon en Intel, maakt een volledige `.app`-bundle en ondertekent die lokaal ad-hoc. Voor distributie buiten de eigen Mac zijn Developer ID-signing en notarization nodig.

## API instellen

1. Open **Instellingen** in DreamFigureApp.
2. Kies **Grok** of **DeepSeek**.
3. Vul de API-sleutel en eventueel een andere modelnaam in.
4. Bewaar de instellingen en open een droomfiguur.

De app gebruikt de officiële OpenAI-compatibele chat-completions-endpoints van beide providers. Alleen de relevante recente context van het gekozen figuur wordt verstuurd. API-sleutels komen niet in broncode, UserDefaults of gespreksexports terecht.

## Architectuur

```text
DreamFigureApp/
├── DreamFigureApp/
│   ├── DreamFigureApp.swift   # App-entrypoint en vensterlevensduur
│   ├── ContentView.swift      # Constellatie-, chat- en instellingeninterface
│   ├── Models.swift           # Figuren, gesprekken, providers en prompts
│   ├── ChatManager.swift      # Navigatie, opslag en chatorkestratie
│   └── APIService.swift       # Netwerklaag en macOS Keychain
├── Tests/
│   └── DreamFigureAppTests.swift
├── assets/                    # README-hero en interfacebeelden
├── build.sh
└── README.md
```

Er zijn geen externe Swift-pakketten en geen Xcode-project nodig.

## Testdekking

`./build.sh --test` controleert:

- unieke voorbeeldfiguren en persoonlijke gespreksstarters;
- transparantie en veiligheidsgrenzen van de channelingprompt;
- contexttrim zonder halve gebruiker/assistent-beurten;
- verliesloze Codable round-trips;
- navigatie terug naar de constellatie en isolatie tussen figuurgesprekken.

De code typecheckt daarnaast met Swift 6 strict concurrency en warnings-as-errors.

## Privacy en zorgvuldig gebruik

- Gesprekken en figuren worden lokaal op de Mac bewaard.
- De gekozen provider ontvangt alleen context die nodig is om een antwoord te maken.
- Taalmodellen kunnen overtuigend klinken en toch onjuist zijn.
- Gebruik de app niet als vervanging voor medische, psychologische, juridische of financiële hulp.
- Behandel antwoorden als uitnodigingen tot reflectie, niet als feiten of voorspellingen.

## Maker

DreamFigureApp is gemaakt door **Philip Wintrip**.

Meer projecten en achtergrond: **[philip-wintrip.nl](https://philip-wintrip.nl)**
