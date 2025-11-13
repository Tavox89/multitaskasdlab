import SwiftUI

/// Hoja de creación de proyectos con selección de color.
struct NewProjectView: View {
    @Environment(\.dismiss) private var dismiss

    private let interactor: any ProjectListBusinessLogic
    private let onCompletion: () -> Void

    @State private var name: String = ""
    @State private var category: String = ""
    @State private var selectedColorHex: String = ProjectColor.azulHex

    init(interactor: any ProjectListBusinessLogic, onCompletion: @escaping () -> Void) {
        self.interactor = interactor
        self.onCompletion = onCompletion
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Detalles") {
                    TextField("Nombre del proyecto", text: $name)
                    TextField("Categoría (opcional)", text: $category)
                }

                Section("Color") {
                    colorGrid
                }
            }
            .navigationTitle("Nuevo proyecto")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        save()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var colorGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)
        return LazyVGrid(columns: columns, spacing: 12) {
            ForEach(ProjectColor.palette) { swatch in
                Button {
                    selectedColorHex = swatch.hex
                } label: {
                    VStack {
                        Circle()
                            .fill(swatch.color)
                            .frame(width: 32, height: 32)
                            .overlay {
                                if swatch.hex == selectedColorHex {
                                    Circle()
                                        .strokeBorder(Color.primary, lineWidth: 2)
                                }
                            }
                        Text(swatch.nombre)
                            .font(.caption2)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }

    private func save() {
        let cleanedCategory = category.trimmingCharacters(in: .whitespacesAndNewlines)
        let optionalCategory = cleanedCategory.isEmpty ? nil : cleanedCategory
        interactor.createProject(name: name, category: optionalCategory, colorHex: selectedColorHex)
        onCompletion()
        dismiss()
    }
}
