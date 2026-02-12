import Foundation

@MainActor
final class AuthViewModel: ObservableObject {
    @Published var currentUser: AuthUser?
    @Published var email = ""
    @Published var password = ""
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let service: SupabaseService

    init(service: SupabaseService) {
        self.service = service
    }

    func restoreSession() async {
        do {
            currentUser = try await service.restoreSession()
        } catch {
            currentUser = nil
        }
    }

    func signIn() async {
        isLoading = true
        defer { isLoading = false }

        do {
            currentUser = try await service.signIn(email: email, password: password)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signUp() async {
        isLoading = true
        defer { isLoading = false }

        do {
            currentUser = try await service.signUp(email: email, password: password)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() async {
        await service.signOut()
        currentUser = nil
        email = ""
        password = ""
    }
}
