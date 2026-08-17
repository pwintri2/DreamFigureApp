# Dream Figure App

A macOS SwiftUI application for interpreting dream figures through AI-powered energy analysis and family constellation visualization.

## Features

- **Dream Figure Chat Interface**: Enter the name and description of dream figures
- **AI Interpretation**: Consults Grok or DeepSeek AI to analyze the energy and meaning behind dream figures
- **Family Constellation Visualization**: Visual representation of dream figures in a constellation-style layout
- **Standard Controls**: All standard buttons plus reset, save chat, and toggle constellation view
- **API Key Management**: Save and switch between Grok and DeepSeek API keys

## Requirements

- macOS 12.0 or later
- Xcode command-line tools (for building)
- Grok API key or DeepSeek API key (for AI functionality)

## Installation

### Option 1: Open in Xcode

1. Navigate to the `DreamFigureApp` directory
2. Create a new Xcode project for macOS
3. Add all files from `DreamFigureApp/` directory to the project
4. Set the main target to use SwiftUI
5. Build and run

### Option 2: Build from Command Line

Run the build script:

```bash
chmod +x build.sh
./build.sh
open Build/DreamFigureApp.app
```

## Usage

1. **Settings**: Click the Settings button to enter your Grok and/or DeepSeek API keys
2. **Add Dream Figure**: Enter the name and description of a figure from your dream, then click "Add Figure"
3. **AI Interpretation**: The app will send your dream figure to the AI for interpretation
4. **Constellation View**: See your dream figures visualized as a family constellation
5. **Save Chat**: Save your conversation and dream figures to a JSON file in your Documents directory
6. **Reset**: Clear the current chat and start fresh

## Project Structure

```
DreamFigureApp/
├── DreamFigureApp.swift      # Main app entry point
├── ContentView.swift         # Main UI with chat and constellation
├── Models.swift              # Data models (DreamFigure, ChatMessage, etc.)
├── ChatManager.swift         # State management for chat and figures
├── APIService.swift          # Network service for Grok and DeepSeek APIs
```

## API Configuration

The app stores API keys in UserDefaults. You can configure:
- Grok API Key
- DeepSeek API Key
- Preferred Model (Grok or DeepSeek)

## Constellation Visualization

The app automatically:
- Assigns random positions to dream figures
- Generates energy levels (0-100%)
- Assigns emotional tones
- Colors figures based on energy
- Connects all figures with subtle lines

## Technical Notes

- Uses SwiftUI for the UI
- Uses URLSession for HTTP requests
- Supports both Grok and DeepSeek chat APIs
- Persists API keys between sessions
- Saves chat history to Documents directory

## Troubleshooting

If the app doesn't build:
1. Make sure Xcode command-line tools are installed
2. Run `xcode-select --install` if needed
3. Ensure you're on macOS 12.0 or later

If AI responses don't work:
1. Check your API keys in Settings
2. Ensure you have an active internet connection
3. Verify the API endpoints are still valid

## License

This app is provided as-is for personal use.
