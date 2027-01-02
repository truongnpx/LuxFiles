import SwiftUI
import AppKit

struct DialogSheet: View {
    @EnvironmentObject private var appState: AppState
    @Binding var dialogText: String
    let dialog: ActiveDialog

    init(dialog: ActiveDialog, dialogText: Binding<String>) {
        self.dialog = dialog
        _dialogText = dialogText
    }

    var body: some View {
        switch dialog {
        case .newFolder:
            NameDialog(
                title: "New Folder",
                confirmTitle: "Create",
                placeholder: "Folder name",
                text: $dialogText
            )
        case .rename(let url):
            NameDialog(
                title: "Rename “\(url.lastPathComponent)”",
                confirmTitle: "Rename",
                placeholder: "Name",
                text: $dialogText
            )
        case .info(let url):
            InfoView(url: url)
        case .searchContains:
            SearchContentPrompt()
        case .searchSize:
            SearchSizePrompt()
        }
    }
}

struct NameDialog: View {
    @EnvironmentObject private var appState: AppState
    private var state: AppState { appState }
    let title: String
    let confirmTitle: String
    let placeholder: String

    @FocusState private var fieldFocused: Bool
    @Binding var dialogText: String

    private var trimmedName: String {
        state.dialogText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    init(title: String, confirmTitle: String, placeholder: String, text: Binding<String>) {
        self.title = title
        self.confirmTitle = confirmTitle
        self.placeholder = placeholder
        _dialogText = text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.middle)

            TextField(placeholder, text: $dialogText)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13))
                .focused($fieldFocused)

            if let error = state.dialogError {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 11))
                        .padding(.top, 1)
                    Text(error)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.system(size: 12))
                .foregroundStyle(Color.usageCritical)
            }

            HStack(spacing: 10) {
                Spacer()
                Button("Cancel") {
                    state.closeDialog()
                }
                .keyboardShortcut(.cancelAction)

                Button(confirmTitle) {
                    state.confirmDialog()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .tint(Color.appSelection)
                .disabled(trimmedName.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 400)
        .onAppear {
            fieldFocused = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
                WindowHelper.selectAllInFocusedField()
            }
        }
    }
}
