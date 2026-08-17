import SwiftUI

#if os(macOS)
import AppKit
#endif

struct ContentView: View {
    @StateObject var manager: ChatManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var figurePendingDeletion: DreamFigure?

    @MainActor
    init() {
        _manager = StateObject(wrappedValue: ChatManager())
    }

    @MainActor
    init(manager: ChatManager) {
        _manager = StateObject(wrappedValue: manager)
    }

    var body: some View {
        ZStack {
            DeepSpaceBackdrop()

            Group {
                if let figure = manager.selectedFigure {
                    FigureChatView(manager: manager, figure: figure)
                        .transition(destinationTransition(edge: .trailing))
                } else {
                    ConstellationBrowser(
                        manager: manager,
                        onDelete: { figurePendingDeletion = $0 }
                    )
                    .transition(destinationTransition(edge: .leading))
                }
            }
        }
        .frame(minWidth: 820, idealWidth: 1180, minHeight: 620, idealHeight: 780)
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.28),
            value: manager.selectedFigureID
        )
        .sheet(isPresented: $manager.isShowingSettings) {
            SettingsSheet(manager: manager)
        }
        .sheet(isPresented: $manager.isShowingAddFigure) {
            AddFigureSheet(manager: manager)
        }
        .alert(
            "Droomfiguur verwijderen?",
            isPresented: deletionIsPresented,
            presenting: figurePendingDeletion
        ) { figure in
            Button("Verwijder \(figure.name)", role: .destructive) {
                manager.deleteFigure(figure)
                figurePendingDeletion = nil
            }
            Button("Annuleer", role: .cancel) {
                figurePendingDeletion = nil
            }
        } message: { figure in
            Text("De figuur en de bijbehorende conversatie worden van dit apparaat verwijderd.")
        }
        .tint(.accentColor)
    }

    private var deletionIsPresented: Binding<Bool> {
        Binding(
            get: { figurePendingDeletion != nil },
            set: { isPresented in
                if !isPresented { figurePendingDeletion = nil }
            }
        )
    }

    private func destinationTransition(edge: Edge) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: edge).combined(with: .opacity),
            removal: .opacity
        )
    }
}

// MARK: - Constellations

private struct ConstellationBrowser: View {
    @ObservedObject var manager: ChatManager
    let onDelete: (DreamFigure) -> Void

    var body: some View {
        VStack(spacing: 18) {
            browserHeader

            GeometryReader { proxy in
                if proxy.size.width >= 930 {
                    HStack(spacing: 18) {
                        constellationPanel
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        figureLibrary
                            .frame(width: min(360, proxy.size.width * 0.34))
                    }
                } else {
                    VStack(spacing: 14) {
                        constellationPanel
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        compactFigureStrip
                            .frame(height: 150)
                    }
                }
            }
        }
        .padding(22)
    }

