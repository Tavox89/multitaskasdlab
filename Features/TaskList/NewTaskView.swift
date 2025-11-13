import SwiftUI

/// Formulario para crear una nueva tarea con lista de control opcional.
@MainActor
struct NewTaskView: View {
    @Environment(\.dismiss) private var dismiss

    let project: Project
    private let interactor: TaskListBusinessLogic
    private let onCompletion: () -> Void

    @State private var title: String = ""
    @State private var notes: String = ""
    @State private var checklist: [ChecklistEntry] = []

    init(project: Project, interactor: TaskListBusinessLogic, onCompletion: @escaping () -> Void) {
        self.project = project
        self.interactor = interactor
        self.onCompletion = onCompletion
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Detalles") {
                    TextField("Título de la tarea", text: $title)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Notas (opcional)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextEditor(text: $notes)
                            .frame(minHeight: 80)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.2)))
                    }
                }

                Section("Checklist") {
                    if checklist.isEmpty {
                        Text("Añade elementos para desglosar la tarea.")
                            .foregroundStyle(.secondary)
                    }

                    ForEach($checklist) { $entry in
                        HStack {
                            TextField("Elemento", text: $entry.text)
                            Button(role: .destructive) {
                                removeEntry(entry)
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                        }
                    }

                    Button {
                        addEntry()
                    } label: {
                        Label("Agregar elemento", systemImage: "plus.circle")
                    }
                }
            }
            .navigationTitle("Nueva tarea")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { save() }
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func addEntry() {
        checklist.append(.init())
    }

    private func removeEntry(_ entry: ChecklistEntry) {
        checklist.removeAll { $0.id == entry.id }
    }

    private func save() {
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let noteValue = trimmedNotes.isEmpty ? nil : trimmedNotes
        let checklistValues = checklist
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        interactor.createTask(
            for: project,
            title: title,
            notes: noteValue,
            checklist: checklistValues
        )
        onCompletion()
        dismiss()
    }
}

private struct ChecklistEntry: Identifiable, Hashable {
    let id = UUID()
    var text: String = ""
}
