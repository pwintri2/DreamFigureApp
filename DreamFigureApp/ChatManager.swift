import Foundation
import SwiftUI

class ChatManager: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var dreamFigures: [DreamFigure] = []
    @Published var currentName: String = ""
    @Published var currentDescription: String = ""
    @Published var currentChatMessage: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var apiConfig: APIConfig = APIConfig()
    @Published var constellationNodes: [ConstellationNode] = []
    @Published var figureConversations: [FigureConversation] = []
    @Published var selectedFigureId: UUID?
    
    private let apiService = APIService.shared
    
    init() {
        loadConfig()
        let systemMessage = ChatMessage(
            role: .system,
            content: "You are a wise dream interpreter. Analyze dream figures, their energy, and family constellation connections. Respond with empathy and deep insight."
        )
        messages.append(systemMessage)
    }
    
    private func loadConfig() {
        if let data = UserDefaults.standard.data(forKey: "apiConfig"),
           let config = try? JSONDecoder().decode(APIConfig.self, from: data) {
            apiConfig = config
        }
    }
    
    func saveConfig() {
        if let data = try? JSONEncoder().encode(apiConfig) {
            UserDefaults.standard.set(data, forKey: "apiConfig")
        }
    }
    
    // MARK: - Figure Conversation Methods
    
    func startConversation(with figureId: UUID) {
        selectedFigureId = figureId
        if let index = figureConversations.firstIndex(where: { $0.figureId == figureId }) {
            figureConversations[index].isActive = true
        } else {
            var newConversation = FigureConversation(figureId: figureId)
            newConversation.isActive = true
            newConversation.messages.append(ChatMessage(
                role: .system,
                content: "You are now chatting with a dream figure. Respond as this figure would, embodying its energy and personality. Be wise, insightful, and help the user understand their dream."
            ))
            figureConversations.append(newConversation)
        }
    }
    
    func endConversation() {
        selectedFigureId = nil
        if let index = figureConversations.firstIndex(where: { $0.isActive }) {
            figureConversations[index].isActive = false
        }
    }
    
    func sendFigureMessage() {
        guard let figureId = selectedFigureId, !currentChatMessage.isEmpty else {
            errorMessage = "Please select a figure and enter a message"
            return
        }
        
        guard let conversationIndex = figureConversations.firstIndex(where: { $0.figureId == figureId && $0.isActive }) else {
            errorMessage = "No active conversation found"
            return
        }
        
        let userMessage = ChatMessage(role: .user, content: currentChatMessage)
        figureConversations[conversationIndex].messages.append(userMessage)
        currentChatMessage = ""
        
        sendFigureMessageToAI(conversationIndex: conversationIndex)
    }
    
    func sendFigureMessageToAI(conversationIndex: Int) {
        isLoading = true
        errorMessage = nil
        
        let conversation = figureConversations[conversationIndex]
        let figure = dreamFigures.first(where: { $0.id == conversation.figureId })
        
        var figureMessages = conversation.messages
        
        // Add context about the figure
        if let figure = figure {
            let contextMessage = ChatMessage(
                role: .system,
                content: "You are chatting as a dream figure named '\(figure.name)'. Description: '\(figure.description)'. Energy: '\(figure.emotionalTone)'. Respond in character as this figure."
            )
            figureMessages.insert(contextMessage, at: 0)
        }
        
        apiService.sendMessage(apiConfig: apiConfig, messages: figureMessages) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let response):
                    let assistantMessage = ChatMessage(role: .assistant, content: response)
                    self?.figureConversations[conversationIndex].messages.append(assistantMessage)
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    func getActiveConversation() -> FigureConversation? {
        return figureConversations.first { $0.isActive }
    }
    
    func getConversation(for figureId: UUID) -> FigureConversation? {
        return figureConversations.first { $0.figureId == figureId }
    }
    
    func addDreamFigure() {
        guard !currentName.isEmpty, !currentDescription.isEmpty else {
            errorMessage = "Please enter both name and description"
            return
        }
        
        let figure = DreamFigure(name: currentName, description: currentDescription)
        dreamFigures.append(figure)
        constellationNodes.append(ConstellationNode(figure: figure))
        
        let userMessage = ChatMessage(
            role: .user,
            content: "I dreamed of a figure named: \n\nName: \(currentName)\n\nDescription: \(currentDescription)\n\nPlease interpret this dream figure's energy and its family constellation meaning."
        )
        messages.append(userMessage)
        currentName = ""
        currentDescription = ""
        sendToAI()
    }
    
    func sendToAI() {
        isLoading = true
        errorMessage = nil
        
        apiService.sendMessage(apiConfig: apiConfig, messages: messages) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let response):
                    let assistantMessage = ChatMessage(role: .assistant, content: response)
                    self?.messages.append(assistantMessage)
                case .failure(let error):
                    self?.errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    func resetChat() {
        messages.removeAll()
        dreamFigures.removeAll()
        constellationNodes.removeAll()
        figureConversations.removeAll()
        selectedFigureId = nil
        currentName = ""
        currentDescription = ""
        currentChatMessage = ""
        let systemMessage = ChatMessage(
            role: .system,
            content: "You are a wise dream interpreter. Analyze dream figures, their energy, and family constellation connections. Respond with empathy and deep insight."
        )
        messages.append(systemMessage)
    }
    
    func saveChat() {
        let chatData = messages.map { message -> [String: Any] in
            return [
                "role": message.role.rawValue,
                "content": message.content,
                "timestamp": message.timestamp.timeIntervalSince1970
            ]
        }
        
        let figuresData = dreamFigures.map { figure -> [String: Any] in
            return [
                "name": figure.name,
                "description": figure.description,
                "energyLevel": figure.energyLevel,
                "emotionalTone": figure.emotionalTone
            ]
        }
        
        let conversationsData = figureConversations.map { conv -> [String: Any] in
            return [
                "figureId": conv.figureId.uuidString,
                "messages": conv.messages.map { msg -> [String: Any] in
                    return [
                        "role": msg.role.rawValue,
                        "content": msg.content,
                        "timestamp": msg.timestamp.timeIntervalSince1970
                    ]
                }
            ]
        }
        
        let saveData: [String: Any] = [
            "messages": chatData,
            "dreamFigures": figuresData,
            "conversations": conversationsData,
            "savedAt": Date().timeIntervalSince1970
        ]
        
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: saveData, options: [.prettyPrinted])
            if let documentsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyyMMdd_HHmmss"
                let dateString = formatter.string(from: Date())
                let fileURL = documentsDir.appendingPathComponent("dream_figure_chat_\(dateString).json")
                try jsonData.write(to: fileURL)
                print("Chat saved to: \(fileURL.path)")
            }
        } catch {
            errorMessage = "Failed to save chat: \(error.localizedDescription)"
        }
    }
}
