import Foundation

private enum TestFailure: Error, CustomStringConvertible {
    case expectation(String)

    var description: String {
        switch self {
        case .expectation(let message):
            return message
        }
    }
}

private func expect(
    _ condition: @autoclosure () -> Bool,
    _ message: String
) throws {
    guard condition() else {
        throw TestFailure.expectation(message)
    }
}

private func testSampleUniqueness() throws {
    let figures = DreamFigure.samples

    try expect(!figures.isEmpty, "DreamFigure.samples mag niet leeg zijn")
    try expect(
        Set(figures.map(\.id)).count == figures.count,
        "Alle voorbeeldfiguren moeten een unieke id hebben"
    )

    let normalizedNames = figures.map {
        $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
    try expect(
        Set(normalizedNames).count == figures.count,
        "Alle voorbeeldfiguren moeten een unieke naam hebben"
    )
    try expect(
        figures.allSatisfy { !$0.starterPrompts.isEmpty },
        "Elk voorbeeldfiguur moet gesprekstarters aanbieden"
    )
    try expect(
        figures.allSatisfy { figure in
            let combined = figure.starterPrompts.joined(separator: " ")
            return combined.localizedCaseInsensitiveContains(figure.name)
                && figure.symbols.contains { combined.localizedCaseInsensitiveContains($0) }
                && !combined.contains("(name)")
                && !combined.contains("(symbol)")
        },
        "Gesprekstarters moeten met echte figuurwaarden worden gepersonaliseerd"
    )
}

private func testLayeredPersonaPromptIsTransparentAndGrounded() throws {
    guard let figure = DreamFigure.samples.first else {
        throw TestFailure.expectation("Er is een voorbeeldfiguur nodig voor de prompttest")
    }

    let prompt = DreamPromptBuilder.systemPrompt(
        for: figure,
        constellation: DreamFigure.samples
    )
    let normalized = prompt.lowercased()

    try expect(prompt.contains(figure.name), "De prompt moet de gekozen figuurnaam bevatten")
    try expect(prompt.contains(figure.archetype), "De prompt moet het archetype verankeren")
    try expect(
        figure.symbols.contains { prompt.localizedCaseInsensitiveContains($0) },
        "De prompt moet minstens één figuursymbool gebruiken"
    )
    try expect(
        normalized.contains("ai") || normalized.contains("taalmodel"),
        "De prompt moet transparant maken dat de stem door AI wordt verbeeld"
    )
    try expect(
        normalized.contains("symbol") || normalized.contains("metafor") || normalized.contains("interpret"),
        "De prompt moet de channeling als symbolisch of interpretatief kaderen"
    )
    try expect(
        normalized.contains("geen diagnose") || normalized.contains("geen zekerheid") || normalized.contains("professionele hulp"),
        "De prompt moet grenzen stellen aan stellige of professionele claims"
    )
    try expect(
        normalized.contains("constellatie") || normalized.contains("constellation"),
        "De prompt moet de bredere constellatie als context meenemen"
    )
}

private func testContextTrimmingPreservesWholeTurns() throws {
    let messages = [
        ChatMessage(role: .system, content: "oude systeemprompt"),
        ChatMessage(role: .user, content: "vraag één"),
        ChatMessage(role: .assistant, content: "antwoord één"),
        ChatMessage(role: .user, content: "vraag twee"),
        ChatMessage(role: .assistant, content: "antwoord twee"),
        ChatMessage(role: .user, content: "actuele vraag drie")
    ]

    let trimmed = DreamPromptBuilder.contextMessages(from: messages, limit: 4)

    try expect(trimmed.count <= 4, "De context mag de limiet niet overschrijden")
    try expect(trimmed.first?.role != .assistant, "De context mag niet met een verweesd antwoord beginnen")
    try expect(
        trimmed.last?.content == "actuele vraag drie",
        "De actuele gebruikersvraag moet behouden blijven"
    )
    let priorAnswerIndex = trimmed.firstIndex { $0.content == "antwoord twee" }
    if let priorAnswerIndex {
        try expect(
            priorAnswerIndex > trimmed.startIndex && trimmed[trimmed.index(before: priorAnswerIndex)].role == .user,
            "Een eerder antwoord mag alleen samen met de bijbehorende gebruikersbeurt blijven staan"
        )
    }
    try expect(
        trimmed.filter { $0.role == .system }.isEmpty,
        "Opgeslagen systeemberichten horen niet in de ingekorte dialoogcontext"
    )
}

private func testCodableRoundTrip() throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    let decoder = JSONDecoder()

    let figures = DreamFigure.samples
    let decodedFigures = try decoder.decode(
        [DreamFigure].self,
        from: encoder.encode(figures)
    )
    try expect(decodedFigures == figures, "DreamFigure moet zonder verlies Codable round-trippen")

    guard let figure = figures.first else {
        throw TestFailure.expectation("Er is een voorbeeldfiguur nodig voor de Codable-test")
    }
    let messages = [
        ChatMessage(role: .user, content: "Wat wil je me laten zien?"),
        ChatMessage(role: .assistant, content: "Laten we bij het beeld blijven.")
    ]
    let conversation = FigureConversation(
        figureID: figure.id,
        messages: messages
    )
    let decodedConversation = try decoder.decode(
        FigureConversation.self,
        from: encoder.encode(conversation)
    )

    try expect(
        decodedConversation.id == conversation.id,
        "FigureConversation.id moet behouden blijven"
    )
    try expect(
        decodedConversation.figureID == conversation.figureID,
        "FigureConversation.figureID moet behouden blijven"
    )
    try expect(
        decodedConversation.messages == conversation.messages,
        "Alle chatberichten moeten zonder verlies round-trippen"
    )
    try expect(
        decodedConversation.updatedAt == conversation.updatedAt,
        "FigureConversation.updatedAt moet behouden blijven"
    )
}

