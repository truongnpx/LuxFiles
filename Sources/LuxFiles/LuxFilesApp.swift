import SwiftUI
import AppKit

@main
struct LuxFilesApp: App {
    @StateObject private var state = AppState()

    /// The app state the commands read. `@ObservedObject` keeps the values live
    /// but offers no dynamic member, so the commands read the plain state.
    private var appState: AppState { state }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .frame(minWidth: 980, minHeight: 640)
                .onOpenURL { url in
                    state.open(url)
                }
        }
        .defaultSize(width: 1180, height: 720)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands {
            appCommands
        }
    }

    @CommandsBuilder
    private var appCommands: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Folder") { appState.beginNewFolder() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(!appState.canCreateFolder)

            Divider()

            Button("Open") { appState.openSelection() }
                .keyboardShortcut("o", modifiers: .command)
                .disabled(!appState.hasSelection || appState.isBusy || appState.dialog != nil)

            Button("Get Info") { appState.infoForSelection() }
                .keyboardShortcut("i", modifiers: .command)
                .disabled(appState.selectedCount == 0 || appState.isBusy || appState.dialog != nil)

            Button("Rename") { appState.beginRename() }
                .disabled(appState.selectedCount != 1 || appState.isBusy || appState.dialog != nil)

            Button("Duplicate") { appState.duplicateSelection() }
                .disabled(!appState.hasSelection || !appState.isFolderLocation || appState.isBusy || appState.dialog != nil)

            Button("Move to Trash") { appState.trashSelection() }
                .disabled(!appState.hasSelection || appState.isBusy || appState.dialog != nil)

            Divider()

            Button("Reveal in Finder") { appState.revealInFinder() }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(appState.dialog != nil)
        }

        CommandMenu("Go") {
            Button("Back") { appState.goBack() }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(!appState.canGoBack || appState.dialog != nil)

            Button("Forward") { appState.goForward() }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(!appState.canGoForward || appState.dialog != nil)

            Button("Enclosing Folder") { appState.goUp() }
                .keyboardShortcut(.upArrow, modifiers: .command)
                .disabled(!appState.canGoUp || appState.dialog != nil)

            Divider()

            Button("This PC") { appState.navigate(to: .thisPC) }
                .keyboardShortcut("h", modifiers: [.command, .shift])
                .disabled(appState.dialog != nil)

            Button("Home Folder") { appState.goHome() }
                .keyboardShortcut("h", modifiers: [.command, .option])
                .disabled(appState.dialog != nil)

            Divider()

            Button("Refresh") { appState.refresh() }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(appState.dialog != nil)
        }

        CommandGroup(after: .toolbar) {
            Divider()
            Button(appState.showHidden ? "Hide Hidden Files" : "Show Hidden Files") {
                appState.showHidden.toggle()
            }
            .keyboardShortcut(".", modifiers: [.command, .shift])
            .disabled(appState.dialog != nil)

            Divider()

            Button("as List") { appState.viewMode = .list }
                .keyboardShortcut("1", modifiers: .command)
                .disabled(appState.dialog != nil)

            Button("as Grid") { appState.viewMode = .grid }
                .keyboardShortcut("2", modifiers: .command)
                .disabled(appState.dialog != nil)

            Divider()

            Button("Focus Search") { appState.focusSearch() }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(!appState.isFolderLocation || appState.dialog != nil)

            Divider()

            Button("Advanced Search…") { appState.focusSearch() }
                .keyboardShortcut("f", modifiers: [.command, .shift])
                .disabled(!appState.isFolderLocation || appState.dialog != nil)
        }
    }
}
