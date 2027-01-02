import SwiftUI
import AppKit

struct FolderStats {
    let size: Int64
    let itemCount: Int

    static func compute(url: URL) -> FolderStats {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey]
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [],
            errorHandler: { _, _ in true }
        ) else {
            return FolderStats(size: 0, itemCount: 0)
        }
        var total: Int64 = 0
        var count = 0
        for case let itemURL as URL in enumerator {
            if Task.isCancelled { break }
            guard let values = try? itemURL.resourceValues(forKeys: keys) else { continue }
            if values.isSymbolicLink == true { continue }
            if values.isRegularFile == true {
                total += Int64(values.fileSize ?? 0)
                count += 1
            } else if values.isDirectory == true {
                count += 1
            }
        }
        return FolderStats(size: total, itemCount: count)
    }
}

struct FileDetails {
    let name: String
    let displayName: String
    let kind: String
    let isDirectory: Bool
    let isPackage: Bool
    let isSymbolicLink: Bool
    let isHidden: Bool
    let isVolumeRoot: Bool
    let fileSize: Int64
    let created: Date?
    let modified: Date?
    let volumeTotal: Int64?
    let volumeFree: Int64?
    let drive: Drive?

    var shouldCalculateFolderSize: Bool {
        isDirectory && !isPackage && !isVolumeRoot && !isSymbolicLink
    }

    static func compute(url: URL, drive: Drive?) -> FileDetails {
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .isHiddenKey,
            .fileSizeKey, .creationDateKey, .contentModificationDateKey,
            .localizedTypeDescriptionKey, .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey
        ]
        let values = try? url.resourceValues(forKeys: keys)
        let isSymlink = values?.isSymbolicLink ?? false
        let isPackage = values?.isPackage ?? false
        var isDirectory = values?.isDirectory ?? false
        if isSymlink && !isDirectory {
            var targetIsDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &targetIsDirectory), targetIsDirectory.boolValue {
                isDirectory = true
            }
        }

        let name = url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent
        var displayName = name
        if isPackage && !name.hasPrefix(".") {
            let stripped = (name as NSString).deletingPathExtension
            if !stripped.isEmpty { displayName = stripped }
        }

        let isVolumeRoot = (drive != nil && drive?.url.path == url.path) || url.path == "/"

        let kind: String
        if isVolumeRoot, let drive {
            kind = drive.kindLabel
        } else if isDirectory && !isPackage {
            kind = "Folder"
        } else if let description = values?.localizedTypeDescription, !description.isEmpty {
            kind = description
        } else {
            kind = "Document"
        }

        var volumeTotal: Int64?
        var volumeFree: Int64?
        if let drive {
            volumeTotal = drive.total
            volumeFree = drive.free
        } else if let total = values?.volumeTotalCapacity, total > 0 {
            volumeTotal = Int64(total)
            let important = values?.volumeAvailableCapacityForImportantUsage
            let plain = Int64(values?.volumeAvailableCapacity ?? 0)
            volumeFree = important ?? plain
        }

        return FileDetails(
            name: name,
            displayName: displayName,
            kind: kind,
            isDirectory: isDirectory,
            isPackage: isPackage,
            isSymbolicLink: isSymlink,
            isHidden: (values?.isHidden ?? false) || name.hasPrefix("."),
            isVolumeRoot: isVolumeRoot,
            fileSize: Int64(values?.fileSize ?? 0),
            created: values?.creationDate,
            modified: values?.contentModificationDate,
            volumeTotal: volumeTotal,
            volumeFree: volumeFree,
            drive: drive
        )
    }
}

