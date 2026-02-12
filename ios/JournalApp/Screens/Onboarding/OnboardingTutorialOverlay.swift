import SwiftUI

struct OnboardingTutorialOverlay: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Text(viewModel.currentStep.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppTheme.primary)

                Text(viewModel.currentStep.message)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)

                HStack(spacing: 12) {
                    Button("Skip") {
                        viewModel.skip()
                    }
                    .foregroundStyle(.secondary)

                    PrimaryButton(title: viewModel.currentIndex < viewModel.steps.count - 1 ? "Next" : "Finish") {
                        viewModel.next()
                    }
                }

                Text("Step \(viewModel.currentIndex + 1) of \(viewModel.steps.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 24)
        }
        .accessibilityElement(children: .contain)
    }
}
