import SwiftUI

/// Hoja que solicita un mensaje opcional al detener el temporizador.
struct CommitMessageView: View {
    @Environment(\.dismiss) private var dismiss

    let contextTitle: String
    let onSave: (String?) -> Void
    let onCancel: () -> Void

    @State private var message: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Tarea") {
                    Text(contextTitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Section(header: Text("Mensaje opcional")) {
                    TextEditor(text: $message)
                        .frame(minHeight: 120)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.secondary.opacity(0.2))
                        )
                }
            }
            .navigationTitle("Detener temporizador")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        onCancel()
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
                        onSave(trimmed.isEmpty ? nil : trimmed)
                        dismiss()
                    }
                }
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color(.windowBackgroundColor), for: .navigationBar)
            #endif
        }
    }
}
