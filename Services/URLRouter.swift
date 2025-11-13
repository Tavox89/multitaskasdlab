import Foundation
import SwiftData

/// Maneja enlaces profundos multitask://startStop/<projectUUID>
final class URLRouter {
    static let shared = URLRouter()

    private init() {}

    func handle(_ url: URL) {
        guard url.scheme == "multitask" else { return }
        switch url.host?.lowercased() {
        case "startstop":
            handleStartStop(url: url)
        default:
            break
        }
    }

    private func handleStartStop(url: URL) {
        let pathComponents = url.pathComponents.filter { $0 != "/" }
        let projectUUID = pathComponents.first.flatMap(UUID.init)
        Task {
            await MainActor.run {
                let timer = TimerService.shared
                if timer.isRunning {
                    timer.stopTimer(commitMessage: nil)
                } else {
                    timer.startFromShortcut(projectUUID: projectUUID)
                }
            }
        }
    }
}
