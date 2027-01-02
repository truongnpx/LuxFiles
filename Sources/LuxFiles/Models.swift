import SwiftUI
import AppKit
import UniformTypeIdentifiers
import DiskArbitration

// MARK: - Locations

enum Location: Hashable {
    case thisPC
    case folder(URL)
}

/// A type whose cases can be enumerated by name, used for sorting.
protocol CaseEnumerable: CaseIterable {}

enum SortKey: String, CaseEnumerable, Identifiable {
    case name, dateModified, size, kind

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: return "Name"
        case .dateModified: return "Date modified"
        case .size: return "Size"
        case .kind: return "Kind"
        }
    }
}

enum ViewMode: String {
    case list, grid
}

enum Column {
    static let date: CGFloat = 150
    static let size: CGFloat = 92
    static let kind: CGFloat = 142
    static let rowHeight: CGFloat = 28
}

// MARK: - Drives

struct Drive: Identifiable, Hashable {
    let id: String              // mount path
    let url: URL
    let name: String
    let total: Int64
    let available: Int64        // capacity available for important usage
    let isInternal: Bool
    let isRemovable: Bool
    let isEjectable: Bool
    let isLocal: Bool
    let isRoot: Bool
    let containerID: String?    // identifies the APFS container a volume lives in

    var used: Int64 { max(0, total - available) }
    var free: Int64 { max(0, available) }
    var usedFraction: Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(used) / Double(total)))
    }

    var isEjectableDrive: Bool {
        !isRoot && (isEjectable || isRemovable || !isLocal)
    }

    var kindLabel: String {
        if !isLocal { return "Network Drive" }
        if isRoot { return "Startup Disk" }
        if isRemovable { return "Removable Disk" }
        if isEjectable { return "External Disk" }
        if isInternal { return "Internal Disk" }
        return "External Disk"
    }

    var symbolName: String {
        if !isLocal { return "externaldrive.connected.to.line.below" }
        if isRoot { return "internaldrive.fill" }
        if isRemovable { return "externaldrive.fill" }
        if isEjectable { return "externaldrive.fill" }
        if isInternal { return "internaldrive" }
        return "externaldrive.fill"
    }

    var tint: Color {
        if !isLocal { return Color(red: 0.55, green: 0.36, blue: 0.93) }
        if isRoot { return Color(red: 0.18, green: 0.47, blue: 0.98) }
        if isRemovable { return Color(red: 0.96, green: 0.55, blue: 0.13) }
        if isEjectable { return Color(red: 0.05, green: 0.62, blue: 0.66) }
        if isInternal { return Color(red: 0.38, green: 0.40, blue: 0.94) }
        return Color(red: 0.05, green: 0.62, blue: 0.66)
    }

    /// A stable identifier for the physical container (APFS container) that holds this volume.
    /// Volumes that share a container also share capacity, so they must not be double-counted.
    static func containerIdentifier(for url: URL) -> String? {
        guard let session = DASessionCreate(kCFAllocatorDefault),
              let disk = DADiskCreateFromVolumePath(kCFAllocatorDefault, session, url as CFURL),
              let description = DADiskCopyDescription(disk) as? [String: Any] else {
            return nil
        }
        guard let mediaPath = description[kDADiskDescriptionMediaPathKey as String] as? String,
              let containerRange = mediaPath.range(of: "/AppleAPFSContainer") else {
            return nil
        }
        let tail = mediaPath[containerRange.upperBound...]
        if let slash = tail.firstIndex(of: "/") {
            return String(mediaPath[..<slash])
        }
        return mediaPath
    }
}

/// Aggregate capacity across local drives, counting each APFS container once.
struct StorageSummary: Equatable {
    var total: Int64 = 0
    var used: Int64 = 0
    var free: Int64 = 0
    var driveCount: Int = 0
    var segments: [Segment] = []

    struct Segment: Identifiable, Equatable {
        let id: String
        let name: String
        let total: Int64
        let used: Int64
        let tint: Color
        var usedFractionOfTotal: Double {
            guard total > 0 else { return 0 }
            return Double(used) / Double(total)
        }
    }

    var usedFraction: Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(used) / Double(total)))
    }

    init(drives: [Drive]) {
        driveCount = drives.count
        var seen: [String: Int] = [:]
        var representatives: [Drive] = []
        for drive in drives where drive.isLocal {
            let key = drive.containerID ?? drive.id
            if let index = seen[key] {
                if drive.total > representatives[index].total {
                    representatives[index] = drive
                }
            } else {
                seen[key] = representatives.count
                representatives.append(drive)
            }
        }
        var total: Int64 = 0
        var used: Int64 = 0
        var segments: [Segment] = []
        for drive in representatives {
            total += drive.total
            used += drive.used
            segments.append(Segment(id: drive.id, name: drive.name, total: drive.total, used: drive.used, tint: drive.tint))
        }
        self.total = total
        self.used = used
        self.free = max(0, total - used)
        self.segments = segments.sorted { $0.total > $1.total }
    }
}

// MARK: - Files

