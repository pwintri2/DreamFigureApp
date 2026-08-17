import Foundation
import SwiftUI

// MARK: - Dream Figure Model
struct DreamFigure: Identifiable {
    let id: UUID
    var name: String
    var description: String
    var createdAt: Date
    var energyLevel: Double
    var emotionalTone: String
    var constellationPosition: CGPoint
    var constellationColor: Color
    
    init(name: String, description: String) {
        self.id = UUID()
        self.name = name
        self.description = description
        self.createdAt = Date()
        self.energyLevel = Double.random(in: 0.3...1.0)
        self.emotionalTone = Self.generateEmotionalTone()
        self.constellationPosition = CGPoint(
            x: Double.random(in: 0.2...0.8),
            y: Double.random(in: 0.2...0.8)
        )
        self.constellationColor = Self.generateConstellationColor()
    }
    
    private static func generateEmotionalTone() -> String {
        let tones = ["Joyful", "Peaceful", "Mysterious", "Powerful", "Fearful", "Loving", "Wise", "Playful", "Sad", "Angry", "Calm", "Energetic"]
        return tones.randomElement() ?? "Neutral"
    }
    
    private static func generateConstellationColor() -> Color {
        let colors: [Color] = [.blue, .purple, .green, .orange, .pink, .teal, .indigo]
        return colors.randomElement() ?? .white
    }
}

// MARK: - Chat Message Model
enum MessageRole: String, Codable {
    case user
    case assistant
    case system
}

struct ChatMessage: Identifiable, Codable {
    let id: UUID
    let role: MessageRole
    let content: String
    let timestamp: Date
    
    init(role: MessageRole, content: String) {
        self.id = UUID()
        self.role = role
        self.content = content
        self.timestamp = Date()
    }
}

// MARK: - API Configuration
struct APIConfig: Codable {
    var grokAPIKey: String
    var deepSeekAPIKey: String
    var preferredModel: String
    
    init() {
        self.grokAPIKey = ""
        self.deepSeekAPIKey = ""
        self.preferredModel = "grok"
    }
}

// MARK: - Constellation Node
struct ConstellationNode: Identifiable {
    let id: UUID
    let figure: DreamFigure
    let radius: CGFloat
    let connections: [UUID]
    
    init(figure: DreamFigure, radius: CGFloat = 30) {
        self.id = UUID()
        self.figure = figure
        self.radius = radius
        self.connections = []
    }
}

// MARK: - Figure Conversation
struct FigureConversation: Identifiable {
    let id: UUID
    let figureId: UUID
    var messages: [ChatMessage]
    var isActive: Bool
    
    init(figureId: UUID) {
        self.id = UUID()
        self.figureId = figureId
        self.messages = []
        self.isActive = false
    }
}
