import SwiftUI
import AppKit

struct SidebarView: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    var body: some View {
        ZStack {
            VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    SidebarRow(
                        symbol: "desktopcomputer",
                        tint: Color(red: 0.14, green: 0.44, blue: 0.98),
                        title: "This PC",
                        subtitle: nil,
                        isSelected: state.location == .thisPC,
                        capacity: nil
                    ) {
                        state.navigate(to: .thisPC)
                    }
                    .padding(.bottom, 2)

                    sectionHeader("Quick Access")
                    ForEach(state.favorites) { favorite in
                        SidebarRow(
                            symbol: favorite.symbol,
                            tint: favorite.tint,
                            title: favorite.name,
                            subtitle: nil,
                            isSelected: state.isFavoriteSelected(favorite),
                            capacity: nil
                        ) {
                            state.open(favorite.url)
                        }
                        .contextMenu {
                            Button("Open") { state.open(favorite.url) }
                            Button("Show in Finder") {
                                NSWorkspace.shared.activateFileViewerSelecting([favorite.url])
                            }
                        }
                    }

                    if !state.recentURLs.isEmpty {
                        sectionHeader("Recent")
                        ForEach(state.recentURLs, id: \.path) { url in
                            SidebarRow(
                                symbol: "clock.fill",
                                tint: Color.secondary,
                                title: url.lastPathComponent,
                                subtitle: url.path,
                                isSelected: false,
                                capacity: nil
                            ) {
                                state.open(url)
                            }
                            .contextMenu {
                                Button("Open") { state.open(url) }
                                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                                Divider()
                                Button("Remove from Recent") { state.removeRecentURL(url) }
                            }
                        }
                    }

                    sectionHeader("Devices and drives")
                    if state.drives.isEmpty {
                        Text("No drives found")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                    } else {
                        ForEach(state.drives) { drive in
                            let atRoot: Bool = {
                                if case .folder(let url) = state.location { return url.path == drive.url.path }
                                return false
                            }()
                            let isCurrent = state.selectedDriveID == drive.id && !atRoot
                            SidebarRow(
                                symbol: drive.symbolName,
                                tint: drive.tint,
                                title: drive.name,
                                subtitle: "\(Fmt.bytes(drive.free, decimals: false)) free of \(Fmt.bytes(drive.total, decimals: false))",
                                isSelected: atRoot,
                                capacity: drive.usedFraction,
                                isCurrent: isCurrent
                            ) {
                                state.open(drive.url)
                            }
                            .contextMenu {
                                Button("Open") { state.open(drive.url) }
                                Button("Get Info") { state.showInfo(for: drive.url) }
                                if drive.isEjectableDrive {
                                    Divider()
                                    Button("Eject") { state.eject(drive) }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.top, 16)
                .padding(.bottom, 18)
            }
        }
        .navigationSplitViewColumnWidth(min: 230, ideal: 254, max: 310)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.leading, 10)
            .padding(.top, 14)
            .padding(.bottom, 4)
    }
}

private struct SidebarRow: View {
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String?
    let isSelected: Bool
    let capacity: Double?
    var isCurrent: Bool = false
    let action: () -> Void

    private var _hovering = State(initialValue: false)
    private var hovering: Bool {
        get { _hovering.wrappedValue }
        nonmutating set { _hovering.wrappedValue = newValue }
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: capacity == nil ? .center : .top, spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: capacity == nil ? 13.5 : 14.5, weight: .medium))
                    .foregroundStyle(isSelected ? Color.white : tint)
                    .frame(width: 22, height: capacity == nil ? 20 : 24)

                if let capacity, let subtitle {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.system(size: 13, weight: (isSelected || isCurrent) ? .semibold : .medium))
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        CapacityBar(
                            fraction: capacity,
                            tint: isSelected ? Color.white.opacity(0.95) : usageColor(for: capacity),
                            track: isSelected ? Color.white.opacity(0.25) : Color.primary.opacity(0.10),
                            height: 4
                        )
                        Text(subtitle)
                            .font(.system(size: 10.5))
                            .foregroundStyle(isSelected ? Color.white.opacity(0.86) : Color.secondary)
                            .lineLimit(1)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                            .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if let subtitle {
                            Text(subtitle)
                                .font(.system(size: 10.5))
                                .foregroundStyle(isSelected ? Color.white.opacity(0.86) : Color.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 0)
                if isCurrent {
                    Circle()
                        .fill(Color.appSelection)
                        .frame(width: 6, height: 6)
                        .help("Files shown here are on this drive")
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, capacity == nil ? 6 : 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        isSelected
                            ? AnyShapeStyle(Color.appSelection)
                            : AnyShapeStyle(hovering ? Color.primary.opacity(0.07) : Color.clear)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .help(title)
    }
}
