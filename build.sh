#!/bin/zsh

# Dream Figure App Build Script
# This script creates a macOS SwiftUI app from the source files

APP_NAME="DreamFigureApp"
SOURCE_DIR="DreamFigureApp"
BUILD_DIR="Build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

# Clean previous build
echo "Cleaning previous build..."
rm -rf "$BUILD_DIR"
rm -rf "$APP_BUNDLE"

# Create build directory
mkdir -p "$BUILD_DIR"

# Create the app bundle structure
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Compile Swift files
echo "Compiling Swift files..."
xcrun swiftc \
    -target x86_64-apple-macos12 \
    -parse-as-library \
    $SOURCE_DIR/*.swift \
    -o "$APP_BUNDLE/Contents/MacOS/$APP_NAME" \
    -Xlinker -rpath -Xlinker @executable_path/../Frameworks

# Check if compilation succeeded
if [ ! -f "$APP_BUNDLE/Contents/MacOS/$APP_NAME" ]; then
    echo "Error: Compilation failed"
    exit 1
fi

# Copy Info.plist
echo "Creating Info.plist..."
cat > "$APP_BUNDLE/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>DreamFigure</string>
    <key>CFBundleExecutable</key>
    <string>DreamFigureApp</string>
    <key>CFBundleIdentifier</key>
    <string>com.yourcompany.DreamFigureApp</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>DreamFigure</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSRequiresAquaSystemAppearance</key>
    <false/>
</dict>
</plist>
EOF

# Create PkgInfo (required for macOS apps)
echo "Creating PkgInfo..."
echo "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

# Set executable permissions
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Code sign the app (ad-hoc signature for local development)
echo "Code signing app..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Build complete!"
echo "App bundle created at: $APP_BUNDLE"
echo ""
echo "To run the app:"
echo "  open \"$APP_BUNDLE\""
