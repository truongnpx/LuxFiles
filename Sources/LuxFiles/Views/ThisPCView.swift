import SwiftUI
import AppKit

struct ThisPCView: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    private let driveColumns = [GridItem(.adaptive(minimum: 300, maximum: 620), spacing: 16, alignment: .top)]
    private let folderColumns = [GridItem(.adaptive(minimum: 185, maximum: 320), spacing: 12, alignment: .top)]

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Recent", count: state.recentURLs.count)
            LazyVGrid(columns: folderColumns, alignment: .leading, spacing: 12) {
                ForEach(state.recentURLs, id: \.path) { url in
                    recentFolderTile(url)
                }
            }
        }
    }

    private func recentFolderTile(_ url: URL) -> some View {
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
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Open") { state.open(url) }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            Button("Remove from Recent") { state.removeRecentURL(url) }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                StorageOverviewCard(summary: state.storageSummary, drives: state.drives)
                drivesSection
                if !state.thisPCFolders.isEmpty {
                    foldersSection
                }
                if false {
                    recentSection
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 22)
            .padding(.bottom, 34)
            .frame(maxWidth: 1320, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(ThisPCBackground())
    }

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.24, green: 0.54, blue: 1.0), Color(red: 0.38, green: 0.32, blue: 0.95)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "desktopcomputer")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(.white)
            }
            .frame(width: 56, height: 56)
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            .shadow(color: Color.appSelection.opacity(0.35), radius: 10, y: 4)

            VStack(alignment: .leading, spacing: 3) {
                Text("This PC")
                    .font(.system(size: 28, weight: .bold))
                Text("Devices and drives on this Mac")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var drivesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Devices and drives", count: state.drives.count)

            if state.drives.isEmpty {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("Looking for drives…")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
            } else {
                LazyVGrid(columns: driveColumns, alignment: .leading, spacing: 16) {
                    ForEach(state.drives) { drive in
                        DriveCard(drive: drive)
                    }
                }
            }
        }
    }

    private var foldersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Folders", count: state.thisPCFolders.count)
            LazyVGrid(columns: folderColumns, alignment: .leading, spacing: 12) {
                ForEach(state.thisPCFolders) { folder in
                    QuickFolderTile(folder: folder)
                }
            }
        }
    }

    private func sectionTitle(_ title: String, count: Int) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
            Text("\(count)")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 1.5)
                .background(Capsule(style: .continuous).fill(Color.primary.opacity(0.07)))
            Spacer()
        }
    }
}

// MARK: - Background

struct ThisPCBackground: View {
    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            LinearGradient(
                colors: [Color.appSelection.opacity(0.10), Color.appSelection.opacity(0.02), Color.clear],
                startPoint: .topLeading,
                endPoint: .center
            )
            LinearGradient(
                colors: [Color(red: 0.55, green: 0.36, blue: 0.93).opacity(0.055), Color.clear],
                startPoint: .topTrailing,
                endPoint: .center
            )
        }
        .ignoresSafeArea()
    }
}

// MARK: - Storage overview

struct StorageOverviewCard: View {
    let summary: StorageSummary
    let drives: [Drive]

    private var criticalDrive: Drive? {
        drives
            .filter { $0.total >= 1_000_000_000 && $0.usedFraction >= 0.90 }
            .max { $0.usedFraction < $1.usedFraction }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if summary.total > 0 {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("STORAGE OVERVIEW")
                            .font(.system(size: 10.5, weight: .semibold))
                            .tracking(0.7)
                            .foregroundStyle(.secondary)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(Fmt.bytes(summary.used))
                                .font(.system(size: 27, weight: .bold))
                                .monospacedDigit()
                            Text("used of \(Fmt.bytes(summary.total))")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 12)
                    VStack(alignment: .trailing, spacing: 5) {
                        Text("FREE SPACE")
                            .font(.system(size: 10.5, weight: .semibold))
                            .tracking(0.7)
                            .foregroundStyle(.secondary)
                        Text(Fmt.bytes(summary.free))
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(Color.appSelection)
                            .monospacedDigit()
                    }
                }

                StackedStorageBar(summary: summary, height: 14)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 16) {
                        ForEach(summary.segments) { segment in
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(segment.tint)
                                    .frame(width: 8, height: 8)
                                Text(segment.name)
                                    .font(.system(size: 12, weight: .medium))
                                    .lineLimit(1)
                                Text("\(Fmt.bytes(segment.used)) used")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color.primary.opacity(0.14))
                                .frame(width: 8, height: 8)
                            Text("Free")
                                .font(.system(size: 12, weight: .medium))
                            Text(Fmt.bytes(summary.free))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let critical = criticalDrive {
                    HStack(spacing: 7) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color.usageCritical)
                        Text("\(critical.name) is almost full — only \(Fmt.bytes(critical.free)) free.")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.usageCritical)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.usageCritical.opacity(0.10))
                    )
                }
            } else {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("Reading storage information…")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
    }
}

