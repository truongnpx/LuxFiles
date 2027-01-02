import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Search bar

struct SearchBarView: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    @FocusState.Binding var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(appState.activeSearch == nil ? Color.secondary : Color.appSelection)
            TextField("Search", text: $appState.searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($focused)
                .onSubmit {
                    appState.commitSearch()
                }
            if !appState.searchText.isEmpty {
                Button {
                    appState.searchText = ""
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
                .fill(Color.primary.opacity(appState.activeSearch == nil ? 0.06 : 0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(appState.activeSearch == nil ? Color.primary.opacity(0.07) : Color.appSelection.opacity(0.75), lineWidth: 1)
        )
        .opacity(appState.isFolderLocation ? 1 : 0.55)
        .onExitCommand {
            if appState.searchText.isEmpty {
                focused = false
            } else {
                appState.searchText = ""
            }
        }
    }
}

// MARK: - Filter chips

struct SearchFilterBar: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Search")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
                FilterChip(title: "Name", isOn: !appState.searchFilter.text.isEmpty) {
                    appState.searchFilter.text = ""
                    appState.startSearch()
                }
                FilterChip(title: "Type", isOn: !appState.searchFilter.fileTypes.isEmpty) {
                    appState.showTypePicker = true
                }
                FilterChip(title: "Contains", isOn: !appState.searchFilter.containsKey.isEmpty) {
                    appState.openSearchFilterSheet("contains")
                }
                FilterChip(title: "Folder", isOn: appState.searchFilter.isDirectory) {
                    appState.searchFilter.isDirectory.toggle()
                    appState.startSearch()
                }
                FilterChip(title: "Size", isOn: appState.searchFilter.hasSize) {
                    appState.openSearchFilterSheet("size")
                }
                Spacer(minLength: 0)
            }

            if !appState.searchFilter.fileTypes.isEmpty {
                HStack(spacing: 6) {
                    ForEach(appState.searchFilter.fileTypes, id: \.self) { token in
                        chipText("type \(token)", remove: {
                            appState.searchFilter.fileTypes.removeAll { $0 == token }
                            appState.startSearch()
                        })
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, 4)
            }

            if !appState.searchFilter.containsKey.isEmpty {
                HStack(spacing: 6) {
                    chipText("contains “\(appState.searchFilter.containsKey)”", remove: {
                        appState.searchFilter.containsKey = ""
                        appState.startSearch()
                    })
                    Spacer(minLength: 0)
                }
                .padding(.leading, 4)
            }

            if appState.searchFilter.hasSize {
                HStack(spacing: 6) {
                    chipText("size \(Fmt.bytes(appState.searchFilter.sizeMin, decimals: false))–\(Fmt.bytes(appState.searchFilter.sizeMax, decimals: false))", remove: {
                        appState.searchFilter.hasSize = false
                        appState.startSearch()
                    })
                    Spacer(minLength: 0)
                }
                .padding(.leading, 4)
            }

            if appState.isFolderLocation, appState.activeSearch != nil {
                HStack(spacing: 6) {
                    Button {
                        appState.searchRecursive.toggle()
                        appState.startSearch()
                    } label: {
                        Label(appState.searchRecursive ? "Include subfolders: on" : "Include subfolders: off",
                              systemImage: appState.searchRecursive ? "folder.fill.badge.plus" : "folder")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .buttonStyle(.borderless)
                    .help("Search this folder only, or the whole folder tree")

                    Spacer(minLength: 0)
                }
                .padding(.leading, 4)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color.primary.opacity(0.035))
    }

    @ViewBuilder
    private func chipText(_ text: String, remove: @escaping () -> Void) -> some View {
        HStack(spacing: 4) {
            Text(text)
                .font(.system(size: 11.5, weight: .medium))
                .lineLimit(1)
            Button(action: remove) {
                Image(systemName: "xmark")
                    .font(.system(size: 7.5, weight: .bold))
                    .frame(width: 12, height: 12)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.secondary)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Capsule(style: .continuous).fill(Color.appSelection.opacity(0.16)))
        .overlay(Capsule(style: .continuous).strokeBorder(Color.appSelection.opacity(0.35), lineWidth: 1))
        .help("Click the x to remove this filter")
    }

    private struct FilterChip: View {
        let title: String
        let isOn: Bool
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                HStack(spacing: 4) {
                    Image(systemName: isOn ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                        .font(.system(size: 11))
                    Text(title)
                        .font(.system(size: 11.5, weight: isOn ? .semibold : .medium))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule(style: .continuous)
                        .fill(isOn ? Color.appSelection.opacity(0.16) : Color.primary.opacity(0.06))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(isOn ? Color.appSelection.opacity(0.45) : Color.primary.opacity(0.10), lineWidth: 1)
                )
                .foregroundStyle(isOn ? Color.appSelection : Color.secondary)
            }
            .buttonStyle(.plain)
            .help("Turn this search filter on or off")
        }
    }
}

// MARK: - Type picker

