import SwiftUI
import AppKit

@main
struct LuxFilesApp: App {
    @StateObject private var state = AppState()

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
            Button("New Folder") {
                state.beginNewFolder()
            }
            .keyboardShortcut("n", modifiers: [.command, .shift])
            .disabled(!state.canCreateFolder)

            Divider()

            Button("Open") {
                state.openSelection()
            }
            .keyboardShortcut("o", modifiers: .command)
            .disabled(!state.hasSelection || state.isBusy || state.dialog != nil)

            Button("Get Info") {
                state.infoForSelection()
            }
            .keyboardShortcut("i", modifiers: .command)
            .disabled(state.selectedCount == 0 || state.isBusy || state.dialog != nil)

            Button("Rename") {
                state.beginRename()
            }
            .disabled(state.selectedCount != 1 || state.isBusy || state.dialog != nil)

            Button("Duplicate") {
                state.duplicateSelection()
            }
            .disabled(!state.hasSelection || !state.isFolderLocation || state.isBusy || state.dialog != nil)

            Button("Move to Trash") {
                state.trashSelection()
            }
            .disabled(!state.hasSelection || state.isBusy || state.dialog != nil)

            Divider()

            Button("Reveal in Finder") {
                state.revealInFinder()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])
            .disabled(state.dialog != nil)
        }

        CommandMenu("Go") {
            Button("Back") {
                state.goBack()
            }
            .keyboardShortcut("[", modifiers: .command)
            .disabled(!state.canGoBack || state.dialog != nil)

            Button("Forward") {
                state.goForward()
            }
            .keyboardShortcut("]", modifiers: .command)
            .disabled(!state.canGoForward || state.dialog != nil)

            Button("Enclosing Folder") {
                state.goUp()
            }
            .keyboardShortcut(.upArrow, modifiers: .command)
            .disabled(!state.canGoUp || state.dialog != nil)

            Divider()

            Button("This PC") {
                state.navigate(to: .thisPC)
            }
            .keyboardShortcut("h", modifiers: [.command, .shift])
            .disabled(state.dialog != nil)

            Button("Home Folder") {
                state.goHome()
            }
            .keyboardShortcut("h", modifiers: [.command, .option])
            .disabled(state.dialog != nil)

            Divider()

            Button("Refresh") {
                state.refresh()
            }
            .keyboardShortcut("r", modifiers: .command)
            .disabled(state.dialog != nil)
        }

        CommandGroup(after: .toolbar) {
            Divider()
            Button(state.showHidden ? "Hide Hidden Files" : "Show Hidden Files") {
                state.showHidden.toggle()
            }
            .keyboardShortcut(".", modifiers: [.command, .shift])
            .disabled(state.dialog != nil)

            Divider()

            Button("as List") {
                state.viewMode = .list
            }
            .keyboardShortcut("1", modifiers: .command)
            .disabled(state.dialog != nil)

            Button("as Grid") {
                state.viewMode = .grid
            }
            .keyboardShortcut("2", modifiers: .command)
            .disabled(state.dialog != nil)

            Divider()

            Button("Focus Search") {
                state.focusSearch()
            }
            .keyboardShortcut("f", modifiers: .command)
            .disabled(!state.isFolderLocation || state.dialog != nil)
        }
    }
}