struct StackedStorageBar: View {
    let summary: StorageSummary
    var height: CGFloat = 14

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let usedWidth = width * CGFloat(summary.usedFraction)
            let freeWidth = max(0, width - usedWidth)
            HStack(spacing: 0) {
                ForEach(summary.segments) { segment in
                    Rectangle()
                        .fill(segment.tint)
                        .frame(width: max(0, width * CGFloat(segment.usedFractionOfTotal)))
                }
                Rectangle()
                    .fill(Color.primary.opacity(0.09))
                    .frame(width: freeWidth)
            }
            .clipShape(Capsule(style: .continuous))
        }
        .frame(height: height)
        .overlay(Capsule(style: .continuous).strokeBorder(Color.primary.opacity(0.06), lineWidth: 1))
        .accessibilityElement()
        .accessibilityLabel("Storage usage")
        .accessibilityValue("\(Fmt.bytes(summary.used)) used of \(Fmt.bytes(summary.total)), \(Fmt.bytes(summary.free)) free")
    }
}

// MARK: - Drive card

struct DriveCard: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    let drive: Drive
    private var _hovering = State(initialValue: false)
    private var hovering: Bool {
        get { _hovering.wrappedValue }
        nonmutating set { _hovering.wrappedValue = newValue }
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button {
                state.open(drive.url)
            } label: {
                content
            }
            .buttonStyle(.plain)

            if drive.isEjectableDrive {
                Button {
                    state.eject(drive)
                } label: {
                    Image(systemName: "eject.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Color.secondary)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color.primary.opacity(0.07)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Eject “\(drive.name)”")
                .padding(11)
            }
        }
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.16), value: hovering)
        .contextMenu {
            Button("Open") { state.open(drive.url) }
            Button("Get Info") { state.showInfo(for: drive.url) }
            Divider()
            Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([drive.url]) }
            if drive.isEjectableDrive {
                Divider()
                Button("Eject") { state.eject(drive) }
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 13) {
                DriveGlyph(drive: drive, size: 50)

                VStack(alignment: .leading, spacing: 3) {
                    Text(drive.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    HStack(spacing: 6) {
                        Text(drive.kindLabel)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(drive.tint)
                        if drive.usedFraction >= 0.90 {
                            Text("Almost full")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(Color.usageCritical)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Capsule(style: .continuous).fill(Color.usageCritical.opacity(0.12)))
                        }
                    }
                    Text(drive.url.path)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(Color.secondary.opacity(0.75))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
                if drive.isEjectableDrive {
                    Color.clear.frame(width: 24, height: 24)
                }
            }

            VStack(spacing: 7) {
                CapacityBar(
                    fraction: drive.usedFraction,
                    tint: usageColor(for: drive.usedFraction, base: drive.tint),
                    height: 9
                )
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(Fmt.bytes(drive.used)) used of \(Fmt.bytes(drive.total))")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Text("\(Fmt.bytes(drive.free)) free")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.primary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [drive.tint.opacity(hovering ? 0.17 : 0.10), drive.tint.opacity(0.012)],
                            startPoint: .topTrailing,
                            endPoint: .bottomLeading
                        )
                    )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(hovering ? drive.tint.opacity(0.55) : Color.primary.opacity(0.07), lineWidth: 1)
        )
        .shadow(color: .black.opacity(hovering ? 0.15 : 0.05), radius: hovering ? 12 : 5, y: hovering ? 6 : 2)
        .scaleEffect(hovering ? 1.008 : 1.0)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - Folder tile

struct QuickFolderTile: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    let folder: QuickFolder
    private var _hovering = State(initialValue: false)
    private var hovering: Bool {
        get { _hovering.wrappedValue }
        nonmutating set { _hovering.wrappedValue = newValue }
    }

    var body: some View {
        Button {
            state.open(folder.url)
        } label: {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(folder.tint.opacity(0.14))
                    Image(systemName: folder.symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(folder.tint)
                }
                .frame(width: 34, height: 34)

                Text(folder.name)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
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
                    .strokeBorder(hovering ? folder.tint.opacity(0.55) : Color.primary.opacity(0.07), lineWidth: 1)
            )
            .shadow(color: .black.opacity(hovering ? 0.10 : 0.035), radius: hovering ? 8 : 3, y: hovering ? 3 : 1)
            .scaleEffect(hovering ? 1.012 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.14), value: hovering)
        .contextMenu {
            Button("Open") { state.open(folder.url) }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([folder.url]) }
        }
    }

}
