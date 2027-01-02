import Foundation
import UniformTypeIdentifiers

/// What the user is looking for. Each condition narrows the list, so a folder
/// shows only the items that match all of them at once.
struct SearchFilter: Equatable {
    var text = ""
    var fileTypes: [String] = []       // type identifiers or extensions, e.g. "public.txt" or "txt"
    var containsKey = ""               // find files whose text contains this
    var isDirectory = false
    var hasSize = false
    var sizeMin: Int64 = 0
    var sizeMax: Int64 = 0

    var isEmpty: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && fileTypes.isEmpty
            && containsKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !isDirectory
            && !hasSize
    }

    var summary: String {
        var parts: [String] = []
        if !text.isEmpty { parts.append("name “\(text)”") }
        if !fileTypes.isEmpty { parts.append("type \(fileTypes.joined(separator: ", "))") }
        if !containsKey.isEmpty { parts.append("content contains “\(containsKey)”") }
        if isDirectory { parts.append("folder") }
        if hasSize { parts.append("size \(Fmt.bytes(sizeMin, decimals: false))–\(Fmt.bytes(sizeMax, decimals: false))") }
        return parts.joined(separator: " · ")
    }

    /// Turns an extension or type name typed by the user into a usable token.
    static func fileTypeToken(for raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let withoutDot = trimmed.hasPrefix(".") ? String(trimmed.dropFirst()) : trimmed
        let lowercase = withoutDot.lowercased()
        guard !lowercase.contains("/"), !lowercase.contains(" ") else { return nil }
        if let type = UTType(filenameExtension: lowercase) { return type.identifier }
        // A name that is not a known extension is kept as it is; the matcher
        // then compares it against the file name extension too.
        return lowercase
    }

    static func make(fromParts parts: [String]) -> SearchFilter {
        var filter = SearchFilter()
        var typeParts: [String] = []
        for part in parts where !part.isEmpty {
            if let token = fileTypeToken(for: part) {
                if part.hasPrefix("folder:") || part.lowercased() == "folder" {
                    filter.isDirectory = true
                } else if let range = part.range(of: "size:") {
                    // Handled by the caller, kept simple here.
                    _ = range
                } else {
                    typeParts.append(token)
                }
            } else {
                filter.text = (filter.text.isEmpty ? "" : filter.text + " ") + part
            }
        }
        filter.fileTypes = Array(Set(typeParts))
        return filter
    }
}

/// Finds plain text inside a file. Only the first `maxBytes` bytes are read, so
/// huge files do not slow the search down.
struct ContentSearcher {
    let needle: String
    let ignoreCase: Bool
    let maxBytes: Int64

    init(needle: String, ignoreCase: Bool, maxBytes: Int64 = 8 * 1024 * 1024) {
        self.needle = needle
        self.ignoreCase = ignoreCase
        self.maxBytes = maxBytes
    }

    func matches(_ data: Data) -> Bool {
        guard !needle.isEmpty else { return false }
        let count = data.count
        let limit = count < Int(maxBytes) ? count : Int(maxBytes)
        guard limit > 0 else { return false }
        let slice = data.prefix(limit)
        let text = String(decoding: slice, as: UTF8.self)
        let haystack = ignoreCase ? text.lowercased() : text
        let needleText = ignoreCase ? needle.lowercased() : needle
        return haystack.contains(needleText)
    }
}

/// Walks a folder (one level, or the whole tree when `recursive` is true) and
/// returns the items that match every filter. This runs on a background thread.
enum FileSearch {
    struct Result {
        var items: [FileItem] = []
        var scanned = 0
        var skipped = 0
        var truncated = false
    }

    static func search(
        in folder: URL,
        filters: SearchFilter,
        recursive: Bool,
        maxResults: Int = 2000
    ) async throws -> Result {
        var result = Result()
        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .isHiddenKey,
            .fileSizeKey, .contentModificationDateKey, .contentTypeKey
        ]
        let keySet = Set(keys)
        let root = folder.standardizedFileURL
        let textQuery = filters.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let contentQuery = filters.containsKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let contentSearcher = contentQuery.isEmpty ? nil : ContentSearcher(needle: contentQuery, ignoreCase: true)
        let typeTokens = filters.fileTypes

        func typeMatches(_ item: FileItem) -> Bool {
            guard !typeTokens.isEmpty else { return true }
            guard let type = item.contentType else { return false }
            for token in typeTokens {
                if type.identifier == token { return true }
                if type.preferredFilenameExtension?.lowercased() == token.lowercased() { return true }
                if item.url.pathExtension.lowercased() == token.lowercased() { return true }
            }
            return false
        }

        func matches(_ item: FileItem) -> Bool {
            if !textQuery.isEmpty, !item.displayName.localizedStandardContains(textQuery) {
                return false
            }
            if !typeMatches(item) { return false }
            if filters.isDirectory && !item.isBrowsableDirectory { return false }
            if filters.hasSize {
                guard let size = item.size else { return false }
                if size < filters.sizeMin || size > filters.sizeMax { return false }
            }
            if let contentSearcher {
                guard !item.isBrowsableDirectory,
                      let data = try? Data(contentsOf: item.url, options: .mappedIfSafe),
                      contentSearcher.matches(data) else { return false }
            }
            return true
        }

        func walk(_ directory: URL, depth: Int) async throws {
            guard !Task.isCancelled, result.items.count < maxResults else { return }
            guard depth < 64 else { return }
            let urls: [URL]
            do {
                urls = try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys, options: [])
            } catch {
                result.skipped += 1
                return
            }
            for url in urls {
                if result.items.count >= maxResults {
                    result.truncated = true
                    return
                }
                if Task.isCancelled { return }
                guard let values = try? url.resourceValues(forKeys: keySet) else {
                    result.skipped += 1
                    continue
                }
                let isDirectory = values.isDirectory ?? false
                let isPackage = values.isPackage ?? false
                let isLink = values.isSymbolicLink ?? false
                let navigable = isDirectory && !isPackage && !isLink
                let hidden = (values.isHidden ?? false) || url.lastPathComponent.hasPrefix(".")
                let name = url.lastPathComponent
                let displayName = isPackage && !hidden && !name.hasPrefix(".")
                    ? (name as NSString).deletingPathExtension
                    : name
                let size: Int64? = navigable ? nil : Int64(values.fileSize ?? 0)
                let item = FileItem(
                    url: url.standardizedFileURL,
                    name: name,
                    displayName: displayName,
                    isDirectory: isDirectory,
                    isPackage: isPackage,
                    isSymbolicLink: isLink,
                    isHidden: hidden,
                    isBrowsableDirectory: navigable,
                    size: size,
                    modificationDate: values.contentModificationDate,
                    creationDate: nil,
                    displayKind: navigable ? "Folder" : (values.localizedTypeDescription ?? "Document"),
                    contentType: values.contentType
                )
                result.scanned += 1
                if matches(item) {
                    result.items.append(item)
                }
                if recursive, navigable {
                    try await walk(url, depth: depth + 1)
                    if result.items.count >= maxResults { return }
                }
            }
        }

        try await walk(root, depth: 0)
        return result
    }
}