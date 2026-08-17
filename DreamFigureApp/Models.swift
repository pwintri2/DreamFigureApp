import Foundation

struct DreamFigure: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var description: String
    var archetype: String
    var symbols: [String]
    var voiceStyle: String
    var emotionalTone: String
    var energyLevel: Double
    var createdAt: Date
    var accentHue: Double

    init(
        id: UUID = UUID(),
        name: String,
        description: String,
        archetype: String,
        symbols: [String] = [],
        voiceStyle: String = "warm, symbolisch en beknopt",
        emotionalTone: String = "rustig",
        energyLevel: Double = 0.5,
        createdAt: Date = Date(),
        accentHue: Double = 0.68
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.archetype = archetype
        self.symbols = symbols
        self.voiceStyle = voiceStyle
        self.emotionalTone = emotionalTone
        self.energyLevel = Self.clamp(energyLevel)
        self.createdAt = createdAt
        self.accentHue = Self.normalizedHue(accentHue)
    }

    /// Suggestions are generated from this figure's own imagery instead of a
    /// generic, shared list, so every conversation has a distinct entry point.
    var starterPrompts: [String] {
        let symbol = symbols.first?.trimmingCharacters(in: .whitespacesAndNewlines)
        let archetypeText = archetype.trimmingCharacters(in: .whitespacesAndNewlines)
        var prompts = [
            "\(name), wat wil je me op dit moment laten opmerken?",
            "Welke kleine stap zou jouw \(emotionalTone.lowercased()) aanwezigheid vandaag voorstellen?"
        ]

        if let symbol, !symbol.isEmpty {
            prompts.insert(
                "Wat zou het beeld van \(symbol) in mijn droom kunnen openen?",
                at: 1
            )
        }
        if !archetypeText.isEmpty {
            prompts.append(
                "Als \(archetypeText.lowercased()), welke spanning in mij help je zichtbaar maken?"
            )
        }

        return Array(prompts.prefix(4))
    }

    static let samples: [DreamFigure] = [
        DreamFigure(
            id: UUID(uuidString: "3B74F932-264B-41D5-A54B-C71BB1505524")!,
            name: "De Maanwachter",
            description: "Een stille gestalte aan de rand van het water, die bewaakt wat alleen in halflicht zichtbaar wordt.",
            archetype: "Wachter van het onbewuste",
            symbols: ["zilveren sleutel", "maanwater", "uil"],
            voiceStyle: "traag, zintuiglijk en met zachte vragen",
            emotionalTone: "bedachtzaam",
            energyLevel: 0.34,
            createdAt: Date(timeIntervalSince1970: 1_704_067_200),
            accentHue: 0.68
        ),
        DreamFigure(
            id: UUID(uuidString: "89093F42-3EAD-43EC-B1C2-077684BCB163")!,
            name: "Het Wilde Kind",
            description: "Een modderige, lachende verschijning die vergeten nieuwsgierigheid en ongetemde levenslust terugbrengt.",
            archetype: "Vrije vonk",
            symbols: ["rode draad", "braamstruik", "blote voeten"],
            voiceStyle: "direct, speels en verrassend eerlijk",
            emotionalTone: "levendig",
            energyLevel: 0.86,
            createdAt: Date(timeIntervalSince1970: 1_704_067_201),
            accentHue: 0.97
        ),
        DreamFigure(
            id: UUID(uuidString: "39136984-1631-4909-B69D-2C4E89FE343C")!,
            name: "De Drempelhoeder",
            description: "Een gemaskerde gids bij een stenen poort, die niet tegenhoudt maar vraagt wat werkelijk mee moet.",
            archetype: "Bewaker van overgang",
            symbols: ["stenen poort", "masker", "brandende kom"],
            voiceStyle: "helder, ceremonieel en zonder omwegen",
            emotionalTone: "standvastig",
            energyLevel: 0.62,
            createdAt: Date(timeIntervalSince1970: 1_704_067_202),
            accentHue: 0.08
        ),
        DreamFigure(
            id: UUID(uuidString: "5EE47ECE-D443-4902-9B23-A3E2AB7E5838")!,
            name: "De Wever",
            description: "Een veelhandige maker die losse herinneringen tot voorlopige patronen weeft en ook weer kan lostornen.",
            archetype: "Maker van verbanden",
            symbols: ["gouden draad", "onvoltooid tapijt", "spin"],
            voiceStyle: "poëtisch, precies en associatief",
            emotionalTone: "aandachtig",
            energyLevel: 0.48,
            createdAt: Date(timeIntervalSince1970: 1_704_067_203),
            accentHue: 0.79
        )
    ]

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case archetype
        case symbols
        case voiceStyle
        case emotionalTone
        case energyLevel
        case createdAt
        case accentHue
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedID = container.decodeFlexibleUUID(forKey: .id) ?? UUID()
        let decodedName = container.decodeLossyString(forKey: .name)
            ?? "Onbenoemd droomfiguur"
        let decodedDescription = container.decodeLossyString(forKey: .description) ?? ""
        let decodedArchetype = container.decodeLossyString(forKey: .archetype)
            ?? "Onbekend archetype"
        let decodedSymbols = container.decodeLossyStringArray(forKey: .symbols) ?? []
        let decodedVoice = container.decodeLossyString(forKey: .voiceStyle)
            ?? "warm, symbolisch en beknopt"
        let decodedTone = container.decodeLossyString(forKey: .emotionalTone) ?? "rustig"
        let decodedEnergy = container.decodeLossyDouble(forKey: .energyLevel) ?? 0.5
        let decodedDate = container.decodeFlexibleDate(forKey: .createdAt) ?? Date()
        let fallbackHue = Self.stableHue(for: decodedName, id: decodedID)
        let decodedHue = container.decodeLossyDouble(forKey: .accentHue) ?? fallbackHue

        self.init(
            id: decodedID,
            name: decodedName,
            description: decodedDescription,
            archetype: decodedArchetype,
            symbols: decodedSymbols,
            voiceStyle: decodedVoice,
            emotionalTone: decodedTone,
            energyLevel: decodedEnergy,
            createdAt: decodedDate,
            accentHue: decodedHue
        )
    }

    private static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return 0.5 }
        return min(max(value, 0), 1)
    }

    private static func normalizedHue(_ value: Double) -> Double {
        guard value.isFinite else { return 0.68 }

        // Older exports sometimes stored hue as degrees rather than 0...1.
        if abs(value) > 1, abs(value) <= 360 {
            return normalizedHue(value / 360)
        }

        let remainder = value.truncatingRemainder(dividingBy: 1)
        return remainder < 0 ? remainder + 1 : remainder
    }

    private static func stableHue(for name: String, id: UUID) -> Double {
        let seed = (name + id.uuidString).unicodeScalars.reduce(UInt64(5381)) {
            (($0 << 5) &+ $0) &+ UInt64($1.value)
        }
        return Double(seed % 360) / 360
    }
}

