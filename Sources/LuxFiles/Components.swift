import SwiftUI
import AppKit

extension Color {
    static let appSelection = Color(red: 0.14, green: 0.44, blue: 0.98)
    static let usageNormal = Color(red: 0.18, green: 0.47, blue: 0.98)
    static let usageWarning = Color(red: 0.96, green: 0.58, blue: 0.12)
    static let usageCritical = Color(red: 0.91, green: 0.27, blue: 0.23)
}

func usageColor(for fraction: Double, base: Color = .usageNormal) -> Color {
    if fraction >= 0.92 { return .usageCritical }
    if fraction >= 0.80 { return .usageWarning }
    return base
}

// MARK: - Capacity bar

struct CapacityBar: View {
    let fraction: Double
    var tint: Color = .usageNormal
    var track: Color = Color.primary.opacity(0.10)
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let clamped = min(1, max(0, fraction))
            let fillWidth = clamped <= 0 ? 0 : max(height, min(width, width * clamped))
            ZStack(alignment: .leading) {
                Capsule(style: .continuous).fill(track)
                Capsule(style: .continuous)
                    .fill(LinearGradient(colors: [tint.opacity(0.82), tint], startPoint: .leading, endPoint: .trailing))
                    .frame(width: fillWidth)
            }
        }
        .frame(height: height)
    }
}

// MARK: - Drive glyph

struct DriveGlyph: View {
    let drive: Drive
    var size: CGFloat = 52

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [drive.tint.opacity(0.98), drive.tint.opacity(0.68)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Image(systemName: drive.symbolName)
                .font(.system(size: size * 0.45, weight: .medium))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.16), radius: 2, y: 1)
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
        )
        .shadow(color: drive.tint.opacity(0.30), radius: size * 0.16, y: size * 0.07)
    }
}

// MARK: - File icons

final class IconCache {
    static let shared = IconCache()
    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.countLimit = 3000
    }

    func icon(for item: FileItem) -> NSImage {
        let usesPathIcon = item.isBrowsableDirectory || item.isPackage || item.isSymbolicLink || item.contentType == nil
        let key: NSString = usesPathIcon
            ? "path:\(item.url.path)" as NSString
            : "type:\(item.contentType?.identifier ?? "generic")" as NSString
        if let cached = cache.object(forKey: key) { return cached }

        let image: NSImage
        if usesPathIcon {
            image = NSWorkspace.shared.icon(forFile: item.url.path)
        } else if let type = item.contentType {
            image = NSWorkspace.shared.icon(for: type)
        } else {
            image = NSWorkspace.shared.icon(forFile: item.url.path)
        }
        image.size = NSSize(width: 32, height: 32)
        cache.setObject(image, forKey: key)
        return image
    }

    func clear() {
        cache.removeAllObjects()
    }
}

struct FileIconView: View {
    let item: FileItem
    var size: CGFloat = 18

    var body: some View {
        Image(nsImage: IconCache.shared.icon(for: item))
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
    }
}

// MARK: - Quick Look thumbnails

import QuickLookThumbnailing

/// Generates and caches Quick Look thumbnails for images, PDFs and videos so the
/// grid looks like Finder instead of showing generic document icons.
actor ThumbnailStore {
    static let shared = ThumbnailStore()
    private let cache = NSCache<NSString, NSImage>()
    private var inFlight: [String: Task<NSImage?, Never>] = [:]

    init() {
        cache.countLimit = 500
    }

    static func canThumbnail(_ item: FileItem) -> Bool {
        guard !item.isDirectory, !item.isSymbolicLink, let type = item.contentType else { return false }
        return type.conforms(to: .image) || type.conforms(to: .movie) || type.conforms(to: .pdf)
    }

    func thumbnail(for url: URL, pixelSize: CGFloat) async -> NSImage? {
        let key = "\(Int(pixelSize)):\(url.path)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let keyString = key as String
        if let existing = inFlight[keyString] {
            return await existing.value
        }
        let task = Task<NSImage?, Never> {
            let request = QLThumbnailGenerator.Request(
                fileAt: url,
                size: CGSize(width: pixelSize, height: pixelSize),
                scale: 1,
                representationTypes: .thumbnail
            )
            let image: NSImage? = await withCheckedContinuation { continuation in
                QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
                    continuation.resume(returning: representation?.nsImage)
                }
            }
            return image
        }
        inFlight[keyString] = task
        let image = await task.value
        inFlight[keyString] = nil
        if let image {
            cache.setObject(image, forKey: key)
        }
        return image
    }
}

struct FileThumbnailView: View {
    let item: FileItem
    var size: CGFloat = 48
    var maxWidth: CGFloat? = nil

    private var _thumbnail = State<NSImage?>(initialValue: nil)
    private var thumbnail: NSImage? {
        get { _thumbnail.wrappedValue }
        nonmutating set { _thumbnail.wrappedValue = newValue }
    }

    var body: some View {
        Group {
            if let thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                FileIconView(item: item, size: size)
            }
        }
        .frame(maxWidth: maxWidth ?? size)
        .frame(height: size)
        .task(id: item.url) {
            guard ThumbnailStore.canThumbnail(item) else { return }
            let loaded = await ThumbnailStore.shared.thumbnail(for: item.url, pixelSize: max(96, size * 3))
            guard !Task.isCancelled else { return }
            if let loaded { thumbnail = loaded }
        }
    }
}

// MARK: - Search field

struct SearchField: View {
    @Binding var text: String
    var isEnabled: Bool = true
    @FocusState.Binding var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isEnabled ? Color.secondary : Color.secondary.opacity(0.5))
            TextField("Search", text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($focused)
                .disabled(!isEnabled)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
            }
        }
        .padding(.horizontal, 8)
        .frame(width: 196, height: 28)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(isEnabled ? 0.06 : 0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(focused ? Color.appSelection.opacity(0.8) : Color.primary.opacity(0.07), lineWidth: 1)
        )
        .opacity(isEnabled ? 1 : 0.55)
        .onExitCommand {
            if text.isEmpty {
                focused = false
            } else {
                text = ""
            }
        }
    }
}

// MARK: - Empty / loading placeholders

struct CenteredMessage<Icon: View>: View {
    let title: String
    let message: String?
    @ViewBuilder var icon: () -> Icon

    var body: some View {
        VStack(spacing: 12) {
            icon()
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .multilineTextAlignment(.center)
            if let message {
                Text(message)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Recent folder tile

struct RecentFolderTile: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    let url: URL
    private var _hovering = State(initialValue: false)
    private var hovering: Bool {
        get { _hovering.wrappedValue }
        nonmutating set { _hovering.wrappedValue = newValue }
    }

    var body: some View {
        Button {
            state.open(url)
        } label: {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                    Image(systemName: "clock.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.secondary)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 1) {
                    Text(url.lastPathComponent)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text(url.path)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(Color.secondary.opacity(0.65))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(hovering ? Color.primary.opacity(0.35) : Color.primary.opacity(0.07), lineWidth: 1)
            )
            .shadow(color: .black.opacity(hovering ? 0.10 : 0.035), radius: hovering ? 8 : 3, y: hovering ? 3 : 1)
            .scaleEffect(hovering ? 1.012 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.14), value: hovering)
        .contextMenu {
            Button("Open") { state.open(url) }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            Button("Remove from Recent") { state.removeRecentURL(url) }
        }
    }
}
