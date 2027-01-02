import SwiftUI
import AppKit

struct FileBrowserView: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
                .ignoresSafeArea()
            content
            if appState.isDropTargeted {
                dropOverlay
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if appState.isSearchActive {
            searchContent
        } else if state.isLoading {
            VStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text("Loading…")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = state.loadError {
            errorView(error)
        } else if state.displayedItems.isEmpty {
            emptyView
        } else {
            switch state.viewMode {
            case .list:
                listView
            case .grid:
                gridView
            }
        }
    }

    // MARK: Search results

    private var searchContent: some View {
        VStack(spacing: 0) {
            SearchFilterBar()
            Divider().opacity(0.7)
            SearchResultsView()
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .top) {
            if let errorMessage = appState.searchError {
                Text(errorMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.usageCritical)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.usageCritical.opacity(0.10)))
                    .padding(.top, 8)
            }
        }
    }

    // MARK: List

    private var listView: some View {
        VStack(spacing: 0) {
            ListHeader()
            Divider().opacity(0.7)
            List(state.displayedItems, id: \.url, selection: $appState.selection) { item in
                FileRow(item: item)
                    .onTapGesture(count: 2) {
                        appState.open(item.url)
                    }
                    .onDrag {
                        NSItemProvider(object: item.url as NSURL)
                    }
                    .dropDestination(for: URL.self) { urls, _ in
                        guard item.isBrowsableDirectory else { return false }
                        return appState.importDropped(urls, into: item.url)
                    }
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, Column.rowHeight)
            .tint(Color.appSelection)
            .contextMenu(forSelectionType: URL.self) { urls in
                SelectionMenu(urls: urls)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: Grid

    private var gridView: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 104, maximum: 132), spacing: 10, alignment: .top)],
                alignment: .leading,
                spacing: 14
            ) {
                ForEach(state.displayedItems) { item in
                    FileGridTile(item: item)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .contextMenu {
            SelectionMenu(urls: [])
        }
    }

    // MARK: States

    private var emptyView: some View {
        Group {
            if !appState.searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                CenteredMessage(
                    title: "No results for “\(appState.searchText)”",
                    message: "Check the spelling or try a different search term."
                ) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(.secondary)
                }
            } else {
                CenteredMessage(
                    title: "This folder is empty",
                    message: "Drag files here, or use New Folder to create something."
                ) {
                    Image(systemName: "folder")
                        .font(.system(size: 38, weight: .light))
                        .foregroundStyle(Color.appSelection.opacity(0.75))
                }
            }
        }
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.usageCritical.opacity(0.12))
                    .frame(width: 64, height: 64)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(Color.usageCritical)
            }
            Text("Can’t open this folder")
                .font(.system(size: 16, weight: .semibold))
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 430)
                .textSelection(.enabled)
            HStack(spacing: 10) {
                Button("Try Again") {
                    state.refresh()
                }
                if case .folder(let url) = state.location {
                    Button("Reveal in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    }
                }
            }
            .padding(.top, 4)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var dropOverlay: some View {
        ZStack {
            Color.appSelection.opacity(0.06)
            VStack(spacing: 10) {
                Image(systemName: "arrow.down.doc.fill")
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(Color.appSelection)
                Text("Drop to move items here")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.appSelection)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.regularMaterial)
            )
            .shadow(color: .black.opacity(0.15), radius: 16, y: 6)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.appSelection, style: StrokeStyle(lineWidth: 2.5, dash: [9, 6]))
                .padding(8)
        )
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}

// MARK: - List header

struct ListHeader: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    var body: some View {
        HStack(spacing: 0) {
            headerButton("Name", key: .name, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 14)
            headerButton("Date modified", key: .dateModified, alignment: .leading)
                .frame(width: Column.date, alignment: .leading)
            headerButton("Size", key: .size, alignment: .trailing)
                .frame(width: Column.size, alignment: .trailing)
                .padding(.trailing, 14)
            headerButton("Kind", key: .kind, alignment: .leading)
                .frame(width: Column.kind, alignment: .leading)
                .padding(.trailing, 12)
        }
        .frame(height: 28)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func headerButton(_ title: String, key: SortKey, alignment: Alignment) -> some View {
        Button {
            state.sortBy(key)
        } label: {
            HStack(spacing: 4) {
                Text(title)
                if state.sortKey == key {
                    Image(systemName: state.sortAscending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Color.appSelection)
                }
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(state.sortKey == key ? Color.primary : Color.secondary)
            .frame(maxWidth: .infinity, alignment: alignment)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Sort by \(title)")
    }
}

// MARK: - List row

struct FileRow: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    let item: FileItem

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 7) {
                FileThumbnailView(item: item, size: 18, maxWidth: 22)
                Text(item.displayName)
                    .font(.system(size: 13))
                    .foregroundStyle(item.isHidden ? Color.secondary : Color.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if item.isSymbolicLink {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, 14)
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(dateText)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: Column.date, alignment: .leading)

            Text(item.sizeText)
                .font(.system(size: 12))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: Column.size, alignment: .trailing)
                .padding(.trailing, 14)