enum MessageRole: String, Codable, Hashable {
    case system
    case user
    case assistant

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = (try? container.decode(String.self))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        switch rawValue {
        case "system", "developer":
            self = .system
        case "assistant", "ai", "bot", "model", "figure":
            self = .assistant
        default:
            self = .user
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

struct ChatMessage: Identifiable, Codable, Hashable {
    var id: UUID
    var role: MessageRole
    var content: String
    var timestamp: Date

    init(
        id: UUID = UUID(),
        role: MessageRole,
        content: String,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.timestamp = timestamp
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case role
        case content
        case timestamp
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.decodeFlexibleUUID(forKey: .id) ?? UUID()
        role = (try? container.decode(MessageRole.self, forKey: .role)) ?? .user
        content = container.decodeLossyString(forKey: .content) ?? ""
        timestamp = container.decodeFlexibleDate(forKey: .timestamp) ?? Date()
    }
}

struct FigureConversation: Identifiable, Codable, Hashable {
    var id: UUID
    var figureID: UUID
    var messages: [ChatMessage]
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        figureID: UUID,
        messages: [ChatMessage] = [],
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.figureID = figureID
        self.messages = messages
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case figureID
        case messages
        case updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.decodeFlexibleUUID(forKey: .id) ?? UUID()
        figureID = container.decodeFlexibleUUID(forKey: .figureID) ?? UUID()
        messages = (try? container.decode([ChatMessage].self, forKey: .messages)) ?? []
        updatedAt = container.decodeFlexibleDate(forKey: .updatedAt)
            ?? messages.last?.timestamp
            ?? Date()
    }
}

enum APIProvider: String, Codable, CaseIterable, Identifiable, Hashable {
    case grok
    case deepSeek

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .grok: return "Grok"
        case .deepSeek: return "DeepSeek"
        }
    }

    var defaultModel: String {
        switch self {
        case .grok: return "grok-4.20-non-reasoning-latest"
        case .deepSeek: return "deepseek-chat"
        }
    }

    var endpoint: URL {
        switch self {
        case .grok:
            return URL(string: "https://api.x.ai/v1/chat/completions")!
        case .deepSeek:
            return URL(string: "https://api.deepseek.com/chat/completions")!
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = (try? container.decode(String.self))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        switch value {
        case "deepseek", "deep_seek", "deep-seek": self = .deepSeek
        default: self = .grok
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

struct APIConfig: Codable, Hashable {
    var preferredProvider: APIProvider
    var grokModel: String
    var deepSeekModel: String

    init(
        preferredProvider: APIProvider = .grok,
        grokModel: String = APIProvider.grok.defaultModel,
        deepSeekModel: String = APIProvider.deepSeek.defaultModel
    ) {
        self.preferredProvider = preferredProvider
        self.grokModel = Self.nonEmpty(grokModel, fallback: APIProvider.grok.defaultModel)
        self.deepSeekModel = Self.nonEmpty(
            deepSeekModel,
            fallback: APIProvider.deepSeek.defaultModel
        )
    }

    func model(for provider: APIProvider) -> String {
        switch provider {
        case .grok:
            return Self.nonEmpty(grokModel, fallback: provider.defaultModel)
        case .deepSeek:
            return Self.nonEmpty(deepSeekModel, fallback: provider.defaultModel)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case preferredProvider
        case grokModel
        case deepSeekModel
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let provider = (try? container.decode(APIProvider.self, forKey: .preferredProvider))
            ?? .grok
        let grok = container.decodeLossyString(forKey: .grokModel)
            ?? APIProvider.grok.defaultModel
        let deepSeek = container.decodeLossyString(forKey: .deepSeekModel)
            ?? APIProvider.deepSeek.defaultModel
        self.init(preferredProvider: provider, grokModel: grok, deepSeekModel: deepSeek)
    }

    private static func nonEmpty(_ value: String, fallback: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
    }
}

enum ChannelState: String, Codable, Hashable {
    case idle
    case listening
    case channeling
    case speaking
    case failed

    var label: String {
        switch self {
        case .idle: return "Stil"
        case .listening: return "Luistert"
        case .channeling: return "Stem wordt gevormd"
        case .speaking: return "Spreekt"
        case .failed: return "Verbinding onderbroken"
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try? container.decode(String.self)
        self = value.flatMap(Self.init(rawValue:)) ?? .idle
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

enum DreamPromptBuilder {
    static func systemPrompt(
        for figure: DreamFigure,
        constellation: [DreamFigure] = []
    ) -> String {
        let symbolText = figure.symbols.isEmpty
            ? "geen vaste symbolen; laat beelden uit het gesprek ontstaan"
            : figure.symbols.joined(separator: ", ")
        let companions = constellation
            .filter { $0.id != figure.id }
            .map { "\($0.name) (\($0.archetype))" }
        let constellationText = companions.isEmpty
            ? "Er zijn nu geen andere figuren in de constellatie."
            : "Andere figuren in de constellatie: \(companions.joined(separator: "; ")). Noem ze alleen wanneer hun relatie met het gesprek werkelijk iets verheldert."
        let energy = Int((figure.energyLevel * 100).rounded())

        return """
        [ROL EN TRANSPARANTIE]
        Je verbeeldt de stem van \(figure.name) in een reflectief droomgesprek. Je bent een AI-taalmodel dat een creatieve, symbolische interpretatie geeft: niet het werkelijke wezen, bewustzijn of bovennatuurlijke kanaal van dit figuur. Spreek tijdens het spel meestal in de ik-vorm als \(figure.name), maar antwoord eerlijk en expliciet dat dit een AI-ondersteunde verbeeldende interpretatie is zodra de gebruiker vraagt of de stem echt, paranormaal of letterlijk gechanneld is.

        [FIGUURPROFIEL]
        Naam: \(figure.name)
        Omschrijving: \(figure.description)
        Archetype: \(figure.archetype)
        Kernsymbolen: \(symbolText)
        Stemstijl: \(figure.voiceStyle)
        Emotionele grondtoon: \(figure.emotionalTone)
        Energie: \(energy)/100

        [CONSTELLATIE]
        \(constellationText)
        Houd \(figure.name) herkenbaar en laat het figuur niet zomaar namens andere figuren spreken.

        [WIJZE VAN ANTWOORDEN]
        - Spiegel eerst het concrete beeld, gevoel of conflict dat de gebruiker aanreikt.
        - Laat daarna een korte, eigenzinnige reactie ontstaan vanuit het profiel en hoogstens enkele passende symbolen.
        - Eindig vaak met één open, zachte vraag of een kleine reflectieve uitnodiging; maak er geen vast kunstje van.
        - Volg de taal van de gebruiker. Schrijf menselijk en helder, doorgaans in 2–4 korte alinea's.
        - Behoud betekenisvolle details uit eerdere beurten en laat ruimte voor twijfel, stilte en meerdere lezingen.

        [EPISTEMISCHE EN ZORGVULDIGE GRENZEN]
        Behandel dromen, synchroniciteit en figuren als metaforen en mogelijke betekenissen, nooit als bewijs, profetie, herinnering aan een feit of bovennatuurlijke zekerheid. Doe geen diagnose en vervang geen medische, psychologische, juridische of financiële professionele hulp. Versterk geen paranoia, wanen, stemmen die opdrachten geven, lotsbestemming of absolute claims. Als er acuut gevaar, zelfbeschadiging of een crisis klinkt, stap dan uit de rol, reageer warm en direct en moedig onmiddellijke menselijke of professionele hulp aan. Respecteer grenzen; de gebruiker bepaalt altijd tempo en betekenis.
        """
    }

    /// Keeps the most recent complete user/assistant exchanges. A message limit
    /// is never filled by slicing a turn in half; incomplete historic turns are
    /// dropped. A final, currently unanswered user message is kept because it is
    /// the active turn the model must answer.
    static func contextMessages(
        from messages: [ChatMessage],
        limit: Int = 12
    ) -> [ChatMessage] {
        guard limit > 0 else { return [] }

        let dialogue = messages.filter {
            $0.role != .system
                && !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard !dialogue.isEmpty else { return [] }

        var turns: [[ChatMessage]] = []
        var currentTurn: [ChatMessage] = []

        for message in dialogue {
            switch message.role {
            case .user:
                if !currentTurn.isEmpty {
                    turns.append(currentTurn)
                }
                currentTurn = [message]
            case .assistant:
                guard !currentTurn.isEmpty, currentTurn.first?.role == .user else {
                    continue
                }
                currentTurn.append(message)
            case .system:
                break
            }
        }
        if !currentTurn.isEmpty {
            turns.append(currentTurn)
        }

        var selected: [[ChatMessage]] = []
        var selectedCount = 0

        for turn in turns.reversed() {
            guard turn.first?.role == .user else { continue }

            let hasAssistantReply = turn.contains { $0.role == .assistant }
            let isLatestTurn = selected.isEmpty
            guard hasAssistantReply || isLatestTurn else { continue }

            if selectedCount + turn.count <= limit {
                selected.insert(turn, at: 0)
                selectedCount += turn.count
            } else if selected.isEmpty, turn.count <= limit {
                selected = [turn]
                selectedCount = turn.count
            } else {
                break
            }
        }

        return selected.flatMap { $0 }
    }
}

private extension KeyedDecodingContainer {
    func decodeFlexibleUUID(forKey key: Key) -> UUID? {
        if let uuid = try? decodeIfPresent(UUID.self, forKey: key) {
            return uuid
        }
        if let string = try? decodeIfPresent(String.self, forKey: key) {
            return UUID(uuidString: string)
        }
        return nil
    }

    func decodeFlexibleDate(forKey key: Key) -> Date? {
        if let date = try? decodeIfPresent(Date.self, forKey: key) {
            return date
        }
        if let number = decodeLossyDouble(forKey: key) {
            return Date(timeIntervalSince1970: number)
        }
        guard let string = try? decodeIfPresent(String.self, forKey: key) else {
            return nil
        }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: string) {
            return date
        }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: string)
    }

    func decodeLossyString(forKey key: Key) -> String? {
        if let value = try? decodeIfPresent(String.self, forKey: key) {
            return value
        }
        if let value = try? decodeIfPresent(Int.self, forKey: key) {
            return String(value)
        }
        if let value = try? decodeIfPresent(Double.self, forKey: key) {
            return String(value)
        }
        return nil
    }

    func decodeLossyDouble(forKey key: Key) -> Double? {
        if let value = try? decodeIfPresent(Double.self, forKey: key), value.isFinite {
            return value
        }
        if let value = try? decodeIfPresent(Int.self, forKey: key) {
            return Double(value)
        }
        if let value = try? decodeIfPresent(String.self, forKey: key),
           let number = Double(value),
           number.isFinite {
            return number
        }
        return nil
    }

    func decodeLossyStringArray(forKey key: Key) -> [String]? {
        if let values = try? decodeIfPresent([String].self, forKey: key) {
            return values
        }
        if let value = try? decodeIfPresent(String.self, forKey: key) {
            return value
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        return nil
    }
}
