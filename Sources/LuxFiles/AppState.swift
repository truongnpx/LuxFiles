import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
final class AppState: ObservableObject {

    // MARK: Navigation
    @Published var location: Location = .thisPC
    @Published var backStack: [Location] = []
    @Published var forwardStack: [Location] = []

    // MARK: Drives
    @Published var drives: [Drive] = []

    // MARK: Folder contents
    @Published var items: [FileItem] = []
    @Published var isLoading = false
    @Published var loadError: String?
    @Published var selection: Set<URL> = []
    @Published var searchText = ""
    @Published var showHidden = false {
        didSet {
            UserDefaults.standard.set(showHidden, forKey: "showHidden")
            if !showHidden {
                let hidden = Set(items.filter(\.isHidden).map(\.url))
                selection.subtract(hidden)
            }
        }
    }
    @Published var sortKey: SortKey = .name {
        didSet { UserDefaults.standard.set(sortKey.rawValue, forKey: "sortKey") }
    }
    @Published var sortAscending = true {
        didSet { UserDefaults.standard.set(sortAscending, forKey: "sortAscending") }
    }
    @Published var viewMode: ViewMode = .list {
        didSet { UserDefaults.standard.set(viewMode.rawValue, forKey: "viewMode") }
    }

    // MARK: Clipboard & operations
    @Published var clipboard: ClipboardPayload?
    @Published var cutURLs: Set<URL> = []
    @Published var isBusy = false
    @Published var busyMessage: String?
    @Published var isDropTargeted = false

    // MARK: Dialogs & messages
    @Published var dialog: ActiveDialog?
    @Published var dialogText = ""
    @Published var dialogError: String?
    @Published var toast: String?
    @Published var errorMessage: String?
    @Published var focusSearchToken = 0

    let favorites: [QuickFolder]

    @Published var recentURLs: [URL] = []

    private var loadTask: Task<Void, Never>?
    private var pendingSelection: Set<URL>?
    private var gridAnchor: URL?
    private var toastTask: Task<Void, Never>?
    private var errorTask: Task<Void, Never>?
    private var timer: Timer?
    private var keyMonitor: Any?
    private var workspaceObservers: [NSObjectProtocol] = []

    // MARK: Init

