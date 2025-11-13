import Foundation
import SwiftData

/// Métodos disponibles para la vista al interactuar con el módulo.
@MainActor
protocol ProjectListBusinessLogic: AnyObject {
    func updateContext(_ context: ModelContext)
    func fetchProjects()
    func createProject(name: String, category: String?, colorHex: String)
    func deleteProject(_ project: Project)
}

/// Interactor que consulta SwiftData y delega el formateo al presenter.
@MainActor
final class ProjectListInteractor: ObservableObject, ProjectListBusinessLogic {
    private weak var presenter: ProjectListPresentationLogic?
    private var modelContext: ModelContext?

    init(presenter: ProjectListPresentationLogic?, modelContext: ModelContext? = nil) {
        self.presenter = presenter
        self.modelContext = modelContext
    }

    func updateContext(_ context: ModelContext) {
        modelContext = context
    }

    func fetchProjects() {
        guard let context = modelContext else { return }
        let descriptor = FetchDescriptor<Project>(
            sortBy: [SortDescriptor(\Project.name, order: .forward)]
        )
        do {
            let projects = try context.fetch(descriptor)
            presenter?.presentProjects(.init(projects: projects))
        } catch {
            print("No fue posible recuperar los proyectos: \(error)")
        }
    }

    func createProject(name: String, category: String?, colorHex: String) {
        guard let context = modelContext else { return }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        let cleanedCategory = category?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let project = Project(
            name: trimmedName,
            colorHex: colorHex,
            category: (cleanedCategory?.isEmpty == true) ? nil : cleanedCategory
        )
        context.insert(project)
        persistChanges(using: context)
    }

    func deleteProject(_ project: Project) {
        guard let context = modelContext else { return }
        context.delete(project)
        persistChanges(using: context)
    }

    private func persistChanges(using context: ModelContext) {
        do {
            try ModelController.shared.save(context)
            fetchProjects()
        } catch {
            print("No se pudo guardar el cambio: \(error)")
        }
    }
}

private extension Optional where Wrapped == String {
    var nilIfEmpty: String? {
        guard let value = self else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
