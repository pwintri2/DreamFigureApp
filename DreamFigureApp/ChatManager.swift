import Foundation
import Combine

@MainActor
final class ChatManager: ObservableObject {
    @Published private(set) var dreamFigures: [DreamFigure]
    @Published private(set) var conversations: [UUID: FigureConversation]
    @Published var selectedFigureID: UUID?
    @Published var channelState: ChannelState = .idle
    @Published var errorMessage: String?
    @Published var apiConfig: APIConfig
    @Published var isShowingSettings = false
    @Published var isShowingAddFigure = false

    private let apiService: APIServiceProtocol
    private let persistenceURL: URL
    private let apiKeyProvider: (APIProvider) -> String
    private var activeRequestFigureID: UUID?
    private var lastFailedFigureID: UUID?

    init(
        apiService: APIServiceProtocol = APIService(),
        persistenceURL: URL? = nil,
        apiKeyProvider: @escaping (APIProvider) -> String = {
            (try? KeychainStore.apiKey(for: $0)) ?? ""
        }
    ) {
        self.apiService = apiService
        self.persistenceURL = persistenceURL ?? Self.defaultPersistenceURL()
        self.apiKeyProvider = apiKeyProvider

        if let savedState = Self.loadState(from: self.persistenceURL) {
            dreamFigures = savedState.dreamFigures.isEmpty ? DreamFigure.samples : savedState.dreamFigures
            conversations = Dictionary(
                uniqueKeysWithValues: savedState.conversations.map { ($0.figureID, $0) }
            )
            apiConfig = savedState.apiConfig
        } else {
            dreamFigures = DreamFigure.samples
            conversations = [:]
            apiConfig = APIConfig()
        }
    }

    var selectedFigure: DreamFigure? {
        guard let selectedFigureID else { return nil }
        return dreamFigures.first { $0.id == selectedFigureID }
    }

    var activeConversation: FigureConversation? {
        guard let selectedFigureID else { return nil }
        return conversations[selectedFigureID]
    }

    var activeMessages: [ChatMessage] {
        activeConversation?.messages ?? []
    }

    var hasConfiguredProvider: Bool {
        !apiKey(for: apiConfig.preferredProvider)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty
    }

    func openChat(with figure: DreamFigure) {
        guard dreamFigures.contains(where: { $0.id == figure.id }) else { return }

        if conversations[figure.id] == nil {
            conversations[figure.id] = FigureConversation(figureID: figure.id, messages: [])
            persist()
        }

        selectedFigureID = figure.id
        errorMessage = nil
        channelState = activeRequestFigureID == figure.id ? .channeling : .idle
    }

    func returnToConstellations() {
        selectedFigureID = nil
        errorMessage = nil
        channelState = .idle
    }

    func send(_ rawText: String) async {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !text.isEmpty else {
            errorMessage = "Schrijf eerst iets aan je droomfiguur."
            return
        }
        guard let figure = selectedFigure else {
            errorMessage = "Kies eerst een droomfiguur."
            return
        }
        guard activeRequestFigureID == nil else { return }

        let provider = apiConfig.preferredProvider
        let key = apiKey(for: provider).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            errorMessage = "Voeg eerst een API-sleutel voor \(provider.displayName) toe in Instellingen."
            channelState = .failed
            isShowingSettings = true
            return
        }

        var conversation = conversations[figure.id]
            ?? FigureConversation(figureID: figure.id, messages: [])
        conversation.messages.append(ChatMessage(role: .user, content: text))
        conversation.updatedAt = Date()
        conversations[figure.id] = conversation
        persist()

