import SwiftUI
import AppKit

// MARK: - Breadcrumbs

struct Breadcrumb: Identifiable {
    let id: String
    let title: String
    let destination: Location?
    let symbol: String
    let tint: Color
}

extension AppState {
    var breadcrumbs: [Breadcrumb] {
        switch location {
        case .thisPC:
            return [Breadcrumb(id: "pc", title: "This PC", destination: nil, symbol: "desktopcomputer", tint: .appSelection)]
        case .folder(let url):
            var result: [Breadcrumb] = [
                Breadcrumb(id: "pc", title: "This PC", destination: .thisPC, symbol: "desktopcomputer", tint: .appSelection)
            ]
            let target = url.standardizedFileURL
            let drive = bestDrive(containing: target)
            let root = URL(fileURLWithPath: "/")
            let startURL = drive?.url ?? root
            let startTitle = drive?.name ?? (target.path == "/" ? "Macintosh HD" : target.lastPathComponent)
            let startSymbol = drive?.symbolName ?? "internaldrive"
            let startTint = drive?.tint ?? .usageNormal
            result.append(
                Breadcrumb(
                    id: "drive:" + startURL.path,
                    title: startTitle,
                    destination: .folder(startURL),
                    symbol: startSymbol,
                    tint: startTint
                )
            )

            let startComponents = startURL.pathComponents
            let targetComponents = target.pathComponents
            if targetComponents.count > startComponents.count {
                var running = startURL
                for component in targetComponents[startComponents.count...] {
                    running.appendPathComponent(component)
                    let standardized = running.standardizedFileURL
                    result.append(
                        Breadcrumb(
                            id: "p:" + standardized.path,
                            title: component,
                            destination: .folder(standardized),
                            symbol: "folder.fill",
                            tint: Color(red: 0.45, green: 0.56, blue: 0.80)
                        )
                    )
                }
            }

            if let last = result.last {
                result[result.count - 1] = Breadcrumb(
                    id: last.id,
                    title: last.title,
                    destination: nil,
                    symbol: last.symbol,
                    tint: last.tint
                )
            }
            return result
        }
    }
}

struct BreadcrumbView: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    var body: some View {
        let crumbs = state.breadcrumbs
        HStack(spacing: 1) {
            if crumbs.count <= 5 {
                ForEach(Array(crumbs.enumerated()), id: \.element.id) { index, crumb in
                    if index > 0 { separator }
                    CrumbButton(crumb: crumb, isCurrent: crumb.destination == nil)
                }
            } else {
                let first = crumbs[0]
                let hidden = Array(crumbs[1..<(crumbs.count - 2)])
                let tail = Array(crumbs[(crumbs.count - 2)...])
                CrumbButton(crumb: first, isCurrent: false)
                separator
                Menu {
                    ForEach(hidden) { crumb in
                        Button {
                            if let destination = crumb.destination { state.navigate(to: destination) }
                        } label: {
                            Label(crumb.title, systemImage: crumb.symbol)
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 11, weight: .bold))
                        .frame(width: 24, height: 22)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Show hidden path segments")
                ForEach(tail) { crumb in
                    separator
                    CrumbButton(crumb: crumb, isCurrent: crumb.destination == nil)
                }
            }
        }
        .frame(height: 28)
    }

    private var separator: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 8.5, weight: .semibold))
            .foregroundStyle(Color.secondary.opacity(0.6))
            .frame(width: 10)
    }
}

private struct CrumbButton: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    let crumb: Breadcrumb
    let isCurrent: Bool
    private var _hovering = State(initialValue: false)
    private var hovering: Bool {
        get { _hovering.wrappedValue }
        nonmutating set { _hovering.wrappedValue = newValue }
    }

    var body: some View {
        if let destination = crumb.destination {
            Button {
                state.navigate(to: destination)
            } label: {
                label
                    .padding(.horizontal, 6)
                    .frame(height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(hovering ? Color.primary.opacity(0.08) : Color.clear)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .help(crumb.title)
        } else {
            label
                .padding(.horizontal, 6)
                .frame(height: 24)
        }
    }

    private var label: some View {
        HStack(spacing: 5) {
            Image(systemName: crumb.symbol)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(isCurrent ? Color.appSelection : crumb.tint.opacity(0.95))
                .frame(width: 15)
            Text(crumb.title)
                .font(.system(size: 12.5, weight: isCurrent ? .semibold : .regular))
                .foregroundStyle(isCurrent ? Color.primary : Color.primary.opacity(0.82))
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}

// MARK: - Address bar

struct AddressBar: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 2) {
                BreadcrumbView()
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 5)
            .frame(height: 30)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
            )

            Button {
                state.beginNewFolder()
            } label: {
                Label("New Folder", systemImage: "folder.badge.plus")
                    .font(.system(size: 12.5, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .tint(Color.appSelection)
            .disabled(!state.canCreateFolder)
            .help("New Folder (⇧⌘N)")

            SortMenu()

            Button {
                state.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12.5, weight: .medium))
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("Refresh (⌘R)")
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

struct SortMenu: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    var body: some View {
        Menu {
            ForEach(SortKey.allCases) { key in
                Button {
                    state.setSortKey(key)
                } label: {
                    if state.sortKey == key {
                        Label(key.title, systemImage: "checkmark")
                    } else {
                        Text(key.title)
                    }
                }
            }
            Divider()
            Button {
                state.sortAscending = true
            } label: {
                if state.sortAscending {
                    Label("Ascending", systemImage: "checkmark")
                } else {
                    Text("Ascending")
                }
            }
            Button {
                state.sortAscending = false
            } label: {
                if !state.sortAscending {
                    Label("Descending", systemImage: "checkmark")
                } else {
                    Text("Descending")
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 11, weight: .semibold))
                Text("Sort: \(state.sortKey.title)")
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(.primary)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help("Sort items")
    }
}

// MARK: - Status bar

struct StatusBar: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    var body: some View {
        HStack(spacing: 7) {
            if state.isBusy {
                ProgressView()
                    .controlSize(.mini)
                Text(state.busyMessage ?? "Working…")
            } else {
                switch state.location {
                case .thisPC:
                    Text(Fmt.driveCount(state.drives.count))
                    let summary = state.storageSummary
                    if summary.total > 0 {
                        Text("•").foregroundStyle(.tertiary)
                        Text("\(Fmt.bytes(summary.free)) free of \(Fmt.bytes(summary.total))")
                    }
                case .folder:
                    Text(Fmt.itemCount(state.displayedItems.count))
                    if state.selectedCount > 0 {
                        Text("•").foregroundStyle(.tertiary)
                        Text("\(state.selectedCount) selected")
                    }
                    if !state.searchText.isEmpty {
                        Text("•").foregroundStyle(.tertiary)
                        Text("Search results")
                    }
                }
            }

            Spacer(minLength: 12)

            if state.isBusy {
                EmptyView()
            } else if case .folder = state.location, let drive = state.currentDrive {
                Text(drive.name)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                CapacityBar(
                    fraction: drive.usedFraction,
                    tint: usageColor(for: drive.usedFraction),
                    height: 5
                )
                .frame(width: 62)
                Text("\(Fmt.bytes(drive.free)) free of \(Fmt.bytes(drive.total))")
                    .lineLimit(1)
            }
        }
        .font(.system(size: 11.5))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .frame(height: 28)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