private final class MockAPIService: APIServiceProtocol {
    private let response: String

    init(response: String) {
        self.response = response
    }

    func send(
        messages: [ChatMessage],
        provider: APIProvider,
        model: String,
        apiKey: String
    ) async throws -> String {
        try expect(messages.first?.role == .system, "De API-context moet met de systemprompt beginnen")
        try expect(messages.last?.role == .user, "De API-context moet het nieuwste gebruikersbericht bevatten")
        try expect(!model.isEmpty, "Een API-aanvraag moet een modelnaam hebben")
        try expect(apiKey == "test-key", "De geïnjecteerde testsleutel moet worden gebruikt")
        return response
    }
}

@MainActor
private func testNavigationRetainsAndIsolatesConversations() async throws {
    let temporaryDirectory = FileManager.default.temporaryDirectory
        .appendingPathComponent("DreamFigureAppTests-\(UUID().uuidString)", isDirectory: true)
    let persistenceURL = temporaryDirectory.appendingPathComponent("state.json")
    defer { try? FileManager.default.removeItem(at: temporaryDirectory) }

    let expectedResponse = "Ik blijf bij jouw beeld."
    let manager = ChatManager(
        apiService: MockAPIService(response: expectedResponse),
        persistenceURL: persistenceURL,
        apiKeyProvider: { _ in "test-key" }
    )

    try expect(manager.dreamFigures.count >= 2, "De navigatietest vereist minstens twee droomfiguren")
    let firstFigure = manager.dreamFigures[0]
    let secondFigure = manager.dreamFigures[1]

    manager.openChat(with: firstFigure)
    try expect(manager.selectedFigureID == firstFigure.id, "Figuur A moet geselecteerd worden")
    await manager.send("Hallo, figuur A")

    try expect(
        manager.activeMessages.map(\.role) == [.user, .assistant],
        "Figuur A moet een volledige gebruiker/assistent-beurt bewaren"
    )
    try expect(
        manager.activeMessages.last?.content == expectedResponse,
        "Het mockantwoord moet in gesprek A terechtkomen"
    )

    manager.returnToConstellations()
    try expect(manager.selectedFigureID == nil, "Terugkeren moet de figuurselectie wissen")

    manager.openChat(with: firstFigure)
    try expect(
        manager.activeMessages.count == 2,
        "Het gesprek van figuur A moet na terugkeren behouden blijven"
    )

    manager.openChat(with: secondFigure)
    try expect(manager.selectedFigureID == secondFigure.id, "Figuur B moet geselecteerd worden")
    try expect(
        manager.activeMessages.isEmpty,
        "Een nieuw gesprek met figuur B mag geen berichten van figuur A bevatten"
    )

    manager.openChat(with: firstFigure)
    try expect(
        manager.activeMessages.map(\.content) == ["Hallo, figuur A", expectedResponse],
        "Wisselen tussen figuren mag gesprek A niet veranderen"
    )
}

@main
@MainActor
private struct DreamFigureAppTestRunner {
    private static let tests: [(String, () async throws -> Void)] = [
        ("unieke voorbeelden", { try testSampleUniqueness() }),
        ("transparante en gegronde personaprompt", { try testLayeredPersonaPromptIsTransparentAndGrounded() }),
        ("contexttrim behoudt volledige beurten", { try testContextTrimmingPreservesWholeTurns() }),
        ("Codable round-trip", { try testCodableRoundTrip() }),
        ("navigatie behoudt en isoleert gesprekken", testNavigationRetainsAndIsolatesConversations)
    ]

    static func main() async {
        var failures: [String] = []

        for (name, test) in tests {
            do {
                try await test()
                print("✓ \(name)")
            } catch {
                failures.append("\(name): \(error)")
                print("✗ \(name): \(error)")
            }
        }

        if failures.isEmpty {
            print("Alle \(tests.count) tests zijn geslaagd.")
            return
        }

        fputs("\n\(failures.count) test(s) mislukt.\n", stderr)
        exit(EXIT_FAILURE)
    }
}