    private var browserHeader: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(0.16))
                    .frame(width: 46, height: 46)
                Image(systemName: "sparkles")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text("Dream Figure")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                Text("Een constellatie van stemmen uit je droomwereld")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 16)

            if !manager.hasConfiguredProvider {
                Button {
                    manager.isShowingSettings = true
                } label: {
                    Label("Verbind een model", systemImage: "key")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityHint("Opent instellingen voor je API-sleutel")
            }

            Button {
                manager.isShowingAddFigure = true
            } label: {
                Label("Nieuwe figuur", systemImage: "plus")
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Voegt een droomfiguur toe aan de constellatie")

            Button {
                manager.isShowingSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.bordered)
            .help("Instellingen")
            .accessibilityLabel("Instellingen")
        }
    }

    private var constellationPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Jouw constellatie")
                        .font(.headline)
                    Text("Kies een lichtpunt om de ontmoeting te openen.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(manager.dreamFigures.count) \(manager.dreamFigures.count == 1 ? "figuur" : "figuren")")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.dfSecondaryFill, in: Capsule())
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)

            ConstellationMap(
                figures: manager.dreamFigures,
                onOpen: manager.openChat(with:)
            )
            .padding(10)
        }
        .glassPanel(cornerRadius: 22)
    }

    private var figureLibrary: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Droomfiguren")
                        .font(.headline)
                    Text("Elke stem onthoudt haar eigen gesprek.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 4)

            if manager.dreamFigures.isEmpty {
                emptyLibrary
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(manager.dreamFigures) { figure in
                            FigureLibraryRow(
                                figure: figure,
                                hasConversation: manager.conversations[figure.id] != nil,
                                onOpen: { manager.openChat(with: figure) },
                                onDelete: { onDelete(figure) }
                            )
                        }
                    }
                    .padding(.horizontal, 3)
                    .padding(.vertical, 2)
                }
            }

            Button {
                manager.isShowingAddFigure = true
            } label: {
                Label("Maak een nieuwe droomfiguur", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .padding(16)
        .glassPanel(cornerRadius: 22)
    }

    private var compactFigureStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(manager.dreamFigures) { figure in
                    Button {
                        manager.openChat(with: figure)
                    } label: {
                        HStack(spacing: 10) {
                            FigureGlyph(figure: figure, size: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(figure.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(figure.archetype)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Image(systemName: "arrow.right")
                                .foregroundStyle(.secondary)
                        }
                        .padding(12)
                        .frame(minWidth: 210, alignment: .leading)
                        .glassPanel(cornerRadius: 16)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Verwijder", role: .destructive) { onDelete(figure) }
                    }
                }
            }
            .padding(3)
        }
        .accessibilityLabel("Droomfiguren")
    }

    private var emptyLibrary: some View {
        VStack(spacing: 10) {
            Image(systemName: "moon.stars")
                .font(.system(size: 30))
                .foregroundStyle(Color.accentColor)
            Text("Nog geen droomfiguren")
                .font(.headline)
            Text("Maak een eerste figuur en geef de constellatie een stem.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

private struct ConstellationMap: View {
    let figures: [DreamFigure]
    let onOpen: (DreamFigure) -> Void

    var body: some View {
        GeometryReader { proxy in
            let points = constellationPoints(count: figures.count, in: proxy.size)

            ZStack {
                ConstellationLines(points: points, hues: figures.map(\.accentHue))

                if figures.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "sparkle")
                            .font(.system(size: 28))
                            .foregroundStyle(.secondary)
                        Text("Hier ontstaat je constellatie")
                            .font(.headline)
                        Text("Voeg een droomfiguur toe om te beginnen.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                ForEach(Array(figures.enumerated()), id: \.element.id) { index, figure in
                    Button {
                        onOpen(figure)
                    } label: {
                        ConstellationNodeView(figure: figure)
                    }
                    .buttonStyle(.plain)
                    .position(points[index])
                    .accessibilityLabel("Open chat met \(figure.name)")
                    .accessibilityHint("Archetype: \(figure.archetype)")
                }
            }
        }
        .frame(minHeight: 330)
    }

    private func constellationPoints(count: Int, in size: CGSize) -> [CGPoint] {
        guard count > 0 else { return [] }
        if count == 1 { return [CGPoint(x: size.width / 2, y: size.height / 2)] }

        let safeWidth = max(0, size.width - 170)
        let safeHeight = max(0, size.height - 125)
        let radiusX = safeWidth * 0.45
        let radiusY = safeHeight * 0.43

        return (0..<count).map { index in
            let angle = (Double(index) / Double(count)) * Double.pi * 2 - Double.pi / 2
            let stagger: CGFloat = index.isMultiple(of: 2) ? 0.86 : 1.0
            return CGPoint(
                x: size.width / 2 + CGFloat(cos(angle)) * radiusX * stagger,
                y: size.height / 2 + CGFloat(sin(angle)) * radiusY * stagger
            )
        }
    }
}

private struct ConstellationLines: View {
    let points: [CGPoint]
    let hues: [Double]

    var body: some View {
        Canvas { context, size in
            for index in 0..<42 {
                let x = pseudoRandom(index * 17 + 5) * size.width
                let y = pseudoRandom(index * 29 + 11) * size.height
                let radius = 0.6 + pseudoRandom(index * 13) * 1.25
                let rect = CGRect(x: x, y: y, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(.secondary.opacity(0.18)))
            }

            guard points.count > 1 else { return }
            for index in points.indices {
                let next = (index + 1) % points.count
                var path = Path()
                path.move(to: points[index])
                path.addLine(to: points[next])
                let hue = hues.indices.contains(index) ? hues[index] : 0.68
                context.stroke(
                    path,
                    with: .color(Color(hue: hue, saturation: 0.58, brightness: 0.88).opacity(0.26)),
                    lineWidth: 1
                )
            }

            if points.count > 3 {
                for index in stride(from: 0, to: points.count, by: 2) {
                    let opposite = (index + 2) % points.count
                    var path = Path()
                    path.move(to: points[index])
                    path.addLine(to: points[opposite])
                    context.stroke(path, with: .color(.secondary.opacity(0.10)), lineWidth: 0.75)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func pseudoRandom(_ seed: Int) -> CGFloat {
        let value = sin(Double(seed) * 12.9898) * 43_758.5453
        return CGFloat(value - floor(value))
    }
}

private struct ConstellationNodeView: View {
    let figure: DreamFigure
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isGlowing = false

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                Circle()
                    .fill(figureColor.opacity(0.12))
                    .frame(width: 70, height: 70)
                    .scaleEffect(isGlowing && !reduceMotion ? 1.14 : 0.94)
                    .opacity(isGlowing && !reduceMotion ? 0.25 : 0.68)

                FigureGlyph(figure: figure, size: 50)
            }

            VStack(spacing: 1) {
                Text(figure.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(figure.archetype)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .contentShape(Rectangle())
        .onAppear { updateGlow() }
        .onChange(of: reduceMotion) { _ in updateGlow() }
    }

    private var figureColor: Color {
        Color(hue: figure.accentHue, saturation: 0.62, brightness: 0.94)
    }

    private func updateGlow() {
        guard !reduceMotion else {
            isGlowing = false
            return
        }
        isGlowing = false
        withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
            isGlowing = true
        }
    }
}

private struct FigureLibraryRow: View {
    let figure: DreamFigure
    let hasConversation: Bool
    let onOpen: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    FigureGlyph(figure: figure, size: 38)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(figure.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            if hasConversation {
                                Circle()
                                    .fill(Color.accentColor)
                                    .frame(width: 5, height: 5)
                                    .accessibilityLabel("Heeft een bewaard gesprek")
                            }
                        }
                        Text(figure.archetype)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        if !figure.symbols.isEmpty {
                            Text(figure.symbols.prefix(3).joined(separator: "  ·  "))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)

                    Image(systemName: "arrow.up.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open chat met \(figure.name)")

            Menu {
                Button("Open gesprek", action: onOpen)
                Divider()
                Button("Verwijder figuur", role: .destructive, action: onDelete)
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 20, height: 28)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .accessibilityLabel("Meer opties voor \(figure.name)")
        }
        .padding(11)
        .background(Color.dfSecondaryFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.dfSeparator.opacity(0.55), lineWidth: 0.7)
        }
    }
}

// MARK: - Figure chat

private struct FigureChatView: View {
    @ObservedObject var manager: ChatManager
    let figure: DreamFigure
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft = ""
    @State private var confirmClear = false
    @FocusState private var composerIsFocused: Bool

    private let bottomAnchor = "transcript-bottom"

    var body: some View {
        VStack(spacing: 0) {
            chatHeader

            Divider()
                .opacity(0.6)

            transcript

            if let error = manager.errorMessage {
                ChatErrorBanner(
                    message: error,
                    onRetry: { Task { await manager.retryLastMessage() } },
                    onSettings: { manager.isShowingSettings = true }
                )
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            } else if !manager.hasConfiguredProvider {
                MissingProviderBanner {
                    manager.isShowingSettings = true
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            }

            composer
        }
        .padding(14)
        .alert("Gesprek wissen?", isPresented: $confirmClear) {
            Button("Wis gesprek", role: .destructive) {
                manager.clearActiveConversation()
            }
            Button("Annuleer", role: .cancel) { }
        } message: {
            Text("Alle berichten met \(figure.name) worden verwijderd. De droomfiguur blijft in je constellatie.")
        }
        .onAppear { composerIsFocused = true }
    }

    private var chatHeader: some View {
        HStack(spacing: 14) {
            Button {
                manager.returnToConstellations()
            } label: {
                Label("Constellaties", systemImage: "chevron.left")
                    .font(.callout.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.leftArrow, modifiers: [.command])
            .help("Terug naar constellaties (⌘←)")
            .accessibilityHint("Bewaart dit gesprek en keert terug naar de constellatie")

            Rectangle()
                .fill(Color.dfSeparator)
                .frame(width: 1, height: 36)

            ChannelAura(figure: figure, state: manager.channelState, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(figure.name)
                    .font(.headline)
                HStack(spacing: 6) {
                    Text(figure.archetype)
                    Text("·")
                    Text(manager.channelState.label)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            ChannelStatePill(state: manager.channelState)

            Button {
                confirmClear = true
            } label: {
                Image(systemName: "trash")
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.bordered)
            .disabled(manager.activeMessages.isEmpty)
            .help("Wis dit gesprek")
            .accessibilityLabel("Wis gesprek met \(figure.name)")

            Button {
                manager.isShowingSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.bordered)
            .help("Instellingen")
            .accessibilityLabel("Instellingen")
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 10)
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 16) {
                    FigureArrivalCard(figure: figure)

                    if manager.activeMessages.isEmpty {
                        StarterPrompts(
                            figure: figure,
                            isDisabled: isChannelBusy || !manager.hasConfiguredProvider,
                            onSelect: send
                        )
                    } else {
                        ForEach(manager.activeMessages) { message in
                            MessageBubble(message: message, figure: figure)
                        }

                        if manager.activeMessages.count < 3 && !isChannelBusy {
                            StarterPrompts(
                                figure: figure,
                                isDisabled: !manager.hasConfiguredProvider,
                                onSelect: send
                            )
                        }
                    }

                    if isChannelBusy {
                        ChannelingBubble(figure: figure, state: manager.channelState)
                            .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .leading)))
                    }

                    Color.clear
                        .frame(height: 1)
                        .id(bottomAnchor)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 22)
                .frame(maxWidth: 920)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.automatic)
            .onAppear {
                proxy.scrollTo(bottomAnchor, anchor: .bottom)
            }
            .onChange(of: manager.activeMessages.count) { _ in
                scrollToBottom(proxy)
            }
            .onChange(of: manager.channelState) { _ in
                scrollToBottom(proxy)
            }
        }
        .background(Color.dfWindowBackground.opacity(0.28))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.dfSeparator.opacity(0.45), lineWidth: 0.7)
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "waveform.path")
                    .foregroundStyle(figureColor)
                    .accessibilityHidden(true)
                Text("Spreek met \(figure.name)")
                    .font(.caption.weight(.semibold))
                Spacer()
                Text("⌘↩ versturen")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }

            HStack(alignment: .bottom, spacing: 10) {
                TextField("Beschrijf wat je zag, voelde of wilt vragen…", text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...5)
                    .font(.body)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color.dfTextBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.dfSeparator.opacity(0.65), lineWidth: 0.8)
                    }
                    .focused($composerIsFocused)
                    .disabled(isChannelBusy || !manager.hasConfiguredProvider)
                    .accessibilityLabel("Bericht aan \(figure.name)")
                    .accessibilityHint("Typ een bericht en gebruik Command Return om te versturen")

                Button {
                    send(draft)
                } label: {
                    if isChannelBusy {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 18, height: 18)
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 14, weight: .bold))
                            .frame(width: 18, height: 18)
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.return, modifiers: [.command])
                .disabled(trimmedDraft.isEmpty || isChannelBusy || !manager.hasConfiguredProvider)
                .help("Verstuur bericht")
                .accessibilityLabel(isChannelBusy ? manager.channelState.label : "Verstuur bericht")
            }
        }
        .padding(12)
        .glassPanel(cornerRadius: 16)
        .padding(.top, 10)
    }

    private var figureColor: Color {
        Color(hue: figure.accentHue, saturation: 0.62, brightness: 0.92)
    }

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isChannelBusy: Bool {
        switch manager.channelState {
        case .listening, .channeling, .speaking:
            return true
        case .idle, .failed:
            return false
        }
    }

    private func send(_ text: String) {
        let message = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty, !isChannelBusy, manager.hasConfiguredProvider else { return }
        draft = ""
        Task { await manager.send(message) }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        if reduceMotion {
            proxy.scrollTo(bottomAnchor, anchor: .bottom)
        } else {
            withAnimation(.easeOut(duration: 0.22)) {
                proxy.scrollTo(bottomAnchor, anchor: .bottom)
            }
        }
    }
}