        await requestResponse(for: figure, apiKey: key)
    }

    func retryLastMessage() async {
        guard let figure = selectedFigure,
              lastFailedFigureID == figure.id,
              activeRequestFigureID == nil,
              conversations[figure.id]?.messages.last(where: { $0.role == .user }) != nil
        else { return }

        let provider = apiConfig.preferredProvider
        let key = apiKey(for: provider).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            errorMessage = "Voeg eerst een API-sleutel voor \(provider.displayName) toe in Instellingen."
            isShowingSettings = true
            return
        }

        await requestResponse(for: figure, apiKey: key)
    }

    func addFigure(
        name: String,
        description: String,
        archetype: String,
        symbols: [String],
        voiceStyle: String,
        emotionalTone: String,
        energyLevel: Double
    ) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, !cleanDescription.isEmpty else {
            errorMessage = "Naam en beschrijving zijn verplicht."
            return
        }

        let hueSeed = abs(cleanName.unicodeScalars.reduce(0) { partial, scalar in
            partial &+ Int(scalar.value)
        })
        let figure = DreamFigure(
            name: cleanName,
            description: cleanDescription,
            archetype: archetype.trimmingCharacters(in: .whitespacesAndNewlines),
            symbols: symbols
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty },
            voiceStyle: voiceStyle.trimmingCharacters(in: .whitespacesAndNewlines),
            emotionalTone: emotionalTone.trimmingCharacters(in: .whitespacesAndNewlines),
            energyLevel: min(max(energyLevel, 0), 1),
            accentHue: Double(hueSeed % 360) / 360
        )

        dreamFigures.append(figure)
        conversations[figure.id] = FigureConversation(figureID: figure.id, messages: [])
        isShowingAddFigure = false
        errorMessage = nil
        persist()
        openChat(with: figure)
    }

    func deleteFigure(_ figure: DreamFigure) {
        guard activeRequestFigureID != figure.id else {
            errorMessage = "Wacht tot het huidige antwoord klaar is voordat je dit figuur verwijdert."
            return
        }

        dreamFigures.removeAll { $0.id == figure.id }
        conversations.removeValue(forKey: figure.id)
        if selectedFigureID == figure.id {
            returnToConstellations()
        }
        persist()
    }

    func clearActiveConversation() {
        guard let figureID = selectedFigureID, activeRequestFigureID != figureID else { return }
        conversations[figureID] = FigureConversation(figureID: figureID, messages: [])
        errorMessage = nil
        lastFailedFigureID = nil
        channelState = .idle
        persist()
    }

    func saveSettings(config: APIConfig, grokKey: String, deepSeekKey: String) {
        do {
            try updateKey(grokKey, for: .grok)
            try updateKey(deepSeekKey, for: .deepSeek)
            apiConfig = config
            errorMessage = nil
            isShowingSettings = false
            persist()
        } catch {
            errorMessage = "De API-sleutel kon niet veilig worden bewaard: \(error.localizedDescription)"
        }
    }

    func apiKey(for provider: APIProvider) -> String {
        apiKeyProvider(provider)
    }

    func dismissError() {
        errorMessage = nil
        if channelState == .failed {
            channelState = .idle
        }
    }

    private func requestResponse(for figure: DreamFigure, apiKey: String) async {
        activeRequestFigureID = figure.id
        lastFailedFigureID = nil
        errorMessage = nil
        channelState = .channeling

        let constellation = dreamFigures.filter { $0.id != figure.id }
        let systemMessage = ChatMessage(
            role: .system,
            content: DreamPromptBuilder.systemPrompt(for: figure, constellation: constellation)
        )
        let history = DreamPromptBuilder.contextMessages(
            from: conversations[figure.id]?.messages ?? [],
            limit: 12
        )
        let provider = apiConfig.preferredProvider

        do {
            let response = try await apiService.send(
                messages: [systemMessage] + history,
                provider: provider,
                model: apiConfig.model(for: provider),
                apiKey: apiKey
            )

            var conversation = conversations[figure.id]
                ?? FigureConversation(figureID: figure.id, messages: [])
            conversation.messages.append(ChatMessage(role: .assistant, content: response))
            conversation.updatedAt = Date()
            conversations[figure.id] = conversation
            persist()

            activeRequestFigureID = nil
            if selectedFigureID == figure.id {
                channelState = .speaking
                try? await Task.sleep(nanoseconds: 850_000_000)
                if selectedFigureID == figure.id, activeRequestFigureID == nil {
                    channelState = .idle
                }
            }
        } catch is CancellationError {
            activeRequestFigureID = nil
            if selectedFigureID == figure.id {
                channelState = .idle
            }
        } catch {
            activeRequestFigureID = nil
            lastFailedFigureID = figure.id
            if selectedFigureID == figure.id {
                errorMessage = error.localizedDescription
                channelState = .failed
            }
        }
    }

    private func updateKey(_ rawKey: String, for provider: APIProvider) throws {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if key.isEmpty {
            try KeychainStore.deleteAPIKey(for: provider)
        } else {
            try KeychainStore.setAPIKey(key, for: provider)
        }
    }

    private func persist() {
        let state = PersistedState(
            dreamFigures: dreamFigures,
            conversations: Array(conversations.values),
            apiConfig: apiConfig
        )

        do {
            let directory = persistenceURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true,
                attributes: nil
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(state).write(to: persistenceURL, options: .atomic)
        } catch {
            errorMessage = "Lokale opslag is niet gelukt: \(error.localizedDescription)"
        }
    }

    private static func loadState(from url: URL) -> PersistedState? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(PersistedState.self, from: data)
    }

    private static func defaultPersistenceURL() -> URL {
        let base = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.temporaryDirectory
        return base
            .appendingPathComponent("DreamFigureApp", isDirectory: true)
            .appendingPathComponent("state.json", isDirectory: false)
    }
}

private struct PersistedState: Codable {
    var dreamFigures: [DreamFigure]
    var conversations: [FigureConversation]
    var apiConfig: APIConfig
}