    init() {
        favorites = QuickFolder.loadFavorites()
        if let raw = UserDefaults.standard.string(forKey: "viewMode"), let mode = ViewMode(rawValue: raw) {
            viewMode = mode
        }
        if let raw = UserDefaults.standard.string(forKey: "sortKey"), let key = SortKey(rawValue: raw) {
            sortKey = key
        }
        if UserDefaults.standard.object(forKey: "sortAscending") != nil {
            sortAscending = UserDefaults.standard.bool(forKey: "sortAscending")
        }
        if UserDefaults.standard.object(forKey: "showHidden") != nil {
            showHidden = UserDefaults.standard.bool(forKey: "showHidden")
        }

        loadRecentURLs()

        refreshDrives()
        installKeyMonitor()
        installWorkspaceObservers()

        let newTimer = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshDrives()
            }
        }
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer

        openLaunchArgumentIfNeeded()
    }

    /// Supports `open -a LuxFiles /some/folder` (or passing a path on the command line).
    private func openLaunchArgumentIfNeeded() {
        let candidates = CommandLine.arguments.dropFirst().filter { !$0.hasPrefix("-") }
        for arg in candidates {
            let url = URL(fileURLWithPath: (arg as NSString).expandingTildeInPath).standardizedFileURL
            if FileManager.default.fileExists(atPath: url.path) {
                open(url)
                return
            }
        }
    }

    // MARK: Advanced search

    @Published var searchFilter = SearchFilter()
    @Published var searchRecursive = false
    @Published var searchResults: [FileItem] = []
    @Published var isSearching = false
    @Published var searchError: String?
    @Published var searchTruncated = false
    @Published var showContentPrompt = false
    @Published var showTypePicker = false
    @Published var showSizePrompt = false
    @Published var contentPrompt = ""
    @Published var sizeMinText = "0"
    @Published var sizeMaxText = ""
    @Published var sizeMinUnit: SizeUnit = .bytes
    @Published var sizeMaxUnit: SizeUnit = .bytes

    private var currentSearchFolder: URL? {
        if case .folder(let url) = location { return url }
        return nil
    }

    private var searchTask: Task<Void, Never>?
    private var searchGeneration = 0

    /// The search that is currently showing results, if any.
    var activeSearch: ActiveSearch? {
        guard isSearching || !searchResults.isEmpty, let folder = currentSearchFolder else { return nil }
        return ActiveSearch(folder: folder, recursive: searchRecursive)
    }

    struct ActiveSearch {
        let folder: URL
        let recursive: Bool
    }

    func startSearch() {
        guard let folder = currentSearchFolder else { return }
        let folderURL = folder.standardizedFileURL
        let filters = searchFilter
        let recursive = searchRecursive
        let generation = searchGeneration + 1
        searchGeneration = generation
        isSearching = true
        searchError = nil
        searchTruncated = false
        searchTask?.cancel()
        searchTask = Task { [weak self] in
            guard let self else { return }
            do {
                let found = try await FileSearch.search(
                    in: folderURL,
                    filters: filters,
                    recursive: recursive,
                    maxResults: 2000
                )
                guard !Task.isCancelled, self.searchGeneration == generation else { return }
                self.searchResults = found.items
                self.searchTruncated = found.truncated
                self.isSearching = false
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled, self.searchGeneration == generation else { return }
                self.searchError = Self.friendlyMessage(for: error, url: folderURL)
                self.isSearching = false
            }
        }
    }

    func stopSearch() {
        searchTask?.cancel()
        searchTask = nil
        searchGeneration += 1
        isSearching = false
        searchResults = []
        searchError = nil
        searchTruncated = false
    }

    func resetSearch() {
        stopSearch()
        searchFilter = SearchFilter()
        searchText = ""
        if let folder = currentSearchFolder {
            loadDirectory(folder)
        }
    }

    func toggleRecursive() {
        searchRecursive.toggle()
        if isSearching || !searchResults.isEmpty {
            startSearch()
        }
    }

    var isSearchActive: Bool { activeSearch != nil }

    /// Opens the filter that is set on the search chip.
    func openSearchFilterSheet(_ filter: String) {
        switch filter {
        case "contains":
            contentPrompt = ""
            dialog = .searchContains
        case "size":
            sizeMinText = "0"
            sizeMaxText = ""
            sizeMinUnit = .bytes
            sizeMaxUnit = .bytes
            dialog = .searchSize
        default:
            break
        }
    }

    /// Runs a search when the user presses Return in the search field.
    func commitSearch() {
        guard isFolderLocation else { return }
        let hasKeyword = !searchFilter.containsKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasType = !searchFilter.fileTypes.isEmpty
        let hasSize = searchFilter.hasSize
        if searchText.isEmpty && !hasKeyword && !hasType && !searchFilter.isDirectory {
            stopSearch()
            return
        }
        startSearch()
    }

    // MARK: Derived state

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }
    var canGoUp: Bool {
        if case .folder = location { return true }
        return false
    }

    var isFolderLocation: Bool {
        if case .folder = location { return true }
        return false
    }

    var windowTitle: String {
        guard case .folder(let url) = location else { return "This PC" }
        if let drive = drives.first(where: { $0.url.path == url.path }) { return drive.name }
        if url.path == "/" { return "Macintosh HD" }
        return url.lastPathComponent
    }

    var currentDrive: Drive? {
        guard case .folder(let url) = location else { return nil }
        return bestDrive(containing: url)
    }

    var selectedDriveID: String? { currentDrive?.id }

    var storageSummary: StorageSummary { StorageSummary(drives: drives) }

    var displayedItems: [FileItem] {
        if activeSearch != nil {
            return searchResults
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        var list = items
        if !showHidden {
            list.removeAll(where: \.isHidden)
        }
        if !query.isEmpty {
            list = list.filter { $0.displayName.localizedStandardContains(query) }
        }
        let key = sortKey
        let ascending = sortAscending
        list.sort { lhs, rhs in
            if lhs.isBrowsableDirectory != rhs.isBrowsableDirectory {
                return lhs.isBrowsableDirectory && !rhs.isBrowsableDirectory
            }
            let order: ComparisonResult
            switch key {
            case .name:
                order = lhs.displayName.localizedStandardCompare(rhs.displayName)
            case .dateModified:
                order = Self.compareOptionalDates(lhs.modificationDate, rhs.modificationDate)
            case .size:
                order = Self.compareSizes(lhs, rhs)
            case .kind:
                order = lhs.displayKind.localizedStandardCompare(rhs.displayKind)
            }
            if order == .orderedSame {
                return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
            }
            return ascending ? order == .orderedAscending : order == .orderedDescending
        }
        return list
    }

    nonisolated private static func compareOptionalDates(_ lhs: Date?, _ rhs: Date?) -> ComparisonResult {
        switch (lhs, rhs) {
        case let (l?, r?):
            if l == r { return .orderedSame }
            return l < r ? .orderedAscending : .orderedDescending
        case (nil, nil):
            return .orderedSame
        case (nil, _):
            return .orderedDescending
        case (_, nil):
            return .orderedAscending
        }
    }

    nonisolated private static func compareSizes(_ lhs: FileItem, _ rhs: FileItem) -> ComparisonResult {
        let l = lhs.size ?? -1
        let r = rhs.size ?? -1
        if l == r { return .orderedSame }
        return l < r ? .orderedAscending : .orderedDescending
    }

    var selectedCount: Int {
        displayedItems.reduce(0) { $0 + (selection.contains($1.url) ? 1 : 0) }
    }

    var hasSelection: Bool { !selection.isEmpty }

    var selectedURLsInOrder: [URL] {
        displayedItems.filter { selection.contains($0.url) }.map(\.url)
    }

    var canCreateFolder: Bool {
        if case .folder = location { return !isBusy && dialog == nil }
        return false
    }

    var canPaste: Bool {
        if case .folder = location { return clipboard != nil && !isBusy && dialog == nil }
        return false
    }

    func isFavoriteSelected(_ favorite: QuickFolder) -> Bool {
        guard case .folder(let url) = location else { return false }
        return url.path == favorite.url.path
    }

    func bestDrive(containing url: URL) -> Drive? {
        let path = url.standardizedFileURL.path
        return drives.filter { drive in
            let mount = drive.url.path
            if mount == "/" { return true }
            return path == mount || path.hasPrefix(mount + "/")
        }.max { $0.url.path.count < $1.url.path.count }
    }

    // MARK: Navigation actions

    func navigate(to newLocation: Location) {
        guard newLocation != location else {
            if case .folder = newLocation { refresh() }
            return
        }
        backStack.append(location)
        forwardStack.removeAll()
        setLocation(newLocation)
    }

    private func setLocation(_ newLocation: Location) {
        location = newLocation
        selection = []
        searchText = ""
        pendingSelection = nil
        gridAnchor = nil
        switch newLocation {
        case .thisPC:
            loadTask?.cancel()
            items = []
            isLoading = false
            loadError = nil
            refreshDrives()
        case .folder(let url):
            addRecentURL(url)
            loadDirectory(url)
        }
    }

    func goBack() {
        guard let previous = backStack.popLast() else { return }
        forwardStack.append(location)
        setLocation(previous)
    }

    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        backStack.append(location)
        setLocation(next)
    }

    func goUp() {
        guard case .folder(let url) = location else { return }
        if isDriveRoot(url) {
            navigate(to: .thisPC)
            return
        }
        let parent = url.deletingLastPathComponent().standardizedFileURL
        if parent == url || parent.path == "/Volumes" {
            navigate(to: .thisPC)
            return
        }
        navigate(to: .folder(parent))
    }

    func goHome() {
        navigate(to: .folder(FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL))
    }

    func isDriveRoot(_ url: URL) -> Bool {
        let path = url.standardizedFileURL.path
        if path == "/" { return true }
        if drives.contains(where: { $0.url.path == path }) { return true }
        let parent = url.deletingLastPathComponent().standardizedFileURL.path
        return parent == "/Volumes"
    }

    func refresh() {
        refreshDrives()
        if case .folder(let url) = location {
            loadDirectory(url, selecting: selection.isEmpty ? nil : selection)
        }
    }

    func focusSearch() {
        focusSearchToken += 1
    }

    // MARK: Loading

    func loadDirectory(_ url: URL, selecting: Set<URL>? = nil) {
        let target = url.standardizedFileURL
        loadTask?.cancel()
        selection = []
        pendingSelection = selecting
        isLoading = true
        loadError = nil
        items = []

        loadTask = Task { [weak self] in
            let result: Result<[FileItem], Error> = await Task.detached(priority: .userInitiated) {
                do {
                    return .success(try FileItem.loadItems(in: target))
                } catch {
                    return .failure(error)
                }
            }.value

            guard !Task.isCancelled, let self else { return }
            guard self.location == .folder(target) else { return }

            switch result {
            case .success(let loaded):
                self.items = loaded
                self.isLoading = false
                self.loadError = nil
                if let pending = self.pendingSelection {
                    let available = Set(loaded.map(\.url))
                    self.selection = pending.intersection(available)
                    self.pendingSelection = nil
                }
            case .failure(let error):
                self.items = []
                self.isLoading = false
                if error is CancellationError { return }
                self.loadError = Self.friendlyMessage(for: error, url: target)
                self.pendingSelection = nil
            }
        }
    }

    func refreshDrives() {
        let keys: Set<URLResourceKey> = [
            .volumeNameKey, .volumeLocalizedNameKey, .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
            .volumeIsInternalKey, .volumeIsRemovableKey, .volumeIsEjectableKey,
            .volumeIsLocalKey, .volumeIsRootFileSystemKey, .volumeIsBrowsableKey
        ]
        let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: Array(keys),
            options: [.skipHiddenVolumes]
        ) ?? []

        var discovered: [Drive] = []
        for url in urls {
            let standard = url.standardizedFileURL
            guard let values = try? standard.resourceValues(forKeys: keys) else { continue }
            let total = Int64(values.volumeTotalCapacity ?? 0)
            guard total > 0 else { continue }
            let available = values.volumeAvailableCapacityForImportantUsage
                ?? Int64(values.volumeAvailableCapacity ?? 0)
            let name = values.volumeLocalizedName ?? values.volumeName ?? standard.lastPathComponent
            let isRoot = values.volumeIsRootFileSystem ?? (standard.path == "/")
            let isLocal = values.volumeIsLocal ?? true
            let isInternal = values.volumeIsInternal ?? false
            let isRemovable = values.volumeIsRemovable ?? false
            let isEjectable = values.volumeIsEjectable ?? false
            let container = Drive.containerIdentifier(for: standard)

            discovered.append(Drive(
                id: standard.path,
                url: standard,
                name: name,
                total: total,
                available: available,
                isInternal: isInternal,
                isRemovable: isRemovable,
                isEjectable: isEjectable,
                isLocal: isLocal,
                isRoot: isRoot,
                containerID: container
            ))
        }

        discovered.sort { lhs, rhs in
            if lhs.isRoot != rhs.isRoot { return lhs.isRoot }
            if lhs.isLocal != rhs.isLocal { return lhs.isLocal }
            if lhs.isInternal != rhs.isInternal { return lhs.isInternal }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }

        if discovered != drives {
            drives = discovered
        }

        // If the folder we are browsing disappeared (unmounted or deleted), fall back to This PC.
        if case .folder(let url) = location, !FileManager.default.fileExists(atPath: url.path) {
            navigate(to: .thisPC)
        }
    }

    // MARK: Sidebar helpers

    /// Folders shown in the "Folders" section on the This PC page.
    var thisPCFolders: [QuickFolder] {
        favorites.filter { $0.name != "Home" }
    }

    // MARK: Opening

    func open(_ url: URL) {
        let standard = url.standardizedFileURL
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: standard.path, isDirectory: &isDirectory)
        let isPackage = (try? standard.resourceValues(forKeys: [.isPackageKey]).isPackage) ?? false
        if exists && isDirectory.boolValue && !isPackage {
            navigate(to: .folder(standard))
        } else if !NSWorkspace.shared.open(standard) {
            showError("Couldn't open \\(standard.lastPathComponent).") 
        }
    }

    func openSelection() {
        guard dialog == nil, !isBusy else { return }
        let urls = selectedURLsInOrder
        guard !urls.isEmpty else { return }
        if urls.count == 1 {
            open(urls[0])
            return
        }
        var firstFolder: URL?
        var files: [URL] = []
        for url in urls {
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            if (values?.isDirectory ?? false) && !(values?.isPackage ?? false) {
                if firstFolder == nil { firstFolder = url }
            } else {
                files.append(url)
            }
        }
        if let firstFolder {
            navigate(to: .folder(firstFolder))
        } else if !files.isEmpty {
            for file in files {
                NSWorkspace.shared.open(file)
            }
        }
    }

    func selectAllItems() {
        guard case .folder = location else { return }
        selection = Set(displayedItems.map(\.url))
    }

    // MARK: Sorting

    func sortBy(_ key: SortKey) {
        if sortKey == key {
            sortAscending.toggle()
        } else {
            sortKey = key
            sortAscending = true
        }
    }

    func setSortKey(_ key: SortKey) {
        if sortKey != key { sortKey = key }
    }

    /// Selection logic for the icon grid (supports ⌘-click and ⇧-click).
    func selectFromGrid(_ item: FileItem) {
        let flags = NSEvent.modifierFlags
        if flags.contains(.command) {
            if selection.contains(item.url) {
                selection.remove(item.url)
            } else {
                selection.insert(item.url)
            }
        } else if flags.contains(.shift), let anchor = gridAnchor,
                  let start = displayedItems.firstIndex(where: { $0.url == anchor }),
                  let end = displayedItems.firstIndex(where: { $0.url == item.url }) {
            let range = start <= end ? start...end : end...start
            selection = Set(displayedItems[range].map(\.url))
        } else {
            selection = [item.url]
            gridAnchor = item.url
        }
    }

    func copyPaths(_ urls: [URL]) {
        let text = urls.map(\.path).joined(separator: "\n")
        guard !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast(urls.count == 1 ? "Copied path" : "Copied \\(urls.count) paths")
    }

    // MARK: Clipboard

    func copySelection() {
        guard dialog == nil else { return }
        let urls = selectedURLsInOrder
        guard !urls.isEmpty else { return }
        clipboard = ClipboardPayload(urls: urls, mode: .copy)
        cutURLs = []
        showToast("Copied \\(Fmt.itemCount(urls.count))")
    }

    func cutSelection() {
        guard dialog == nil else { return }
        let urls = selectedURLsInOrder
        guard !urls.isEmpty else { return }
        clipboard = ClipboardPayload(urls: urls, mode: .move)
        cutURLs = Set(urls)
        showToast("Cut \\(Fmt.itemCount(urls.count))")
    }

    func paste() {
        guard case .folder(let destination) = location,
              let clip = clipboard,
              !clip.urls.isEmpty,
              !isBusy, dialog == nil else { return }

        let destinationURL = destination.standardizedFileURL
        let mode = clip.mode
        let sources = clip.urls
        if mode == .move { cutURLs = [] }

        performFileOperation(
            busy: mode == .copy ? "Copying…" : "Moving…",
            success: mode == .copy ? "Pasted \\(Fmt.itemCount(sources.count))" : "Moved \\(Fmt.itemCount(sources.count))"
        ) {
            var created = Set<URL>()
            for source in sources {
                guard FileManager.default.fileExists(atPath: source.path) else { continue }
                if mode == .move && source.deletingLastPathComponent().standardizedFileURL == destinationURL {
                    created.insert(source.standardizedFileURL)
                    continue
                }
                let target = Self.uniqueDestination(for: source, in: destinationURL, forceCopySuffix: mode == .copy)
                if mode == .copy {
                    try FileManager.default.copyItem(at: source, to: target)
                } else {
                    try Self.moveItem(at: source, to: target)
                }
                created.insert(target.standardizedFileURL)
            }
            return created
        }
    }

    // MARK: New folder / rename

    func beginNewFolder() {
        guard case .folder(let directory) = location, !isBusy, dialog == nil else { return }
        dialogText = Self.availableDefaultFolderName(in: directory)
        dialogError = nil
        dialog = .newFolder
    }

    func beginRename() {
        guard dialog == nil, !isBusy else { return }
        let urls = selectedURLsInOrder
        guard urls.count == 1 else { return }
        dialogText = urls[0].lastPathComponent
        dialogError = nil
        dialog = .rename(urls[0])
    }

    func closeDialog() {
        dialog = nil
        dialogText = ""
        dialogError = nil
    }

    func confirmDialog() {
        guard let dialog else { return }
        switch dialog {
        case .newFolder:
            guard case .folder(let directory) = location else { return }
            let name = dialogText.trimmingCharacters(in: .whitespacesAndNewlines)
            if let problem = Self.validate(name: name) {
                dialogError = problem
                return
            }
            let destination = directory.appendingPathComponent(name).standardizedFileURL
            if FileManager.default.fileExists(atPath: destination.path) {
                dialogError = "An item named \"\(name)\" already exists here. Choose a different name."
                return
            }
            do {
                try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: false)
                closeDialog()
                loadDirectory(directory, selecting: [destination])
                showToast("Created folder \"\(name)\"")
            } catch {
                dialogError = Self.friendlyMessage(for: error)
            }

        case .rename(let url):
            let name = dialogText.trimmingCharacters(in: .whitespacesAndNewlines)
            if name == url.lastPathComponent {
                closeDialog()
                return
            }
            if let problem = Self.validate(name: name) {
                dialogError = problem
                return
            }
            let destination = url.deletingLastPathComponent().appendingPathComponent(name).standardizedFileURL
            if FileManager.default.fileExists(atPath: destination.path) {
                dialogError = "An item named \"\(name)\" already exists here. Choose a different name."
                return
            }
            do {
                try FileManager.default.moveItem(at: url, to: destination)
                cutURLs.remove(url)
                cutURLs.remove(destination)
                closeDialog()
                if case .folder(let directory) = location {
                    loadDirectory(directory, selecting: [destination])
                }
                showToast("Renamed to \"\(name)\"")
            } catch {
                dialogError = Self.friendlyMessage(for: error)
            }

        case .info:
            break
        case .searchContains, .searchSize:
            break
        }
    }

    // MARK: File operations

    func duplicateSelection() {
        guard dialog == nil, !isBusy else { return }
        let urls = selectedURLsInOrder
        guard !urls.isEmpty, case .folder = location else { return }
        performFileOperation(busy: "Duplicating…", success: "Duplicated \\(Fmt.itemCount(urls.count))") {
            var created = Set<URL>()
            for source in urls {
                let directory = source.deletingLastPathComponent()
                let target = Self.uniqueDestination(for: source, in: directory, forceCopySuffix: true)
                try FileManager.default.copyItem(at: source, to: target)
                created.insert(target.standardizedFileURL)
            }
            return created
        }
    }

    func trashSelection() {
        guard dialog == nil, !isBusy else { return }
        let urls = selectedURLsInOrder
        guard !urls.isEmpty else { return }
        cutURLs.subtract(urls)
        performFileOperation(
            busy: "Moving to Trash…",
            success: "Moved \\(Fmt.itemCount(urls.count)) to Trash"
        ) {
            for url in urls {
                try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            }
            return []
        }
    }

    func importDropped(_ urls: [URL], into folder: URL? = nil) -> Bool {
        guard !isBusy, dialog == nil else { return false }
        let destination: URL
        if let folder {
            destination = folder.standardizedFileURL
        } else if case .folder(let current) = location {
            destination = current.standardizedFileURL
        } else {
            return false
        }

        let sources = urls.map(\.standardizedFileURL).filter { source in
            guard FileManager.default.fileExists(atPath: source.path) else { return false }
            let sourcePath = source.path
            let destinationPath = destination.path
            if sourcePath == destinationPath { return false }
            if destinationPath.hasPrefix(sourcePath == "/" ? "/" : sourcePath + "/") { return false }
            return true
        }
        guard !sources.isEmpty else { return false }

        performFileOperation(busy: "Moving…", success: "Moved \\(Fmt.itemCount(sources.count))") {
            var created = Set<URL>()
            for source in sources {
                if source.deletingLastPathComponent().standardizedFileURL == destination { continue }
                let target = Self.uniqueDestination(for: source, in: destination)
                try Self.moveItem(at: source, to: target)
                created.insert(target.standardizedFileURL)
            }
            return created
        }
        return true
    }

    private func performFileOperation(busy: String, success: String?, work: @escaping () throws -> Set<URL>?) {
        guard !isBusy else { return }
        isBusy = true
        busyMessage = busy

        Task { [weak self] in
            let result: Result<Set<URL>?, Error> = await Task.detached(priority: .userInitiated) {
                do {
                    return .success(try work())
                } catch {
                    return .failure(error)
                }
            }.value

            guard let self else { return }
            self.isBusy = false
            self.busyMessage = nil
            self.cutURLs = self.cutURLs.filter { FileManager.default.fileExists(atPath: $0.path) }

            switch result {
            case .success(let created):
                if let success { self.showToast(success) }
                self.refreshDrives()
                if case .folder(let current) = self.location {
                    self.loadDirectory(current, selecting: created ?? self.selection)
                }
            case .failure(let error):
                self.showError(Self.friendlyMessage(for: error))
                if case .folder(let current) = self.location {
                    self.loadDirectory(current, selecting: self.selection)
                }
            }
        }
    }

    // MARK: Info / Finder / Terminal / Eject

    func showInfo(for url: URL) {
        guard !isBusy, dialog == nil else { return }
        dialogError = nil
        dialog = .info(url.standardizedFileURL)
    }

    func infoForSelection() {
        guard let first = selectedURLsInOrder.first else { return }
        showInfo(for: first)
    }

    func revealInFinder() {
        let urls = selectedURLsInOrder
        if !urls.isEmpty {
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        } else if case .folder(let url) = location {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    func openInTerminal(_ target: URL? = nil) {
        let terminal = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
        guard FileManager.default.fileExists(atPath: terminal.path) else {
            showError("The Terminal app couldn't be found.")
            return
        }
        let folder: URL
        if let target {
            folder = target
        } else if case .folder(let current) = location {
            folder = current
        } else {
            return
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open([folder], withApplicationAt: terminal, configuration: configuration) { [weak self] _, error in
            if let error {
                Task { @MainActor in self?.showError(error.localizedDescription) }
            }
        }
    }

    func eject(_ drive: Drive) {
        guard drive.isEjectableDrive, !isBusy else { return }
        let wasInside = currentDrive?.id == drive.id
        do {
            try NSWorkspace.shared.unmountAndEjectDevice(at: drive.url)
            showToast("Ejected \"\(drive.name)\"")
            refreshDrives()
            if wasInside && !drives.contains(where: { $0.id == drive.id }) {
                navigate(to: .thisPC)
            }
        } catch {
            showError("Couldn't eject \"\(drive.name)\". It may be in use by another app.")
        }
    }

    // MARK: Messages

    func showToast(_ message: String) {
        toast = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.6))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    func showError(_ message: String) {
        errorMessage = message
        errorTask?.cancel()
        errorTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            self?.errorMessage = nil
        }
    }

    // MARK: Keyboard handling

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return MainActor.assumeIsolated {
                self.handleKeyEvent(event) ? nil : event
            }
        }
    }

    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        // Never interfere with modal sheets or text editing.
        if dialog != nil { return false }
        if let responder = NSApp.keyWindow?.firstResponder, responder is NSTextView { return false }

        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let characters = (event.charactersIgnoringModifiers ?? "").lowercased()

        if modifiers == [.command] {
            switch characters {
            case "c": copySelection(); return true
            case "x": cutSelection(); return true
            case "v": paste(); return true
            case "a": selectAllItems(); return true
            case "d": duplicateSelection(); return true
            default: break
            }
        }

        switch event.keyCode {
        case 51, 117: // Delete / Forward Delete
            if modifiers.isEmpty || modifiers == [.command] {
                trashSelection()
                return true
            }
        case 36: // Return = rename, like Finder
            if modifiers.isEmpty {
                beginRename()
                return true
            }
        case 53: // Escape clears the selection
            if modifiers.isEmpty && !selection.isEmpty {
                selection = []
                return true
            }
        default:
            break
        }
        return false
    }

    // MARK: Workspace notifications

    private func installWorkspaceObservers() {
        let center = NSWorkspace.shared.notificationCenter
        let names: [Notification.Name] = [
            NSWorkspace.didMountNotification,
            NSWorkspace.didUnmountNotification,
            NSWorkspace.didRenameVolumeNotification
        ]
        for name in names {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshDrives()
                }
            }
            workspaceObservers.append(token)
        }
    }

    // MARK: Helpers

    nonisolated static func validate(name: String) -> String? {
        if name.isEmpty { return "The name can't be empty." }
        if name.contains("/") || name.contains(":") { return "The name can't contain '/' or ':'." }
        if name == "." || name == ".." { return "That name is reserved. Choose another name." }
        return nil
    }

    nonisolated static func availableDefaultFolderName(in directory: URL) -> String {
        let fm = FileManager.default
        let base = "untitled folder"
        var candidate = base
        var counter = 2
        while fm.fileExists(atPath: directory.appendingPathComponent(candidate).path) {
            candidate = "\(base) \(counter)"
            counter += 1
        }
        return candidate
    }

    /// Returns a non-existing URL inside `directory` for moving/copying `source`.
    nonisolated static func uniqueDestination(for source: URL, in directory: URL, forceCopySuffix: Bool = false) -> URL {
        let fm = FileManager.default
        let original = directory.appendingPathComponent(source.lastPathComponent).standardizedFileURL
        if !forceCopySuffix && !fm.fileExists(atPath: original.path) {
            return original
        }

        var isDirectory: ObjCBool = false
        fm.fileExists(atPath: source.path, isDirectory: &isDirectory)
        let wholeName = source.lastPathComponent
        let base: String
        let ext: String
        if isDirectory.boolValue {
            base = wholeName
            ext = ""
        } else {
            base = (wholeName as NSString).deletingPathExtension
            ext = (wholeName as NSString).pathExtension
        }
        let resolvedBase = base.isEmpty ? wholeName : base

        func candidate(_ suffix: String) -> URL {
            let name = resolvedBase + suffix + (ext.isEmpty ? "" : "." + ext)
            return directory.appendingPathComponent(name).standardizedFileURL
        }

        let first = candidate(" copy")
        if !fm.fileExists(atPath: first.path) { return first }
        var counter = 2
        while counter < 10_000 {
            let next = candidate(" copy \(counter)")
            if !fm.fileExists(atPath: next.path) { return next }
            counter += 1
        }
        return candidate(" copy \(UUID().uuidString.prefix(6))")
    }

    nonisolated static func moveItem(at source: URL, to destination: URL) throws {
        let fm = FileManager.default
        do {
            try fm.moveItem(at: source, to: destination)
        } catch {
            // Cross-volume moves can fail with moveItem; fall back to copy + remove.
            if fm.fileExists(atPath: source.path) && !fm.fileExists(atPath: destination.path) {
                do {
                    try fm.copyItem(at: source, to: destination)
                    try? fm.removeItem(at: source)
                    return
                } catch {
                    // If the copy failed halfway, clean up the partial destination.
                    try? fm.removeItem(at: destination)
                    throw error
                }
            }
            throw error
        }
    }

    nonisolated static func friendlyMessage(for error: Error, url: URL? = nil) -> String {
        let nsError = error as NSError
        let target = url?.lastPathComponent ?? ""
        if nsError.domain == NSCocoaErrorDomain {
            switch nsError.code {
            case NSFileReadNoPermissionError, NSFileWriteNoPermissionError:
                if target.isEmpty {
                    return "You don't have permission to access this location. Grant access in System Settings › Privacy & Security."
                }
                return "You don't have permission to access \"\(target)\". Grant access in System Settings › Privacy & Security."
            case NSFileNoSuchFileError:
                return target.isEmpty ? "The item can't be found. It may have been moved or deleted." : "\"\(target)\" can't be found. It may have been moved or deleted."
            case NSFileWriteFileExistsError:
                return "An item with the same name already exists."
            case NSFileWriteVolumeReadOnlyError:
                return "The volume is read-only."
            default:
                break
            }
        }
        return error.localizedDescription
    }

    // MARK: Recent folders

    private func loadRecentURLs() {
        guard let data = UserDefaults.standard.data(forKey: "recentURLs"),
              let urls = try? JSONDecoder().decode([URL].self, from: data) else {
            return
        }
        recentURLs = urls
    }

    private func saveRecentURLs() {
        guard let data = try? JSONEncoder().encode(recentURLs) else { return }
        UserDefaults.standard.set(data, forKey: "recentURLs")
    }

    func addRecentURL(_ url: URL) {
        let standard = url.standardizedFileURL
        recentURLs.removeAll(where: { $0.path == standard.path })
        recentURLs.insert(standard, at: 0)
        if recentURLs.count > 10 { recentURLs.removeLast() }
        saveRecentURLs()
    }

    func removeRecentURL(_ url: URL) {
        recentURLs.removeAll(where: { $0.path == url.standardizedFileURL.path })
        saveRecentURLs()
    }
}
