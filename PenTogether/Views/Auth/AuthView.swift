import SwiftUI

struct AuthView: View {
    @EnvironmentObject private var store: AppStore

    @State private var email = ""
    @State private var password = ""
    @State private var isCreateMode = false

    var body: some View {
        ZStack {
            AppTheme.screenBackgroundGradient.ignoresSafeArea()

            VStack(spacing: 18) {
                Spacer(minLength: 24)

                Image("penapplogo")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(AppTheme.cardBorder, lineWidth: 1)
                    )

                VStack(spacing: 6) {
                    Text("Pen Together")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.primary)

                    Text("Private journaling with time-locked memories")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                }

                VStack(spacing: 12) {
                    BrandedTextField(placeholder: "Email", text: $email)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.emailAddress)

                    BrandedSecureField(placeholder: "Password", text: $password)
                }

                if let error = store.authErrorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button {
                    Task {
                        await store.signIn(email: email, password: password, createAccount: isCreateMode)
                    }
                } label: {
                    HStack(spacing: 10) {
                        if store.isAuthenticating {
                            ProgressView()
                                .tint(.white)
                        }
                        Text(isCreateMode ? "Create Account" : "Log In")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(store.isAuthenticating || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.isEmpty)

                Button(isCreateMode ? "Already have an account? Log In" : "Need an account? Sign Up") {
                    isCreateMode.toggle()
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)

                Text("Use the same Supabase credentials you created for this project.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)

                Spacer()
            }
            .padding(22)
            .brandedCard()
            .padding(.horizontal, 20)
        }
    }
}

struct AuthView_Previews: PreviewProvider {
    static var previews: some View {
        AuthView()
            .environmentObject(AppStore(inMemory: true))
    }
}
