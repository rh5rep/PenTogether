import SwiftUI

struct GroupsListScreen: View {
    @ObservedObject var viewModel: GroupsViewModel
    @ObservedObject var feedViewModel: FeedViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                AppHeader(title: "Groups", subtitle: "Invite-only circles")

                VStack(alignment: .leading, spacing: 8) {
                    Text("Create Group")
                        .font(.headline)
                        .foregroundStyle(AppTheme.primary)
                    BrandedTextField(title: "Group name", text: $viewModel.groupName)
                    BrandedTextField(title: "Description", text: $viewModel.groupDescription)
                    PrimaryButton(title: "Create") {
                        Task { await viewModel.createGroup() }
                    }
                }
                .padding(12)
                .background(AppTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Join by Invite Code")
                        .font(.headline)
                        .foregroundStyle(AppTheme.primary)
                    BrandedTextField(title: "Invite code", text: $viewModel.inviteCodeInput)
                    PrimaryButton(title: "Join") {
                        Task { await viewModel.joinGroup() }
                    }
                }
                .padding(12)
                .background(AppTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                Text("My Groups")
                    .font(.headline)
                    .foregroundStyle(AppTheme.primary)
                    .padding(.top, 2)

                ForEach(viewModel.groups) { group in
                    NavigationLink {
                        GroupFeedScreen(group: group, feedViewModel: feedViewModel)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(group.name)
                                .font(.headline)
                                .foregroundStyle(AppTheme.primary)
                            if let description = group.description, !description.isEmpty {
                                Text(description)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            HStack {
                                Text("Members: \(group.memberCount)")
                                Spacer()
                                Text("Code: \(group.inviteCode)")
                            }
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondary)
                        }
                        .padding(12)
                        .background(AppTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .padding(16)
        }
        .appBackground()
        .navigationTitle("Groups")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadGroups()
        }
    }
}
