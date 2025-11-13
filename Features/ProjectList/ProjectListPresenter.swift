import Foundation
import SwiftUI
import SwiftData

/// Protocolo que define cómo el interactor envía información al presentador.
protocol ProjectListPresentationLogic: AnyObject {
    func presentProjects(_ response: ProjectListModels.ProjectResponse)
}

/// Presenter encargado de transformar entidades en modelos de vista amigables.
final class ProjectListPresenter: ObservableObject, ProjectListPresentationLogic {
    @Published private(set) var projects: [ProjectListModels.ViewModel] = []

    func presentProjects(_ response: ProjectListModels.ProjectResponse) {
        projects = response.projects.map { project in
            let totalDuration = project.timeEntries.reduce(0) { $0 + $1.duration }
            let color = Color(hex: project.colorHex) ?? .gray
            return ProjectListModels.ViewModel(
                id: project.persistentModelID,
                project: project,
                name: project.name,
                category: project.category,
                color: color,
                totalTimeText: format(duration: totalDuration)
            )
        }
    }

    private func format(duration: TimeInterval) -> String {
        guard duration > 0 else { return "0m" }
        let totalMinutes = Int(duration / 60)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60

        switch (hours, minutes) {
        case (0, let minutes):
            return "\(minutes)m"
        case (let hours, 0):
            return "\(hours)h"
        default:
            return "\(hours)h \(minutes)m"
        }
    }
}
