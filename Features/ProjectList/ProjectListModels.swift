import Foundation
import SwiftData
import SwiftUI

/// Modelos auxiliares para el módulo de lista de proyectos.
enum ProjectListModels {
    struct ProjectResponse {
        let projects: [Project]
    }

    struct ViewModel: Identifiable {
        let id: PersistentIdentifier
        let project: Project
        let name: String
        let category: String?
        let color: Color
        let totalTimeText: String
    }
}
