import SwiftUI
import SwiftData

/// Vista principal para explorar proyectos y navegar hacia sus tareas.
struct ProjectListView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var presenter: ProjectListPresenter
    @StateObject private var interactor: ProjectListInteractor
    @State private var selectedProjectID: PersistentIdentifier?
    @State private var showingNewProject = false

    init() {
        let presenter = ProjectListPresenter()
        _presenter = StateObject(wrappedValue: presenter)
        _interactor = StateObject(wrappedValue: ProjectListInteractor(presenter: presenter))
    }

    var body: some View {
        NavigationSplitView {
            projectList
        } detail: {
            if let project = selectedProject {
                TaskListView(project: project)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "folder")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text(L10n.noSelectionTitle)
                        .font(.headline)
                    Text(L10n.noSelectionSubtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .sheet(isPresented: $showingNewProject) {
            NewProjectView(interactor: interactor) {
                showingNewProject = false
                interactor.fetchProjects()
            }
        }
        .onAppear {
            interactor.updateContext(modelContext)
            interactor.fetchProjects()
        }
        .onChange(of: modelContext) { newContext in
            interactor.updateContext(newContext)
            interactor.fetchProjects()
        }
        .onReceive(presenter.$projects) { items in
            guard !items.isEmpty else {
                selectedProjectID = nil
                return
            }

            if let selectedProjectID, items.contains(where: { $0.id == selectedProjectID }) {
                return
            }

            selectedProjectID = items.first?.id
        }
    }

    private var projectList: some View {
        List(selection: $selectedProjectID) {
            ForEach(presenter.projects) { viewModel in
                ProjectRowView(viewModel: viewModel)
                    .tag(viewModel.id)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            interactor.deleteProject(viewModel.project)
                        } label: {
                            Label("Eliminar", systemImage: "trash")
                        }
                    }
            }
        }
        .navigationTitle(L10n.projectsTitle)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingNewProject = true
                } label: {
                    Label(L10n.addProject, systemImage: "plus")
                }
            }
        }
    }

    private var selectedProject: Project? {
        presenter.projects.first { $0.id == selectedProjectID }?.project
    }
}

private struct ProjectRowView: View {
    let viewModel: ProjectListModels.ViewModel

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(viewModel.color)
                .frame(width: 14, height: 14)

            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.name)
                    .font(.headline)
                Text(viewModel.totalTimeText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let category = viewModel.category {
                Text(category)
                    .font(.caption2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.secondary.opacity(0.15), in: Capsule())
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(viewModel.name), \(viewModel.totalTimeText)"))
    }
}