            Text(item.displayKind)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: Column.kind, alignment: .leading)
                .padding(.trailing, 12)
        }
        .frame(height: Column.rowHeight)
        .opacity(state.cutURLs.contains(item.url) ? 0.42 : 1)
        .contentShape(Rectangle())
        .help(tooltip)
    }

    private var dateText: String {
        item.modificationDate.map(Fmt.listDate) ?? "—"
    }

    private var tooltip: String {
        if item.isSymbolicLink { return item.url.path + " (symbolic link)" }
        return item.url.path
    }
}

// MARK: - Grid tile

struct FileGridTile: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    let item: FileItem
    private var _hovering = State(initialValue: false)
    private var hovering: Bool {
        get { _hovering.wrappedValue }
        nonmutating set { _hovering.wrappedValue = newValue }
    }

    private var isSelected: Bool {
        appState.selection.contains(item.url)
    }

    private var menuTargets: Set<URL> {
        if isSelected && appState.selection.count > 1 { return appState.selection }
        return [item.url]
    }

    var body: some View {
        VStack(spacing: 7) {
            FileThumbnailView(item: item, size: 52, maxWidth: 92)
                .frame(height: 54)
            Text(item.displayName)
                .font(.system(size: 12))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .truncationMode(.middle)
                .foregroundStyle(item.isHidden ? Color.secondary : Color.primary)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    isSelected
                        ? Color.appSelection.opacity(0.18)
                        : (hovering ? Color.primary.opacity(0.055) : Color.clear)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isSelected ? Color.appSelection.opacity(0.75) : Color.clear, lineWidth: 1.5)
        )
        .opacity(state.cutURLs.contains(item.url) ? 0.45 : 1)
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) {
            appState.open(item.url)
        }
        .onTapGesture {
            state.selectFromGrid(item)
        }
        .onDrag {
            NSItemProvider(object: item.url as NSURL)
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard item.isBrowsableDirectory else { return false }
            return appState.importDropped(urls, into: item.url)
        }
        .contextMenu {
            SelectionMenu(urls: menuTargets)
        }
        .help(item.url.path)
    }
}

// MARK: - Context menu

struct SelectionMenu: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    let urls: Set<URL>

    var body: some View {
        if urls.isEmpty {
            backgroundItems
        } else {
            itemItems
        }
    }

    private var orderedURLs: [URL] {
        state.displayedItems.filter { urls.contains($0.url) }.map(\.url)
    }

    @ViewBuilder
    private var itemItems: some View {
        let ordered = orderedURLs.isEmpty ? Array(urls) : orderedURLs
        let single = ordered.count == 1 ? ordered[0] : nil

        Button(ordered.count == 1 ? "Open" : "Open \(ordered.count) Items") {
            appState.selection = urls
            state.openSelection()
        }
        if let single {
            Button("Get Info") {
                appState.selection = [single]
                state.showInfo(for: single)
            }
            Button("Rename") {
                appState.selection = [single]
                state.beginRename()
            }
        }
        Divider()
        Button("Copy") {
            appState.selection = urls
            state.copySelection()
        }
        Button("Cut") {
            appState.selection = urls
            state.cutSelection()
        }
        Button("Paste") {
            state.paste()
        }
        .disabled(!state.canPaste)
        Button("Duplicate") {
            appState.selection = urls
            state.duplicateSelection()
        }
        Divider()
        if let single, Self.isDirectory(single) {
            Button("Open in Terminal") {
                state.openInTerminal(single)
            }
        }
        if let single {
            Button("Copy Path") {
                state.copyPaths([single])
            }
        }
        Button("Reveal in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting(ordered)
        }
        Divider()
        Button("Move to Trash", role: .destructive) {
            appState.selection = urls
            state.trashSelection()
        }
    }

    @ViewBuilder
    private var backgroundItems: some View {
        Button("New Folder") {
            state.beginNewFolder()
        }
        .disabled(!state.canCreateFolder)
        Button("Paste") {
            state.paste()
        }
        .disabled(!state.canPaste)
        Divider()
        Button("Select All") {
            state.selectAllItems()
        }
        Button(state.showHidden ? "Hide Hidden Files" : "Show Hidden Files") {
            state.showHidden.toggle()
        }
        Divider()
        Button("Refresh") {
            state.refresh()
        }
        if case .folder = state.location {
            Button("Reveal in Finder") {
                state.revealInFinder()
            }
            Button("Open in Terminal") {
                state.openInTerminal()
            }
            Button("Copy Path") {
                if case .folder(let url) = state.location {
                    state.copyPaths([url])
                }
            }
        }
    }

    private static func isDirectory(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return false }
        let isPackage = (try? url.resourceValues(forKeys: [.isPackageKey]).isPackage) ?? false
        return isDirectory.boolValue && !isPackage
    }
}
