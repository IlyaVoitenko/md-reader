import AppKit
import SwiftUI

/// What sits behind the text: the theme's solid color, or translucent glass
/// that lets the desktop show through, tinted with the theme's color.
struct PageBackground: View {
    let palette: Palette
    let isGlass: Bool
    /// How see-through the glass is, 0...1.
    var transparency = PageBackground.defaultTransparency

    static let defaultTransparency = 0.5

    /// How much of the theme color covers the glass. Even the clearest
    /// glass keeps enough of it for text to stay readable over a busy
    /// wallpaper.
    static func tintOpacity(for transparency: Double) -> Double {
        0.9 - 0.6 * min(max(transparency, 0), 1)
    }

    @State private var isFullScreen = false
    @State private var wallpaper: NSImage?

    var body: some View {
        if isGlass {
            ZStack {
                if isFullScreen {
                    fullScreenBackdrop
                } else {
                    BehindWindowBlur()
                }
                Color(hex: palette.background).opacity(Self.tintOpacity(for: transparency))
            }
            .background {
                WindowObserver(isFullScreen: $isFullScreen, wallpaper: $wallpaper)
            }
            .ignoresSafeArea()
        } else {
            Color(hex: palette.background)
                .ignoresSafeArea()
        }
    }

    /// A full-screen window has nothing behind it but black, so the glass
    /// would have nothing to blur. The desktop picture stands in for the
    /// desktop; without one, the theme's own colors do.
    @ViewBuilder
    private var fullScreenBackdrop: some View {
        GeometryReader { proxy in
            Group {
                if let wallpaper {
                    Image(nsImage: wallpaper)
                        .resizable()
                        .scaledToFill()
                } else {
                    LinearGradient(
                        colors: palette.spoken.map { Color(hex: $0) },
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
            // A little larger than the page, so the blur's soft edge is cut off.
            .frame(width: proxy.size.width + 160, height: proxy.size.height + 160)
            .blur(radius: 48)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .clipped()
    }
}

/// Blurs whatever is behind the window.
private struct BehindWindowBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// Reports whether the window is full screen and, when it is, loads the
/// desktop picture of the screen it is on.
private struct WindowObserver: NSViewRepresentable {
    @Binding var isFullScreen: Bool
    @Binding var wallpaper: NSImage?

    func makeNSView(context: Context) -> ObserverView {
        let view = ObserverView()
        view.onChange = { window in
            let fullScreen = window.styleMask.contains(.fullScreen)
            isFullScreen = fullScreen
            guard fullScreen else {
                wallpaper = nil
                return
            }
            let screen = window.screen ?? NSScreen.main
            let fallback = screen.flatMap { NSWorkspace.shared.desktopImageURL(for: $0) }
            Task.detached(priority: .userInitiated) {
                let url = Self.aerialWallpaperURL() ?? fallback
                let image = url.flatMap { Self.thumbnail(of: $0) }
                await MainActor.run { wallpaper = image }
            }
        }
        return view
    }

    func updateNSView(_ view: ObserverView, context: Context) {}

    /// A still of the moving "aerial" wallpaper, when one is set.
    ///
    /// For those wallpapers the system reports its default picture rather
    /// than what is on the desktop, so the choice is read from the
    /// wallpaper settings, which keep a still of every aerial. The format
    /// of those settings is not documented: anything unexpected gives `nil`
    /// and the reported picture is used.
    nonisolated private static func aerialWallpaperURL() -> URL? {
        let folder = URL.applicationSupportDirectory.appending(path: "com.apple.wallpaper")
        guard
            let data = try? Data(contentsOf: folder.appending(path: "Store/Index.plist")),
            let root = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
            let everywhere = root["AllSpacesAndDisplays"] as? [String: Any],
            let desktop = everywhere["Desktop"] as? [String: Any],
            let content = desktop["Content"] as? [String: Any],
            let choice = (content["Choices"] as? [[String: Any]])?.first,
            choice["Provider"] as? String == "com.apple.wallpaper.choice.aerials",
            let configurationData = choice["Configuration"] as? Data,
            let configuration = try? PropertyListSerialization.propertyList(from: configurationData, format: nil) as? [String: Any],
            let asset = configuration["assetID"] as? String,
            UUID(uuidString: asset) != nil
        else { return nil }
        let still = folder.appending(path: "aerials/thumbnails/\(asset).png")
        return FileManager.default.fileExists(atPath: still.path) ? still : nil
    }

    /// A small copy is enough: the picture is only ever shown blurred.
    nonisolated private static func thumbnail(of url: URL) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 640,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return NSImage(cgImage: image, size: .zero)
    }

    final class ObserverView: NSView {
        var onChange: ((NSWindow) -> Void)?
        private var observers: [NSObjectProtocol] = []

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard let window else { return }
            let names = [
                NSWindow.didEnterFullScreenNotification,
                NSWindow.didExitFullScreenNotification,
                NSWindow.didChangeScreenNotification,
            ]
            observers = names.map { name in
                NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.report() }
                }
            }
            report()
        }

        private func report() {
            guard let window else { return }
            onChange?(window)
        }

        deinit {
            observers.forEach(NotificationCenter.default.removeObserver)
        }
    }
}
