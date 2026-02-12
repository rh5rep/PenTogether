import Foundation

@MainActor
final class OnboardingViewModel: ObservableObject {
    struct Step: Identifiable, Hashable {
        let id: String
        let title: String
        let message: String
    }

    @Published var shouldShowTutorial: Bool
    @Published private(set) var currentIndex = 0

    let steps: [Step] = [
        Step(id: "welcome", title: "Welcome to Pen Together", message: "Write privately by default, then choose how to share."),
        Step(id: "create", title: "Create Entry", message: "Start with text or scan physical pages into your entry."),
        Step(id: "visibility", title: "Visibility", message: "Choose Private, Friends, Group, or Public before posting."),
        Step(id: "reveal", title: "Reveal Time", message: "Set reveal_at for a delayed reveal card."),
        Step(id: "memories", title: "Memories", message: "Find past entries by date and export to PDF.")
    ]

    private let defaults = UserDefaults.standard
    private let key = "journal.onboarding.completed"

    init() {
        self.shouldShowTutorial = !defaults.bool(forKey: key)
    }

    var currentStep: Step {
        steps[min(currentIndex, steps.count - 1)]
    }

    func next() {
        if currentIndex < steps.count - 1 {
            currentIndex += 1
        } else {
            complete()
        }
    }

    func skip() {
        complete()
    }

    func restart() {
        currentIndex = 0
        shouldShowTutorial = true
        defaults.set(false, forKey: key)
    }

    private func complete() {
        shouldShowTutorial = false
        defaults.set(true, forKey: key)
    }
}
