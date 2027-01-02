import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    @FocusState private var searchFocused: Bool

    var body: some View {
        NavigationSplitView {
            SidebarView()
        } detail: {
            DetailContainer()
        }
        .navigationSplitViewStyle(.balanced)
        .navigationTitle(state.windowTitle)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button {
                    state.goBack()
                } label: {
                    Image(systemName: "chevron.left")
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .disabled(!state.canGoBack)
                .help("Back (⌘[)")

                Button {
                    state.goForward()
                } label: {
                    Image(systemName: "chevron.right")
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .disabled(!state.canGoForward)
                .help("Forward (⌘])")

                Button {
                    state.goUp()
                } label: {
                    Image(systemName: "arrow.up")
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .disabled(!state.canGoUp)
                .help("Enclosing Folder (⌘↑)")
            }

            ToolbarItemGroup(placement: .primaryAction) {
                if state.isFolderLocation {
                    SearchBarView(focused: $searchFocused)
                } else {
                    SearchField(
                        text: $appState.searchText,
                        isEnabled: false,
                        focused: $searchFocused
                    )
                }

                Picker("View", selection: $appState.viewMode) {
                    Image(systemName: "list.bullet")
                        .help("List view")
                        .tag(ViewMode.list)
                    Image(systemName: "square.grid.2x2")
                        .help("Grid view")
                        .tag(ViewMode.grid)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 76)
                .help("Change view (⌘1 / ⌘2)")
            }
        }
        .onChange(of: state.focusSearchToken) { _, _ in
            if state.isFolderLocation {
                searchFocused = true
            }
        }
        .onChange(of: state.location) { _, newValue in
            if case .thisPC = newValue {
                searchFocused = false
            }
        }
        .onAppear {
            if ProcessInfo.processInfo.environment["LUXFILES_DIAG"] != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    let windows = NSApp.windows.filter { $0.canBecomeMain }
                    let text = "count=\(windows.count)\n" + windows.map { "\($0.title)|\($0.frame)|visible=\($0.isVisible)|sheet=\($0.attachedSheet != nil)" }.joined(separator: "\n")
                    try? text.write(toFile: "/tmp/luxdiag.txt", atomically: true, encoding: .utf8)
                }
            }
        }
    }
}

struct DetailContainer: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }

    var body: some View {
        VStack(spacing: 0) {
            AddressBar()
            Divider().opacity(0.7)

            ZStack {
                switch state.location {
                case .thisPC:
                    ThisPCView()
                case .folder:
                    FileBrowserView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider().opacity(0.7)
            StatusBar()
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .top) {
            if let errorMessage = state.errorMessage {
                ErrorBanner(message: errorMessage) {
                    state.errorMessage = nil
                }
                .padding(.top, 58)
                .padding(.horizontal, 20)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = state.toast {
                ToastView(message: toast)
                    .padding(.bottom, 42)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: state.errorMessage)
        .animation(.easeOut(duration: 0.2), value: state.toast)
        .sheet(item: $appState.dialog) { dialog in
            DialogSheet(dialog: dialog, dialogText: $appState.dialogText)
                .environmentObject(appState)
        }
        .dropDestination(for: URL.self) { urls, _ in
            appState.importDropped(urls)
        } isTargeted: { targeted in
            appState.isDropTargeted = targeted && appState.isFolderLocation
        }
    }
}

struct ToastView: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color(red: 0.16, green: 0.69, blue: 0.42))
            Text(message)
                .font(.system(size: 12.5, weight: .medium))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            Capsule(style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.16), radius: 14, y: 5)
    }
}

struct ErrorBanner: View {
    let message: String
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color.usageCritical)
                .padding(.top, 1)
            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.usageCritical.opacity(0.35), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.16), radius: 14, y: 5)
        .frame(maxWidth: 540)
    }
}
