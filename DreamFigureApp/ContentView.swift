import SwiftUI

struct ContentView: View {
    @EnvironmentObject var chatManager: ChatManager
    @State private var showSettings: Bool = false
    @State private var showConstellation: Bool = true
    
    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack {
                    Text("Dream Figure Interpreter")
                        .font(.title.bold())
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    if chatManager.selectedFigureId != nil {
                        Button(action: chatManager.endConversation) {
                            Label("End Chat", systemImage: "xmark.circle")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding()
                .background(Color.primary.opacity(0.05))
                
                ScrollView {
                    VStack(spacing: 12) {
                        if chatManager.selectedFigureId != nil {
                            if let conversation = chatManager.getActiveConversation() {
                                ForEach(conversation.messages.filter { $0.role != .system }) { message in
                                    FigureMessageView(message: message, isUser: message.role == .user)
                                        .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
                                        .padding(.horizontal)
                                }
                            }
                        } else {
                            ForEach(chatManager.messages.filter { $0.role != .system }) { message in
                                MessageView(message: message)
                                    .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
                                    .padding(.horizontal)
                            }
                        }
                        
                        if chatManager.isLoading {
                            ProgressView()
                                .padding()
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.vertical)
                }
                .flexibleFrame(minHeight: 0)
                
                VStack(spacing: 12) {
                    if chatManager.selectedFigureId != nil {
                        if let figure = chatManager.dreamFigures.first(where: { $0.id == chatManager.selectedFigureId }) {
                            Text("Chatting with: **\(figure.name)**")
                                .font(.headline)
                                .padding(.horizontal)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        
                        TextField("Message to figure...", text: $chatManager.currentChatMessage)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .padding(.horizontal)
                        
                        HStack(spacing: 12) {
                            Button(action: chatManager.sendFigureMessage) {
                                Label("Send", systemImage: "paperplane")
                            }
                            .disabled(chatManager.isLoading || chatManager.currentChatMessage.isEmpty)
                            
                            Button(action: chatManager.endConversation) {
                                Label("End Chat", systemImage: "xmark")
                            }
                            .disabled(chatManager.isLoading)
                            
                            Spacer()
                        }
                        .padding(.horizontal)
                    } else {
                        TextField("Figure Name", text: $chatManager.currentName)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .padding(.horizontal)
                        
                        TextField("Description", text: $chatManager.currentDescription)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .padding(.horizontal)
                        
                        if let error = chatManager.errorMessage {
                            Text(error)
                                .foregroundColor(.red)
                                .font(.caption)
                                .padding(.horizontal)
                        }
                        
                        HStack(spacing: 12) {
                            Button(action: chatManager.addDreamFigure) {
                                Label("Add Figure", systemImage: "person.crop.circle.badge.plus")
                            }
                            .disabled(chatManager.isLoading || (chatManager.currentName.isEmpty || chatManager.currentDescription.isEmpty))
                            
                            Button(action: chatManager.sendToAI) {
                                Label("Send", systemImage: "paperplane")
                            }
                            .disabled(chatManager.isLoading || chatManager.messages.filter { $0.role == .user }.isEmpty)
                            
                            Button(action: chatManager.resetChat) {
                                Label("Reset", systemImage: "arrow.clockwise")
                            }
                            .disabled(chatManager.isLoading)
                            
                            Button(action: chatManager.saveChat) {
                                Label("Save", systemImage: "tray.and.arrow.down")
                            }
                            .disabled(chatManager.messages.count <= 1 && chatManager.figureConversations.isEmpty)
                            
                            Button(action: { showSettings.toggle() }) {
                                Label("Settings", systemImage: "gearshape")
                            }
                            
                            Button(action: { showConstellation.toggle() }) {
                                Label("Toggle View", systemImage: showConstellation ? "eye" : "eye.slash")
                            }
                        }
                        .padding(.horizontal)
                    }
                    
                    if let error = chatManager.errorMessage, chatManager.selectedFigureId != nil {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                            .padding(.horizontal)
                    }
                }
                .padding(.vertical)
                .buttonStyle(.bordered)
            }
            .frame(minWidth: 400, maxWidth: .infinity)
            
            if showConstellation {
                Divider()
                
                VStack(spacing: 0) {
                    Text("Dream Constellation")
                        .font(.headline)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.05))
                    
                    ConstellationView()
                        .environmentObject(chatManager)
                        .flexibleFrame(minHeight: 0)
                    
                    if !chatManager.dreamFigures.isEmpty {
                        Divider()
                        
                        ScrollView {
                            VStack(spacing: 8) {
                                ForEach(chatManager.dreamFigures) { figure in
                                    FigureRow(
                                        figure: figure,
                                        hasConversation: chatManager.getConversation(for: figure.id) != nil,
                                        isSelected: chatManager.selectedFigureId == figure.id,
                                        onChatTap: {
                                            chatManager.startConversation(with: figure.id)
                                        }
                                    )
                                    .padding(.horizontal)
                                    .padding(.vertical, 4)
                                }
                            }
                            .padding(.vertical)
                        }
                        .frame(height: 200)
                    }
                }
                .frame(width: 350)
            }
        }
        .frame(minWidth: 800, minHeight: 600)
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(chatManager)
        }
    }
}

struct MessageView: View {
    let message: ChatMessage
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(message.role == .user ? "You" : "Dream Guide")
                .font(.caption.bold())
                .foregroundColor(.secondary)
            
