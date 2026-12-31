import SwiftUI
import UIKit

struct Account: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
}

final class Store: ObservableObject {
    @Published var accounts: [Account] { didSet { save() } }
    @Published var selectedID: UUID? { didSet { save() } }

    init() {
        let d = UserDefaults.standard
        accounts = d.data(forKey: "accounts").flatMap { try? JSONDecoder().decode([Account].self, from: $0) } ?? []
        selectedID = d.string(forKey: "selected").flatMap(UUID.init)
    }

    var current: Account? { accounts.first { $0.id == selectedID } }

    private func save() {
        let d = UserDefaults.standard
        d.set(try? JSONEncoder().encode(accounts), forKey: "accounts")
        d.set(selectedID?.uuidString, forKey: "selected")
    }

    func upsert(_ id: UUID?, _ raw: String) {
        let name = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(32))
        guard !name.isEmpty else { return }
        if let i = accounts.firstIndex(where: { $0.id == id }) {
            accounts[i].name = name
        } else {
            let a = Account(name: name)
            accounts.append(a)
            selectedID = a.id
        }
    }

    func delete(_ a: Account) {
        accounts.removeAll { $0.id == a.id }
        if selectedID == a.id { selectedID = accounts.first?.id }
    }
}

/// Blocky face whose colors come from the name.
struct Avatar: View {
    let name: String
    var body: some View {
        Canvas { g, size in
            let h = name.utf8.reduce(UInt32(5381)) { $0 &* 33 &+ UInt32($1) }
            let u = size.width / 8
            func fill(_ x: Int, _ y: Int, _ w: Int, _ hh: Int, _ c: Color) {
                g.fill(Path(CGRect(x: CGFloat(x) * u, y: CGFloat(y) * u, width: CGFloat(w) * u, height: CGFloat(hh) * u)), with: .color(c))
            }
            fill(0, 0, 8, 8, Color(hue: Double(h % 997) / 997, saturation: 0.35, brightness: 0.85))
            fill(0, 0, 8, 2, Color(hue: Double(h % 359) / 359, saturation: 0.6, brightness: 0.4))
            fill(1, 4, 2, 1, .black)
            fill(5, 4, 2, 1, .black)
            fill(3, 6, 2, 1, .black.opacity(0.5))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

struct Home: View {
    @StateObject private var store = Store()
    @AppStorage("copyName") private var copyName = true
    @State private var editing = false
    @State private var editID: UUID?
    @State private var draft = ""
    @State private var failed = false
    @State private var settings = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 16) {
                        Avatar(name: store.current?.name ?? "?").frame(width: 64)
                        Text(store.current?.name ?? "No account selected")
                            .font(.title2.monospaced())
                    }
                }
                Section("Local accounts") {
                    ForEach(store.accounts) { a in
                        Button { store.selectedID = a.id } label: {
                            HStack {
                                Avatar(name: a.name).frame(width: 28)
                                Text(a.name).foregroundColor(.primary)
                                Spacer()
                                if a.id == store.selectedID { Image(systemName: "checkmark") }
                            }
                        }
                        .swipeActions {
                            Button("Delete", role: .destructive) { store.delete(a) }
                            Button("Edit") { edit(a.id, a.name) }
                        }
                    }
                    Button("Add account") { edit(nil, "") }
                }
            }
            .navigationTitle("MCL")
            .toolbar {
                Button { settings = true } label: { Image(systemName: "gearshape") }
                    .accessibilityLabel("Settings")
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: play) {
                    Text("Play").bold().frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(store.current == nil)
                .padding()
            }
            .alert(editID == nil ? "Add account" : "Edit account", isPresented: $editing) {
                TextField("Username", text: $draft)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Save") { store.upsert(editID, draft) }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Couldn't open Minecraft", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Install Minecraft from the App Store, then try again.")
            }
            .sheet(isPresented: $settings) {
                Form {
                    Toggle("Copy username when I tap Play", isOn: $copyName)
                    Text("Play opens the installed Minecraft (Bedrock). iOS does not let this app set your name inside the game, so paste it into your Minecraft profile.")
                        .font(.footnote)
                    Button("Done") { settings = false }
                }
                .presentationDetents([.medium])
            }
        }
    }

    private func edit(_ id: UUID?, _ name: String) {
        editID = id
        draft = name
        editing = true
    }

    private func play() {
        guard let name = store.current?.name else { return }
        if copyName { UIPasteboard.general.string = name }
        UIApplication.shared.open(URL(string: "minecraft://")!) { ok in
            if !ok { failed = true }
        }
    }
}

@main
struct MCLApp: App {
    var body: some Scene {
        WindowGroup {
            Home().preferredColorScheme(.dark).tint(.mint)
        }
    }
}