private struct FigureArrivalCard: View {
    let figure: DreamFigure

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            FigureGlyph(figure: figure, size: 54)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Ontmoeting met \(figure.name)")
                        .font(.headline)
                    Spacer()
                    Text(figure.archetype.uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(0.7)
                        .foregroundStyle(.secondary)
                }

                Text(figure.description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if !figure.symbols.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(Array(figure.symbols.prefix(4)), id: \.self) { symbol in
                            Text(symbol)
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.dfSecondaryFill, in: Capsule())
                        }
                    }
                }

                Text("Een intuïtieve spiegel voor reflectie — niet een letterlijke of bovennatuurlijke waarheid.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(16)
        .glassPanel(cornerRadius: 18)
        .accessibilityElement(children: .combine)
    }
}

private struct StarterPrompts: View {
    let figure: DreamFigure
    let isDisabled: Bool
    let onSelect: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Open het gesprek")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 8)], spacing: 8) {
                ForEach(figure.starterPrompts, id: \.self) { prompt in
                    Button {
                        onSelect(prompt)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkle")
                                .foregroundStyle(figureColor)
                            Text(prompt)
                                .font(.callout)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                        .background(Color.dfSecondaryFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.dfSeparator.opacity(0.5), lineWidth: 0.7)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(isDisabled)
                    .accessibilityLabel("Vraag: \(prompt)")
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var figureColor: Color {
        Color(hue: figure.accentHue, saturation: 0.62, brightness: 0.92)
    }
}

private struct MessageBubble: View {
    let message: ChatMessage
    let figure: DreamFigure

    var body: some View {
        switch message.role {
        case .system:
            Text(message.content)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(Color.dfSecondaryFill, in: Capsule())
                .frame(maxWidth: .infinity)
                .textSelection(.enabled)

        case .user:
            HStack(alignment: .bottom, spacing: 10) {
                Spacer(minLength: 90)
                bubble(alignment: .trailing, color: Color.accentColor.opacity(0.18), name: "Jij")
            }

        case .assistant:
            HStack(alignment: .top, spacing: 10) {
                FigureGlyph(figure: figure, size: 30)
                    .padding(.top, 2)
                bubble(alignment: .leading, color: figureColor.opacity(0.12), name: figure.name)
                Spacer(minLength: 90)
            }
        }
    }

    private func bubble(alignment: HorizontalAlignment, color: Color, name: String) -> some View {
        VStack(alignment: alignment, spacing: 5) {
            HStack(spacing: 7) {
                if alignment == .trailing { Spacer(minLength: 0) }
                Text(name)
                    .font(.caption.weight(.semibold))
                Text(message.timestamp.formatted(date: .omitted, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                if alignment == .leading { Spacer(minLength: 0) }
            }

            Text(message.content)
                .font(.body)
                .lineSpacing(3)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(color, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(Color.dfSeparator.opacity(0.5), lineWidth: 0.7)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), \(message.timestamp.formatted(date: .omitted, time: .shortened)): \(message.content)")
    }

    private var figureColor: Color {
        Color(hue: figure.accentHue, saturation: 0.62, brightness: 0.92)
    }
}

private struct ChannelingBubble: View {
    let figure: DreamFigure
    let state: ChannelState

    var body: some View {
        HStack(alignment: .center, spacing: 11) {
            ChannelAura(figure: figure, state: state, size: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text(state.label)
                    .font(.caption.weight(.semibold))
                Text(channelDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            ProgressView()
                .controlSize(.small)
                .accessibilityHidden(true)
        }
        .padding(12)
        .frame(maxWidth: 520, alignment: .leading)
        .background(Color.dfSecondaryFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var channelDescription: String {
        switch state {
        case .listening:
            return "Je woorden zakken de droomruimte in."
        case .channeling:
            return "\(figure.name) zoekt naar beelden, symbolen en gevoel."
        case .speaking:
            return "De stem krijgt vorm."
        case .idle:
            return "De lijn is stil en open."
        case .failed:
            return "De verbinding werd onderbroken."
        }
    }
}

private struct ChatErrorBanner: View {
    let message: String
    let onRetry: () -> Void
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("De verbinding viel stil")
                    .font(.caption.weight(.semibold))
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            Button("Instellingen", action: onSettings)
                .buttonStyle(.borderless)
            Button("Opnieuw", action: onRetry)
                .buttonStyle(.bordered)
        }
        .padding(11)
        .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(Color.orange.opacity(0.28), lineWidth: 0.8)
        }
        .accessibilityElement(children: .contain)
    }
}

private struct MissingProviderBanner: View {
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "key")
                .foregroundStyle(Color.accentColor)
            Text("Voeg een API-sleutel toe om dit gesprek te openen.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Open instellingen", action: onSettings)
                .buttonStyle(.borderedProminent)
        }
        .padding(10)
        .background(Color.accentColor.opacity(0.09), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}

// MARK: - Shared figure visuals

private struct FigureGlyph: View {
    let figure: DreamFigure
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [figureColor.opacity(0.95), figureColor.opacity(0.30)],
                        center: .topLeading,
                        startRadius: 1,
                        endRadius: size * 0.72
                    )
                )
            Circle()
                .stroke(.white.opacity(0.30), lineWidth: 0.8)
                .padding(1)
            Text(monogram)
                .font(.system(size: size * 0.34, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
        }
        .frame(width: size, height: size)
        .shadow(color: figureColor.opacity(0.32), radius: size * 0.16)
        .accessibilityHidden(true)
    }

    private var figureColor: Color {
        Color(hue: figure.accentHue, saturation: 0.62, brightness: 0.92)
    }

    private var monogram: String {
        let words = figure.name.split(separator: " ")
        let letters = words.prefix(2).compactMap(\.first)
        return letters.isEmpty ? "✦" : String(letters).uppercased()
    }
}

private struct ChannelAura: View {
    let figure: DreamFigure
    let state: ChannelState
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathes = false

    var body: some View {
        ZStack {
            if isActive {
                Circle()
                    .stroke(figureColor.opacity(0.30), lineWidth: 1.5)
                    .frame(width: size, height: size)
                    .scaleEffect(breathes && !reduceMotion ? 1.34 : 1.02)
                    .opacity(breathes && !reduceMotion ? 0.04 : 0.65)
            }
            FigureGlyph(figure: figure, size: size * 0.78)
        }
        .frame(width: size, height: size)
        .onAppear { updateAnimation() }
        .onChange(of: state) { _ in updateAnimation() }
        .onChange(of: reduceMotion) { _ in updateAnimation() }
    }

    private var isActive: Bool {
        switch state {
        case .listening, .channeling, .speaking:
            return true
        case .idle, .failed:
            return false
        }
    }

    private var figureColor: Color {
        Color(hue: figure.accentHue, saturation: 0.62, brightness: 0.92)
    }

    private func updateAnimation() {
        guard isActive, !reduceMotion else {
            breathes = false
            return
        }
        breathes = false
        withAnimation(.easeInOut(duration: 1.25).repeatForever(autoreverses: true)) {
            breathes = true
        }
    }
}

private struct ChannelStatePill: View {
    let state: ChannelState

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(statusColor)
                .frame(width: 7, height: 7)
            Text(state.label)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(statusColor.opacity(0.11), in: Capsule())
        .overlay {
            Capsule().stroke(statusColor.opacity(0.24), lineWidth: 0.7)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Kanaalstatus: \(state.label)")
    }

    private var statusColor: Color {
        switch state {
        case .idle: return .secondary
        case .listening: return .blue
        case .channeling: return .purple
        case .speaking: return .green
        case .failed: return .orange
        }
    }
}

// MARK: - Settings

private struct SettingsSheet: View {
    @ObservedObject var manager: ChatManager
    @Environment(\.dismiss) private var dismiss
    @State private var provider: APIProvider
    @State private var grokModel: String
    @State private var deepSeekModel: String
    @State private var grokKey: String
    @State private var deepSeekKey: String

    init(manager: ChatManager) {
        self.manager = manager
        _provider = State(initialValue: manager.apiConfig.preferredProvider)
        _grokModel = State(initialValue: manager.apiConfig.grokModel)
        _deepSeekModel = State(initialValue: manager.apiConfig.deepSeekModel)
        _grokKey = State(initialValue: manager.apiKey(for: .grok))
        _deepSeekKey = State(initialValue: manager.apiKey(for: .deepSeek))
    }

    var body: some View {
        VStack(spacing: 0) {
            sheetHeader(
                title: "Verbinding",
                subtitle: "Kies het model dat de droomfiguren een stem geeft.",
                symbol: "point.3.connected.trianglepath.dotted"
            )

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Actieve provider")
                            .font(.headline)
                        Picker("Actieve provider", selection: $provider) {
                            ForEach(APIProvider.allCases) { option in
                                Text(option.displayName).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }

                    providerCard(
                        provider: .grok,
                        model: $grokModel,
                        apiKey: $grokKey
                    )

                    providerCard(
                        provider: .deepSeek,
                        model: $deepSeekModel,
                        apiKey: $deepSeekKey
                    )

                    Label(
                        "API-sleutels worden veilig in de macOS-sleutelhanger bewaard en niet in de gesprekshistorie.",
                        systemImage: "lock.shield"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(22)
            }

            Divider()

            HStack {
                Button("Annuleer") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Bewaar instellingen") { save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 570, height: 650)
        .background(Color.dfWindowBackground)
    }

    private func providerCard(
        provider cardProvider: APIProvider,
        model: Binding<String>,
        apiKey: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(cardProvider.displayName)
                        .font(.headline)
                    Text(cardProvider == provider ? "Actief" : "Beschikbaar")
                        .font(.caption)
                        .foregroundStyle(cardProvider == provider ? Color.accentColor : .secondary)
                }
                Spacer()
                if cardProvider == provider {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                        .accessibilityLabel("Actieve provider")
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Model")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                TextField(cardProvider.defaultModel, text: model)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Model voor \(cardProvider.displayName)")
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("API-sleutel")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                SecureField("Plak je sleutel", text: apiKey)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("API-sleutel voor \(cardProvider.displayName)")
            }
        }
        .padding(16)
        .background(Color.dfSecondaryFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    cardProvider == provider ? Color.accentColor.opacity(0.45) : Color.dfSeparator.opacity(0.55),
                    lineWidth: cardProvider == provider ? 1.2 : 0.7
                )
        }
    }

    private func save() {
        var config = manager.apiConfig
        config.preferredProvider = provider
        config.grokModel = grokModel.trimmingCharacters(in: .whitespacesAndNewlines)
        config.deepSeekModel = deepSeekModel.trimmingCharacters(in: .whitespacesAndNewlines)
        manager.saveSettings(
            config: config,
            grokKey: grokKey.trimmingCharacters(in: .whitespacesAndNewlines),
            deepSeekKey: deepSeekKey.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        dismiss()
    }
}

// MARK: - New figure

private struct AddFigureSheet: View {
    @ObservedObject var manager: ChatManager
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var figureDescription = ""
    @State private var archetype = ""
    @State private var symbols = ""
    @State private var voiceStyle = "warm, symbolisch en beknopt"
    @State private var emotionalTone = "kalm"
    @State private var energyLevel = 0.5

    var body: some View {
        VStack(spacing: 0) {
            sheetHeader(
                title: "Nieuwe droomfiguur",
                subtitle: "Geef een innerlijke stem een herkenbare vorm.",
                symbol: "sparkles.rectangle.stack"
            )

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    fieldGroup(title: "Naam", hint: "Bijvoorbeeld: De Nachtwachter") {
                        TextField("Naam van de figuur", text: $name)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel("Naam van de droomfiguur")
                    }

                    fieldGroup(title: "Archetype", hint: "De rol die de figuur in de droomwereld vervult") {
                        TextField("Bijvoorbeeld: Bewaker van drempels", text: $archetype)
                            .textFieldStyle(.roundedBorder)
                    }

                    fieldGroup(title: "Beschrijving", hint: "Wat kenmerkt de aanwezigheid van deze figuur?") {
                        TextEditor(text: $figureDescription)
                            .font(.body)
                            .scrollContentBackground(.hidden)
                            .padding(7)
                            .frame(minHeight: 82)
                            .background(Color.dfTextBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(Color.dfSeparator, lineWidth: 0.7)
                            }
                            .accessibilityLabel("Beschrijving van de droomfiguur")
                    }

                    fieldGroup(title: "Symbolen", hint: "Gescheiden door komma’s") {
                        TextField("maan, sleutel, rivier", text: $symbols)
                            .textFieldStyle(.roundedBorder)
                    }

                    HStack(alignment: .top, spacing: 14) {
                        fieldGroup(title: "Stem", hint: "Ritme, taal en stijl") {
                            TextField("warm, symbolisch en beknopt", text: $voiceStyle)
                                .textFieldStyle(.roundedBorder)
                        }
                        fieldGroup(title: "Emotionele toon", hint: "De gevoelskwaliteit") {
                            TextField("kalm", text: $emotionalTone)
                                .textFieldStyle(.roundedBorder)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Energie")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(energyLabel)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $energyLevel, in: 0...1, step: 0.05) {
                            Text("Energieniveau")
                        } minimumValueLabel: {
                            Image(systemName: "moon")
                        } maximumValueLabel: {
                            Image(systemName: "sun.max")
                        }
                    }
                    .padding(14)
                    .background(Color.dfSecondaryFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(22)
            }

            Divider()

            HStack {
                Button("Annuleer") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Voeg toe aan constellatie") { addFigure() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmed.isEmpty || archetype.trimmed.isEmpty || figureDescription.trimmed.isEmpty)
            }
            .padding(16)
        }
        .frame(width: 600, height: 720)
        .background(Color.dfWindowBackground)
    }

    @ViewBuilder
    private func fieldGroup<Content: View>(
        title: String,
        hint: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            content()
            Text(hint)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var energyLabel: String {
        switch energyLevel {
        case ..<0.34: return "stil"
        case ..<0.68: return "aanwezig"
        default: return "intens"
        }
    }

    private func addFigure() {
        let parsedSymbols = symbols
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        manager.addFigure(
            name: name.trimmed,
            description: figureDescription.trimmed,
            archetype: archetype.trimmed,
            symbols: parsedSymbols,
            voiceStyle: voiceStyle.trimmed,
            emotionalTone: emotionalTone.trimmed,
            energyLevel: energyLevel
        )
        dismiss()
    }
}

// MARK: - Background and styling

private struct DeepSpaceBackdrop: View {
    var body: some View {
        ZStack {
            Color.dfWindowBackground

            LinearGradient(
                colors: [
                    Color.indigo.opacity(0.13),
                    Color.dfWindowBackground.opacity(0.15),
                    Color.purple.opacity(0.07)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            GeometryReader { proxy in
                RadialGradient(
                    colors: [Color.blue.opacity(0.13), .clear],
                    center: .topTrailing,
                    startRadius: 0,
                    endRadius: max(proxy.size.width, proxy.size.height) * 0.68
                )
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

private func sheetHeader(title: String, subtitle: String, symbol: String) -> some View {
    HStack(spacing: 13) {
        Image(systemName: symbol)
            .font(.system(size: 21, weight: .semibold))
            .foregroundStyle(Color.accentColor)
            .frame(width: 38, height: 38)
            .background(Color.accentColor.opacity(0.12), in: Circle())
            .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.title3.weight(.semibold))
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        Spacer()
    }
    .padding(18)
}

private extension View {
    func glassPanel(cornerRadius: CGFloat) -> some View {
        background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.dfSeparator.opacity(0.65), lineWidth: 0.8)
            }
            .shadow(color: .black.opacity(0.08), radius: 18, y: 8)
    }
}

private extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private extension Color {
    #if os(macOS)
    static let dfWindowBackground = Color(nsColor: .windowBackgroundColor)
    static let dfTextBackground = Color(nsColor: .textBackgroundColor)
    static let dfSecondaryFill = Color(nsColor: .controlBackgroundColor)
    static let dfSeparator = Color(nsColor: .separatorColor)
    #else
    static let dfWindowBackground = Color(.systemBackground)
    static let dfTextBackground = Color(.secondarySystemBackground)
    static let dfSecondaryFill = Color(.secondarySystemBackground)
    static let dfSeparator = Color(.separator)
    #endif
}