struct InfoView: View {
    let url: URL
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    private var _details = State<FileDetails?>(initialValue: nil)
    private var details: FileDetails? {
        get { _details.wrappedValue }
        nonmutating set { _details.wrappedValue = newValue }
    }
    private var _stats = State<FolderStats?>(initialValue: nil)
    private var stats: FolderStats? {
        get { _stats.wrappedValue }
        nonmutating set { _stats.wrappedValue = newValue }
    }
    private var _calculating = State(initialValue: false)
    private var calculating: Bool {
        get { _calculating.wrappedValue }
        nonmutating set { _calculating.wrappedValue = newValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 16)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    if let details {
                        content(for: details)
                    } else {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Reading information…")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 10)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 380)

            Divider()

            HStack(spacing: 10) {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                } label: {
                    Label("Reveal in Finder", systemImage: "folder")
                }
                .buttonStyle(.bordered)

                Button {
                    state.copyPaths([url])
                } label: {
                    Label("Copy Path", systemImage: "doc.on.doc")
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Done") {
                    state.closeDialog()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .tint(Color.appSelection)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(width: 480)
        .task(id: url) {
            await load()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            if let details, details.isVolumeRoot, let drive = details.drive {
                DriveGlyph(drive: drive, size: 58)
            } else {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 58, height: 58)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(details?.displayName ?? url.lastPathComponent)
                    .font(.system(size: 17, weight: .semibold))
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                if let details {
                    Text(details.kind)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func content(for details: FileDetails) -> some View {
        if details.isVolumeRoot, let drive = details.drive ?? driveFromDetails(details) {
            infoRow("Capacity") {
                Text(Fmt.bytes(drive.total))
            }
            infoRow("Used") {
                Text("\(Fmt.bytes(drive.used)) (\(Fmt.percent(drive.usedFraction)))")
            }
            infoRow("Available") {
                Text(Fmt.bytes(drive.free))
            }
            CapacityBar(
                fraction: drive.usedFraction,
                tint: usageColor(for: drive.usedFraction, base: drive.tint),
                height: 9
            )
            .padding(.leading, 102)
            .padding(.trailing, 4)
            .padding(.bottom, 2)
        } else {
            infoRow("Size") {
                if details.shouldCalculateFolderSize {
                    if let stats {
                        Text("\(Fmt.bytes(stats.size)) (\(Fmt.itemCount(stats.itemCount)))")
                    } else {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.mini)
                            Text("Calculating…").foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Text(Fmt.bytes(details.fileSize))
                }
            }
            if let total = details.volumeTotal, let free = details.volumeFree, !details.isVolumeRoot, details.name != "" {
                infoRow("Volume") {
                    Text("\(Fmt.bytes(free)) free of \(Fmt.bytes(total))")
                }
            }
        }

        infoRow("Where") {
            Text(url.path)
                .lineLimit(4)
                .truncationMode(.middle)
                .font(.system(size: 12, design: .monospaced))
        }

        if details.isSymbolicLink {
            infoRow("Original") {
                Text(Self.symlinkDestination(for: url) ?? "Unknown")
                    .lineLimit(3)
                    .truncationMode(.middle)
            }
        }

        if let created = details.created {
            infoRow("Created") {
                Text(created.formatted(date: .long, time: .shortened))
            }
        }
        if let modified = details.modified {
            infoRow("Modified") {
                Text(modified.formatted(date: .long, time: .shortened))
            }
        }
        if details.isHidden {
            infoRow("Hidden") {
                Text("Yes")
            }
        }
    }

    private func driveFromDetails(_ details: FileDetails) -> Drive? {
        return details.drive
    }

    private func infoRow<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .frame(width: 90, alignment: .trailing)
            content()
                .font(.system(size: 12.5))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private static func symlinkDestination(for url: URL) -> String? {
        guard let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: url.path) else {
            return nil
        }
        if destination.hasPrefix("/") { return destination }
        return url.deletingLastPathComponent().appendingPathComponent(destination).standardizedFileURL.path
    }

    @MainActor
    private func load() async {
        details = nil
        stats = nil
        calculating = false

        let target = url
        let drive = state.drives.first(where: { $0.url.path == target.path })
        let computed = await Task.detached(priority: .userInitiated) {
            FileDetails.compute(url: target, drive: drive)
        }.value
        guard !Task.isCancelled else { return }
        details = computed

        if computed.shouldCalculateFolderSize {
            calculating = true
            let computedStats = await Task.detached(priority: .utility) {
                FolderStats.compute(url: target)
            }.value
            guard !Task.isCancelled else { return }
            stats = computedStats
            calculating = false
        }
    }
}
