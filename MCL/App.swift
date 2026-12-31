import SwiftUI
import CryptoKit

struct OfflineAccount: Identifiable, Codable, Equatable {
    var id: UUID
    var username: String
    var createdAt: Date

    init(username: String) {
        self.id = UUID()
        self.username = username
        self.createdAt = Date()
    }

    /// Minecraft Java's offline-mode UUID: UUID.nameUUIDFromBytes("OfflinePlayer:<name>").
    var javaUUID: UUID {
        let input = Data(("OfflinePlayer:" + username).utf8)
        var bytes = Array(Insecure.MD5.hash(data: input))
        bytes[6] = (bytes[6] & 0x0f) | 0x30
        bytes[8] = (bytes[8] & 0x3f) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }
}

@MainActor
final class AccountStore: ObservableObject {
    @Published private(set) var accounts: [OfflineAccount] = []
    @Published var selectedID: UUID?

    private let accountsKey = "mcl.offlineAccounts.v1"
    private let selectedKey = "mcl.selectedOfflineAccount.v1"

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: accountsKey),
           let decoded = try? JSONDecoder().decode([OfflineAccount].self, from: data) {
            accounts = decoded
        }
        selectedID = defaults.string(forKey: selectedKey).flatMap(UUID.init(uuidString:))
        if selectedID == nil { selectedID = accounts.first?.id }
    }

    var selected: OfflineAccount? { accounts.first { $0.id == selectedID } }

    func add(username raw: String) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 16,
              name.range(of: "^[A-Za-z0-9_]+$", options: .regularExpression) != nil else {
            return "Use 1–16 characters: A–Z, a–z, 0–9, or underscore."
        }
        guard !accounts.contains(where: { $0.username.caseInsensitiveCompare(name) == .orderedSame }) else {
            return "That offline username already exists."
        }
        let account = OfflineAccount(username: name)
        accounts.append(account)
        selectedID = account.id
        save()
        return nil
    }

    func select(_ account: OfflineAccount) {
        selectedID = account.id
        save()
    }

    func delete(_ account: OfflineAccount) {
        accounts.removeAll { $0.id == account.id }
        if selectedID == account.id { selectedID = accounts.first?.id }
        save()
    }

    private func save() {
        let defaults = UserDefaults.standard
        defaults.set(try? JSONEncoder().encode(accounts), forKey: accountsKey)
        defaults.set(selectedID?.uuidString, forKey: selectedKey)
    }
}

struct Home: View {
    @StateObject private var store = AccountStore()
    @State private var showingAdd = false
    @State private var username = ""
    @State private var errorMessage: String?
    @State private var showingMicrosoftInfo = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("MCL").font(.largeTitle.bold())
                        Text("Minecraft: Java Edition for iOS")
                            .foregroundStyle(.secondary)
                        Text("Java engine integration is not installed yet.")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                    .padding(.vertical, 8)
                }

                Section("Offline accounts") {
                    if store.accounts.isEmpty {
                        ContentUnavailableView(
                            "No offline accounts",
                            systemImage: "person.crop.circle.badge.plus",
                            description: Text("Add a username to create a local Java offline profile.")
                        )
                    }

                    ForEach(store.accounts) { account in
                        Button {
                            store.select(account)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "person.crop.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(.mint)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(account.username)
                                        .foregroundStyle(.primary)
                                    Text(account.javaUUID.uuidString.lowercased())
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if account.id == store.selectedID {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.mint)
                                }
                            }
                        }
                        .swipeActions {
                            Button("Delete", role: .destructive) {
                                store.delete(account)
                            }
                        }
                    }

                    Button {
                        username = ""
                        showingAdd = true
                    } label: {
                        Label("Add offline account", systemImage: "plus")
                    }
                }

                Section("Microsoft account") {
                    Button {
                        showingMicrosoftInfo = true
                    } label: {
                        Label("Microsoft sign-in (not integrated yet)", systemImage: "person.badge.key")
                    }
                }

                Section {
                    Label("Java engine not yet connected", systemImage: "hourglass")
                        .foregroundStyle(.secondary)
                    Text("The Play action is intentionally disabled until the Amethyst Java runtime and launcher are integrated. MCL does not open Minecraft Bedrock.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Launch status")
                }
            }
            .navigationTitle("MCL")
            .toolbarTitleDisplayMode(.inline)
            .alert("Add offline account", isPresented: $showingAdd) {
                TextField("Java username", text: $username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Add") {
                    errorMessage = store.add(username: username)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Offline profiles use Minecraft Java's OfflinePlayer UUID format. This does not authenticate with Mojang or Microsoft.")
            }
            .alert("Couldn't add account", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .alert("Microsoft sign-in", isPresented: $showingMicrosoftInfo) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Microsoft authentication will be added when the Java launcher engine is integrated. It is not available in this build.")
            }
            .safeAreaInset(edge: .bottom) {
                Button {} label: {
                    Text("Play Java Edition")
                        .bold()
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.mint)
                .disabled(true)
                .padding()
            }
        }
        .preferredColorScheme(.dark)
        .tint(.mint)
    }
}

@main
struct MCLApp: App {
    var body: some Scene {
        WindowGroup {
            Home()
        }
    }
}