struct FileTypePicker: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    var body: some View {
        Menu {
            ForEach(Self.suggestedTypes, id: \.identifier) { type in
                Button {
                    add(token: type.identifier)
                } label: {
                    Label("\(type.preferredFilenameExtension?.uppercased() ?? type.identifier) — \(type.localizedDescription ?? type.identifier)",
                          systemImage: "doc.text")
                }
            }
            Divider()
            Button("Clear types") {
                appState.searchFilter.fileTypes = []
                appState.startSearch()
            }
        } label: {
            Label("File type", systemImage: "doc")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help("Filter by file type")
    }

    private static let suggestedTypes: [UTType] = [
        .plainText, .commaSeparatedText, .json, .xml, .html, .rtf, .pdf,
        .image, .movie, .audio, .zip, .folder, .application, .spreadsheet, .presentation
    ]

    private func add(token: String) {
        var filter = appState.searchFilter
        if !filter.fileTypes.contains(token) { filter.fileTypes.append(token) }
        appState.searchFilter = filter
        appState.startSearch()
    }
}

// MARK: - Results

struct SearchResultsView: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.7)
            if appState.isSearching {
                loading
            } else if let error = appState.searchError {
                errorView(error)
            } else if appState.searchResults.isEmpty {
                empty
            } else {
                resultsList
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Color.appSelection)
            Text(appState.searchFilter.summary)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .truncationMode(.tail)
            if appState.searchRecursive {
                Text("all subfolders")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text("\(Fmt.itemCount(appState.searchResults.count))")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule(style: .continuous).fill(Color.primary.opacity(0.07)))
            if appState.searchTruncated {
                Text("limit reached")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 36)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var loading: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Searching…")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func errorView(_ message: String) -> some View {
        CenteredMessage(
            title: "Search failed",
            message: message
        ) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Color.usageCritical)
        }
    }

    private var empty: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.secondary)
            Text("Nothing matches this search")
                .font(.system(size: 15, weight: .semibold))
            Text("Try a shorter word, or turn off one of the filters.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button("Clear search") {
                appState.resetSearch()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var resultsList: some View {
        List(appState.searchResults, id: \.url, selection: $appState.selection) { item in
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
}

// MARK: - Prompts

struct SearchContentPrompt: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Search inside files")
                .font(.system(size: 15, weight: .semibold))
            Text("Type a word or a short phrase. Only files that contain it are shown.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
            TextField("e.g. invoice, 2024, password", text: $appState.contentPrompt)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .onSubmit(apply)
            HStack(spacing: 8) {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Search") { apply() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(appState.contentPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(18)
        .frame(width: 380)
    }

    private func apply() {
        appState.searchFilter.containsKey = appState.contentPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        appState.contentPrompt = ""
        appState.startSearch()
        dismiss()
    }
}

struct SearchSizePrompt: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Search by size")
                .font(.system(size: 15, weight: .semibold))
            Text("Show only files larger than the lower number and smaller than the higher one.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                Picker("", selection: $appState.sizeMinUnit) {
                    ForEach(SizeUnit.allCases, id: \.self) { unit in
                        Text(unit.label).tag(unit)
                    }
                }
                .frame(width: 110)
                .labelsHidden()
                TextField("From", text: $appState.sizeMinText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 100)
                Text("to")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Picker("", selection: $appState.sizeMaxUnit) {
                    ForEach(SizeUnit.allCases, id: \.self) { unit in
                        Text(unit.label).tag(unit)
                    }
                }
                .frame(width: 110)
                .labelsHidden()
                TextField("To", text: $appState.sizeMaxText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 100)
            }

            HStack(spacing: 8) {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Search") { apply() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!parsedSizeOK)
            }
        }
        .padding(18)
        .frame(width: 380)
    }

    private var parsedSizeOK: Bool {
        guard let min = Int64(appState.sizeMinText), let max = Int64(appState.sizeMaxText) else { return false }
        return min >= 0 && max >= min
    }

    private func apply() {
        guard parsedSizeOK,
              let min = Int64(appState.sizeMinText),
              let max = Int64(appState.sizeMaxText) else { return }
        let factor = appState.sizeMinUnit.factor
        appState.searchFilter.hasSize = true
        appState.searchFilter.sizeMin = min * factor
        appState.searchFilter.sizeMax = max * factor
        dismiss()
        appState.startSearch()
    }
}

enum SizeUnit: String, CaseIterable, Identifiable {
    case bytes, KB, MB, GB

    var id: String { rawValue }

    var label: String {
        switch self {
        case .bytes: return "Bytes"
        case .KB: return "KB"
        case .MB: return "MB"
        case .GB: return "GB"
        }
    }

    var factor: Int64 {
        switch self {
        case .bytes: return 1
        case .KB: return 1_000
        case .MB: return 1_000_000
        case .GB: return 1_000_000_000
        }
    }
}

// MARK: - Drop overlay for the search results

struct SearchDropOverlay: View {
    var body: some View {
        ZStack {
            Color.appSelection.opacity(0.06)
            VStack(spacing: 10) {
                Image(systemName: "arrow.down.doc.fill")
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(Color.appSelection)
                Text("Drop to move items into this folder")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.appSelection)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.regularMaterial))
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