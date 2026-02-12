import SwiftUI
import UIKit

private enum PendingGroupAction: Identifiable {
    case leave(Group)
    case delete(Group)

    var id: UUID {
        switch self {
        case let .leave(group), let .delete(group):
            return group.id
        }
    }

    var title: String {
        switch self {
        case .leave:
            return "Leave Group"
        case .delete:
            return "Delete Group"
        }
    }

    var message: String {
        switch self {
        case .leave:
            return "Are you sure you want to leave this group?"
        case .delete:
            return "Delete this group for all members?"
        }
    }
}

struct GroupsView: View {
    @EnvironmentObject private var store: AppStore

    @State private var newGroupName = ""
    @State private var newGroupMembers = ""

    @State private var selectedGroupId: UUID?
    @State private var joinCodeText = ""
    @State private var showShareSheet = false
    @State private var shareItems: [Any] = []
    @State private var showActionAlert = false
    @State private var actionAlertMessage = ""
    @State private var pendingAction: PendingGroupAction?
    @State private var transferGroup: Group?
    @State private var selectedTransferCandidateID: UUID?

    private var selectedGroup: Group? {
        guard let selectedGroupId else { return nil }
        return store.groups.first(where: { $0.id == selectedGroupId })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.contentSpacing) {
                    AppHeaderView(subtitle: "Create groups, share invite links, and join by code.")

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Create Group")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)

                        BrandedTextField(placeholder: "Group name", text: $newGroupName)
                        BrandedTextField(placeholder: "Starter members (optional, comma separated)", text: $newGroupMembers)

                        Button {
                            addGroup()
                        } label: {
                            Text("Create Group")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(newGroupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .brandedCard()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Invite + Join")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)

                        Picker("Select group", selection: $selectedGroupId) {
                            Text("Choose a group").tag(Optional<UUID>.none)
                            ForEach(store.groups) { group in
                                Text(group.name).tag(Optional(group.id))
                            }
                        }
                        .pickerStyle(.menu)

                        if let selectedGroup {
                            let canShareInvite = selectedGroup.inviteCode != nil

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Invite code")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                HStack(spacing: 8) {
                                    Text(store.inviteCode(for: selectedGroup))
                                        .font(.system(.body, design: .monospaced))
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    Button {
                                        copyInviteCode(for: selectedGroup)
                                    } label: {
                                        Image(systemName: "doc.on.doc")
                                            .font(.body.weight(.semibold))
                                    }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(AppTheme.secondary)
                                    .disabled(!canShareInvite)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(AppTheme.fieldBackground)
                                .clipShape(RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                                        .stroke(AppTheme.fieldBorder, lineWidth: 1.2)
                                )
                            }

                            HStack(spacing: 10) {
                                Button {
                                    copyInviteMessage(for: selectedGroup)
                                } label: {
                                    Text("Copy Invite")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(PrimaryButtonStyle())
                                .disabled(!canShareInvite)

                                Button {
                                    shareInvite(for: selectedGroup)
                                } label: {
                                    Text("Share")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(PrimaryButtonStyle())
                                .disabled(!canShareInvite)
                            }
                        } else {
                            Text("Select a group to copy/share its invite.")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)
                        }

                        BrandedTextField(placeholder: "Join with invite code", text: $joinCodeText)

                        Button {
                            joinSelectedCode()
                        } label: {
                            Text("Join Group")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(joinCodeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .brandedCard()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Groups")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)

                        if store.groups.isEmpty {
                            Text("No groups yet.")
                                .foregroundStyle(AppTheme.textSecondary)
                        } else {
                            ForEach(store.groups) { group in
                                groupCard(for: group)
                            }
                        }
                    }
                    .brandedCard()
                }
                .padding(.horizontal, AppTheme.contentPadding)
                .padding(.vertical, 14)
            }
            .appScreenBackground()
            .navigationTitle("Groups")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(AppTheme.primary, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .onAppear {
                syncSelectedGroup()
            }
            .onChange(of: store.groups) { _, _ in
                syncSelectedGroup()
            }
            .onChange(of: store.groupActionMessage) { _, message in
                guard let message else { return }
                presentActionMessage(message)
                store.clearGroupActionMessage()
            }
            .sheet(isPresented: $showShareSheet) {
                ShareSheetView(activityItems: shareItems)
            }
            .sheet(item: $transferGroup) { group in
                transferOwnershipSheet(for: group)
            }
            .alert("Groups", isPresented: $showActionAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(actionAlertMessage)
            }
            .alert(item: $pendingAction) { action in
                switch action {
                case let .leave(group):
                    return Alert(
                        title: Text(action.title),
                        message: Text(action.message),
                        primaryButton: .destructive(Text("Leave")) {
                            store.leaveGroup(groupId: group.id)
                        },
                        secondaryButton: .cancel()
                    )
                case let .delete(group):
                    return Alert(
                        title: Text(action.title),
                        message: Text(action.message),
                        primaryButton: .destructive(Text("Delete")) {
                            store.deleteGroup(groupId: group.id)
                        },
                        secondaryButton: .cancel()
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func groupCard(for group: Group) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(group.name)
                    .font(.headline)
                    .foregroundStyle(AppTheme.primary)
                Spacer()
                Menu {
                    if store.isOwner(of: group) {
                        Button("Transfer Ownership") {
                            transferGroup = group
                            selectedTransferCandidateID = nil
                            store.loadTransferCandidates(for: group.id)
                        }
                        Button("Delete Group", role: .destructive) {
                            pendingAction = .delete(group)
                        }
                    } else {
                        Button("Leave Group", role: .destructive) {
                            pendingAction = .leave(group)
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .foregroundStyle(AppTheme.primary)
                }
                .accessibilityLabel("Group actions")
            }

            if let role = group.currentUserRole {
                Text("Role: \(role.rawValue.capitalized)")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Text("Code: \(store.inviteCode(for: group))")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)

            Text(group.memberDisplayNames.isEmpty ? "No local member aliases yet." : group.memberDisplayNames.joined(separator: ", "))
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(10)
        .background(AppTheme.fieldBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                .stroke(AppTheme.fieldBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func transferOwnershipSheet(for group: Group) -> some View {
        NavigationStack {
            let candidates = store.transferCandidates(for: group.id)

            VStack(alignment: .leading, spacing: 14) {
                Text("Transfer ownership for \(group.name)")
                    .font(.headline)
                    .foregroundStyle(AppTheme.primary)

                if candidates.isEmpty {
                    Text("No active members are available. Invite someone first or keep current ownership.")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)

                    Button("Reload Members") {
                        store.loadTransferCandidates(for: group.id)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else {
                    Picker("New Owner", selection: $selectedTransferCandidateID) {
                        Text("Select member").tag(Optional<UUID>.none)
                        ForEach(candidates) { candidate in
                            Text(candidateLabel(candidate)).tag(Optional(candidate.id))
                        }
                    }
                    .pickerStyle(.menu)

                    Button("Transfer Ownership") {
                        guard let selectedTransferCandidateID else { return }
                        store.transferGroupOwnership(groupId: group.id, newOwnerID: selectedTransferCandidateID)
                        transferGroup = nil
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(selectedTransferCandidateID == nil)
                }

                Spacer()
            }
            .padding(.horizontal, AppTheme.contentPadding)
            .padding(.vertical, 16)
            .appScreenBackground()
            .navigationTitle("Transfer Ownership")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        transferGroup = nil
                    }
                }
            }
            .onAppear {
                store.loadTransferCandidates(for: group.id)
            }
        }
    }

    private func candidateLabel(_ candidate: GroupTransferCandidate) -> String {
        let shortID = candidate.id.uuidString.prefix(8)
        return "\(shortID) • \(candidate.role.rawValue.capitalized)"
    }

    private func addGroup() {
        let members = newGroupMembers
            .split(separator: ",")
            .map(String.init)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        _ = store.addGroup(name: newGroupName, memberDisplayNames: members)
        newGroupName = ""
        newGroupMembers = ""
        syncSelectedGroup()
    }

    private func joinSelectedCode() {
        let code = joinCodeText.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty else { return }
        store.joinGroup(using: code)
        joinCodeText = ""
    }

    private func syncSelectedGroup() {
        guard !store.groups.isEmpty else {
            selectedGroupId = nil
            return
        }

        if let selectedGroupId,
           store.groups.contains(where: { $0.id == selectedGroupId }) {
            return
        }

        selectedGroupId = store.groups.first?.id
    }

    private func copyInviteMessage(for group: Group) {
        UIPasteboard.general.string = store.inviteMessage(for: group)
        presentActionMessage("Invite copied. Paste it into iMessage.")
    }

    private func copyInviteCode(for group: Group) {
        guard let inviteCode = group.inviteCode else { return }
        UIPasteboard.general.string = inviteCode
        presentActionMessage("Invite code copied.")
    }

    private func shareInvite(for group: Group) {
        shareItems = [store.inviteMessage(for: group)]
        showShareSheet = true
    }

    private func presentActionMessage(_ message: String) {
        actionAlertMessage = message
        showActionAlert = true
    }
}

struct GroupsView_Previews: PreviewProvider {
    static var previews: some View {
        SwiftUI.Group {
            GroupsView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.light)
                .previewDisplayName("Groups Light")

            GroupsView()
                .environmentObject(AppStore(inMemory: true))
                .preferredColorScheme(.dark)
                .previewDisplayName("Groups Dark")
        }
    }
}