            Text(message.content)
                .font(.body)
                .padding(10)
                .background(message.role == .user ? Color.blue.opacity(0.2) : Color.green.opacity(0.2))
                .cornerRadius(8)
        }
    }
}

struct FigureMessageView: View {
    let message: ChatMessage
    let isUser: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(isUser ? "You" : "Dream Figure")
                .font(.caption.bold())
                .foregroundColor(.secondary)
            
            Text(message.content)
                .font(.body)
                .padding(10)
                .background(isUser ? Color.blue.opacity(0.2) : Color.purple.opacity(0.2))
                .cornerRadius(8)
        }
    }
}

struct FigureRow: View {
    let figure: DreamFigure
    let hasConversation: Bool
    let isSelected: Bool
    let onChatTap: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(figure.constellationColor)
                .frame(width: 20, height: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(figure.name)
                    .font(.subheadline.bold())
                HStack(spacing: 8) {
                    Text(figure.emotionalTone)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    if hasConversation {
                        Image(systemName: "bubble.left")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Button(action: onChatTap) {
                    Text("Chat")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(isSelected ? Color.blue : Color.gray.opacity(0.2))
                        .foregroundColor(isSelected ? .white : .primary)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
                
                Text(String(format: "%.0f%%", figure.energyLevel * 100))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(8)
        .background(isSelected ? Color.blue.opacity(0.1) : Color.primary.opacity(0.05))
        .cornerRadius(6)
    }
}

struct ConstellationView: View {
    @EnvironmentObject var chatManager: ChatManager
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(
                    gradient: Gradient(colors: [Color.blue.opacity(0.1), Color.purple.opacity(0.1)]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                
                Path { path in
                    let size = geometry.size
                    let spacing: CGFloat = 40
                    
                    for x in stride(from: 0, through: Int(size.width), by: Int(spacing)) {
                        path.move(to: CGPoint(x: CGFloat(x), y: 0))
                        path.addLine(to: CGPoint(x: CGFloat(x), y: size.height))
                    }
                    
                    for y in stride(from: 0, through: Int(size.height), by: Int(spacing)) {
                        path.move(to: CGPoint(x: 0, y: CGFloat(y)))
                        path.addLine(to: CGPoint(x: size.width, y: CGFloat(y)))
                    }
                }
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                
                ForEach(chatManager.constellationNodes) { node in
                    let position = CGPoint(
                        x: node.figure.constellationPosition.x * geometry.size.width,
                        y: node.figure.constellationPosition.y * geometry.size.height
                    )
                    
                    let isSelected = chatManager.selectedFigureId == node.figure.id
                    
                    Circle()
                        .fill(node.figure.constellationColor)
                        .frame(width: node.radius * 2, height: node.radius * 2)
                        .position(position)
                        .shadow(color: node.figure.constellationColor.opacity(0.5), radius: 10)
                        .overlay(
                            Circle()
                                .stroke(isSelected ? Color.yellow : Color.clear, lineWidth: 3)
                                .frame(width: node.radius * 2 + 10, height: node.radius * 2 + 10)
                                .position(position)
                        )
                    
                    Text(String(node.figure.name.prefix(3)))
                        .font(.caption.bold())
                        .foregroundColor(.white)
                        .position(position)
                }
                
                if chatManager.constellationNodes.count > 1 {
                    Path { path in
                        for i in 0..<chatManager.constellationNodes.count {
                            for j in i+1..<chatManager.constellationNodes.count {
                                let node1 = chatManager.constellationNodes[i]
                                let node2 = chatManager.constellationNodes[j]
                                
                                let pos1 = CGPoint(
                                    x: node1.figure.constellationPosition.x * geometry.size.width,
                                    y: node1.figure.constellationPosition.y * geometry.size.height
                                )
                                
                                let pos2 = CGPoint(
                                    x: node2.figure.constellationPosition.x * geometry.size.width,
                                    y: node2.figure.constellationPosition.y * geometry.size.height
                                )
                                
                                path.move(to: pos1)
                                path.addLine(to: pos2)
                            }
                        }
                    }
                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
                }
            }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var chatManager: ChatManager
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        VStack(spacing: 20) {
            Text("API Settings")
                .font(.title.bold())
                .padding()
            
            Form {
                Section(header: Text("Grok API")) {
                    TextField("Grok API Key", text: $chatManager.apiConfig.grokAPIKey)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                }
                
                Section(header: Text("DeepSeek API")) {
                    TextField("DeepSeek API Key", text: $chatManager.apiConfig.deepSeekAPIKey)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                }
                
                Section(header: Text("Preferred Model")) {
                    Picker("Model", selection: $chatManager.apiConfig.preferredModel) {
                        Text("Grok").tag("grok")
                        Text("DeepSeek").tag("deepseek")
                    }
                    .pickerStyle(.segmented)
                }
            }
            .padding()
            
            HStack(spacing: 20) {
                Button("Cancel") {
                    dismiss()
                }
                
                Button("Save") {
                    chatManager.saveConfig()
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .frame(minWidth: 400, minHeight: 300)
    }
}

struct FlexibleFrame: ViewModifier {
    let minHeight: CGFloat?
    
    func body(content: Content) -> some View {
        content
            .frame(minHeight: minHeight)
            .layoutPriority(1)
    }
}

extension View {
    func flexibleFrame(minHeight: CGFloat? = nil) -> some View {
        self.modifier(FlexibleFrame(minHeight: minHeight))
    }
}
