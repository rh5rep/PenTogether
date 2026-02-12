import SwiftUI

struct AuthScreen: View {
    @EnvironmentObject private var appViewModel: AppViewModel
    @State private var isSignUp = false

    var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 24)

            Image("penapplogo")
                .resizable()
                .scaledToFit()
                .frame(width: 88, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .accessibilityLabel("Pen Together logo")

            Text("Pen Together")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(AppTheme.primary)

            Text(isSignUp ? "Create your account" : "Sign in to continue")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            VStack(spacing: 12) {
                BrandedTextField(title: "Email", text: $appViewModel.authViewModel.email)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.emailAddress)

                SecureField("Password", text: $appViewModel.authViewModel.password)
                    .padding(12)
                    .background(Color.white.opacity(0.95))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(AppTheme.neutral.opacity(0.6), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            if let error = appViewModel.authViewModel.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            PrimaryButton(title: isSignUp ? "Create Account" : "Sign In", isLoading: appViewModel.authViewModel.isLoading) {
                Task {
                    if isSignUp {
                        await appViewModel.authViewModel.signUp()
                    } else {
                        await appViewModel.authViewModel.signIn()
                    }
                    if appViewModel.authViewModel.currentUser != nil {
                        await appViewModel.refreshAll()
                    }
                }
            }

            Button(isSignUp ? "Already have an account? Sign in" : "Need an account? Sign up") {
                isSignUp.toggle()
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(AppTheme.secondary)

            Spacer()
        }
        .padding(20)
        .appBackground()
    }
}