struct FileItem: Identifiable, Hashable {
    let url: URL
    let name: String            // actual file name (used for rename)
    let displayName: String     // name shown in the UI
    let isDirectory: Bool       // directory-like (includes symlinks to directories)
    let isPackage: Bool
    let isSymbolicLink: Bool
    let isHidden: Bool
    let isBrowsableDirectory: Bool
    let size: Int64?            // nil for browsable directories
    let modificationDate: Date?
    let creationDate: Date?
    let displayKind: String
    let contentType: UTType?

    var id: URL { url }

    var sizeText: String {
        guard let size else { return "—" }
        return Fmt.bytes(size)
    }

    static let resourceKeys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .isHiddenKey,
        .fileSizeKey, .contentModificationDateKey, .creationDateKey,
        .localizedTypeDescriptionKey, .contentTypeKey
    ]

    static func loadItems(in directory: URL) throws -> [FileItem] {
        let urls = try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: resourceKeys,
            options: []
        )
        let keySet = Set(resourceKeys)
        var result: [FileItem] = []
        result.reserveCapacity(urls.count)

        for url in urls {
            if Task.isCancelled { throw CancellationError() }
            guard let values = try? url.resourceValues(forKeys: keySet) else { continue }

            let name = url.lastPathComponent
            let rawIsDirectory = values.isDirectory ?? false
            let isPackage = values.isPackage ?? false
            let isLink = values.isSymbolicLink ?? false
            var isDirectory = rawIsDirectory

            if isLink && !isDirectory {
                var targetIsDirectory: ObjCBool = false
                if FileManager.default.fileExists(atPath: url.path, isDirectory: &targetIsDirectory), targetIsDirectory.boolValue {
                    isDirectory = true
                }
            }

            let isHidden = (values.isHidden ?? false) || name.hasPrefix(".")
            let navigable = isDirectory && !isPackage
            let type = values.contentType

            let kind: String
            if navigable {
                kind = "Folder"
            } else if let description = values.localizedTypeDescription, !description.isEmpty {
                kind = description
            } else if let type {
                kind = type.localizedDescription ?? "Document"
            } else {
                kind = "Document"
            }

            // Hide the extension for packages (apps, bundles) the way Finder does.
            let displayName: String
            if isPackage && !name.hasPrefix(".") {
                let stripped = (name as NSString).deletingPathExtension
                displayName = stripped.isEmpty ? name : stripped
            } else {
                displayName = name
            }

            let size: Int64? = navigable ? nil : Int64(values.fileSize ?? 0)

            result.append(FileItem(
                url: url.standardizedFileURL,
                name: name,
                displayName: displayName,
                isDirectory: isDirectory,
                isPackage: isPackage,
                isSymbolicLink: isLink,
                isHidden: isHidden,
                isBrowsableDirectory: navigable,
                size: size,
                modificationDate: values.contentModificationDate,
                creationDate: values.creationDate,
                displayKind: kind,
                contentType: type
            ))
        }
        return result
    }
}

// MARK: - Favorites

struct QuickFolder: Identifiable {
    let id: String
    let name: String
    let url: URL
    let symbol: String
    let tint: Color

    static func loadFavorites() -> [QuickFolder] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.standardizedFileURL
        let specs: [(String, URL, String, Color)] = [
            ("Home", home, "house.fill", Color(red: 0.20, green: 0.50, blue: 0.98)),
            ("Desktop", home.appendingPathComponent("Desktop"), "menubar.dock.rectangle", Color(red: 0.08, green: 0.60, blue: 0.95)),
            ("Documents", home.appendingPathComponent("Documents"), "doc.text.fill", Color(red: 0.27, green: 0.50, blue: 0.96)),
            ("Downloads", home.appendingPathComponent("Downloads"), "arrow.down.circle.fill", Color(red: 0.16, green: 0.69, blue: 0.42)),
            ("Applications", URL(fileURLWithPath: "/Applications", isDirectory: true), "square.grid.2x2.fill", Color(red: 0.56, green: 0.38, blue: 0.95)),
            ("Pictures", home.appendingPathComponent("Pictures"), "photo.fill", Color(red: 0.95, green: 0.44, blue: 0.56)),
            ("Music", home.appendingPathComponent("Music"), "music.note", Color(red: 0.95, green: 0.30, blue: 0.40)),
            ("Movies", home.appendingPathComponent("Movies"), "film.fill", Color(red: 0.50, green: 0.36, blue: 0.92))
        ]
        return specs.compactMap { name, url, symbol, tint in
            var isDirectory: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else { return nil }
            return QuickFolder(id: url.path, name: name, url: url.standardizedFileURL, symbol: symbol, tint: tint)
        }
    }
}

// MARK: - Clipboard & dialogs

enum ClipboardMode {
    case copy, move
}

struct ClipboardPayload {
    let urls: [URL]
    let mode: ClipboardMode
}

enum ActiveDialog: Identifiable {
    case newFolder
    case rename(URL)
    case info(URL)
    case searchContains
    case searchSize

    var id: String {
        switch self {
        case .newFolder: return "new-folder"
        case .rename(let url): return "rename:" + url.path
        case .info(let url): return "info:" + url.path
        case .searchContains: return "search-contains"
        case .searchSize: return "search-size"
        }
    }
}
