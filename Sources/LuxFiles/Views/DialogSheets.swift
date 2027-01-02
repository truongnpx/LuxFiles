import SwiftUI
import AppKit

struct DialogSheet: View {
    @EnvironmentObject var state: AppState
    let dialog: ActiveDialog

    var body: some View {
        switch dialog {
        case .newFolder:
            NameDialog(title: "New Folder", confirmTitle: "Create", placeholder: "Folder name")
        case .rename(let url):
            NameDialog(
                title: "Rename “\(url.lastPathComponent)”",
                confirmTitle: "Rename",
                placeholder: "Name"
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
    @EnvironmentObject var state: AppState
    let title: String
    let confirmTitle: String
    let placeholder: String

    @FocusState private var fieldFocused: Bool

    private var trimmedName: String {
        state.dialogText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.middle)

            TextField(placeholder, text: $state.dialogText)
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
