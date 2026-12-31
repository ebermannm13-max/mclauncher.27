import SwiftUI
import CryptoKit

struct OfflineAccount: Identifiable, Codable, Equatable {
    var id: UUID
    var username: String
    var createdAt: Date
    init(username: String) { id = UUID(); self.username = username; createdAt = Date() }

    /// Java offline UUID: UUID.nameUUIDFromBytes(UTF8("OfflinePlayer:<name>")).
    var javaUUID: UUID {
        let data = Data(("OfflinePlayer:" + username).utf8)
        var bytes = Array(Insecure.MD5.hash(data: data))
        bytes[6] = (bytes[6] & 0x0f) | 0x30
        bytes[8] = (bytes[8] & 0x3f) | 0x80
        return UUID(uuid: (bytes[0],bytes[1],bytes[2],bytes[3],bytes[4],bytes[5],bytes[6],bytes[7],bytes[8],bytes[9],bytes[10],bytes[11],bytes[12],bytes[13],bytes[14],bytes[15]))
    }
}

@MainActor
final class AccountStore: ObservableObject {
    @Published private(set) var accounts: [OfflineAccount] = []
    @Published var selectedID: UUID?
    private let accountsKey = "mcl.offlineAccounts.v1"
    private let selectedKey = "mcl.selectedOfflineAccount.v1"

    init() {
        let d = UserDefaults.standard
        if let data = d.data(forKey: accountsKey), let decoded = try? JSONDecoder().decode([OfflineAccount].self, from: data) { accounts = decoded }
        selectedID = d.string(forKey: selectedKey).flatMap(UUID.init(uuidString:))
        if selectedID == nil { selectedID = accounts.first?.id }
    }
    var selected: OfflineAccount? { accounts.first { $0.id == selectedID } }
    func add(_ raw: String) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 16, name.range(of: "^[A-Za-z0-9_]+$", options: .regularExpression) != nil else { return "Use 1–16 characters: letters, numbers, or underscore." }
        guard !accounts.contains(where: { $0.username.caseInsensitiveCompare(name) == .orderedSame }) else { return "That username already exists." }
        let a = OfflineAccount(username: name); accounts.append(a); selectedID = a.id; save(); return nil
    }
    func select(_ a: OfflineAccount) { selectedID = a.id; save() }
    func delete(_ a: OfflineAccount) { accounts.removeAll { $0.id == a.id }; if selectedID == a.id { selectedID = accounts.first?.id }; save() }
    private func save() { let d = UserDefaults.standard; d.set(try? JSONEncoder().encode(accounts), forKey: accountsKey); d.set(selectedID?.uuidString, forKey: selectedKey) }
}

enum MCLTab: String, CaseIterable {
    case home = "Home", accounts = "Accounts", controls = "Controls", settings = "Settings"
    var icon: String {
        switch self {
        case .home: return "sparkles"
        case .accounts: return "person.crop.circle"
        case .controls: return "gamecontroller"
        case .settings: return "gearshape"
        }
    }
}

@main
struct MCLApp: App {
    var body: some Scene {
        WindowGroup { MCLRootView().preferredColorScheme(.dark).tint(.cyan) }
    }
}

struct MCLRootView: View {
    @StateObject private var accounts = AccountStore()
    @AppStorage("mcl.controlPreset") private var controlPreset = "Classic"
    @AppStorage("mcl.controlScale") private var controlScale = 1.0
    @AppStorage("mcl.controlOpacity") private var controlOpacity = 0.82
    @AppStorage("mcl.leftHanded") private var leftHanded = false
    @AppStorage("mcl.showCPS") private var showCPS = true
    @AppStorage("mcl.showCoordinates") private var showCoordinates = false
    @State private var tab: MCLTab = .home
    @State private var showAdd = false
    @State private var username = ""
    @State private var alertMessage: String?
    @State private var showAlert = false

    private let cyan = Color(red: 0.18, green: 0.91, blue: 0.98)
    private let violet = Color(red: 0.57, green: 0.31, blue: 1.0)

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.035, green: 0.045, blue: 0.10), Color(red: 0.07, green: 0.035, blue: 0.15), .black], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
            Circle().fill(violet.opacity(0.13)).frame(width: 260).blur(radius: 80).offset(x: 150, y: -300).allowsHitTesting(false)
            Circle().fill(cyan.opacity(0.10)).frame(width: 240).blur(radius: 80).offset(x: -160, y: 120).allowsHitTesting(false)

            VStack(spacing: 0) {
                header
                Group {
                    switch tab {
                    case .home: homePage
                    case .accounts: accountsPage
                    case .controls: controlsPage
                    case .settings: settingsPage
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                bottomBar
            }
        }
        .sheet(isPresented: $showAdd) { addAccountSheet }
        .alert("MCL", isPresented: $showAlert) { Button("OK", role: .cancel) {} } message: { Text(alertMessage ?? "") }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(LinearGradient(colors: [cyan, violet], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: "bolt.fill").font(.title3.bold()).foregroundStyle(.black)
                }.frame(width: 38, height: 38).shadow(color: cyan.opacity(0.35), radius: 12)
                VStack(alignment: .leading, spacing: 0) {
                    Text("MCL").font(.system(size: 21, weight: .black, design: .rounded)).tracking(2)
                    Text("JAVA EDITION").font(.system(size: 9, weight: .heavy, design: .rounded)).tracking(2).foregroundStyle(cyan)
                }
            }
            Spacer()
            HStack(spacing: 6) {
                Circle().fill(.orange).frame(width: 6, height: 6)
                Text("ENGINE SETUP").font(.system(size: 9, weight: .bold, design: .rounded)).tracking(1).foregroundStyle(.orange)
            }.padding(.horizontal, 10).padding(.vertical, 8).background(.white.opacity(0.06), in: Capsule()).overlay(Capsule().stroke(.white.opacity(0.1)))
        }.padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 14)
    }

    private var homePage: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("YOUR WORLD.").font(.system(size: 31, weight: .black, design: .rounded)).tracking(-1)
                    Text("YOUR RULES.").font(.system(size: 31, weight: .black, design: .rounded)).tracking(-1).foregroundStyle(LinearGradient(colors: [cyan, violet], startPoint: .leading, endPoint: .trailing))
                    Text("A Java experience built for your iPhone.").font(.subheadline).foregroundStyle(.white.opacity(0.58))
                }.padding(.top, 14)

                HStack(spacing: 10) {
                    statCard("PROFILE", value: accounts.selected?.username ?? "NONE", icon: "person.fill", tint: cyan)
                    statCard("CONTROL", value: controlPreset.uppercased(), icon: "gamecontroller.fill", tint: violet)
                }

                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Label("QUICK PLAY", systemImage: "play.fill").font(.system(size: 11, weight: .black, design: .rounded)).tracking(1.5)
                        Spacer()
                        Text("NOT READY").font(.system(size: 9, weight: .black)).foregroundStyle(.orange).padding(.horizontal, 9).padding(.vertical, 5).background(.orange.opacity(0.12), in: Capsule())
                    }
                    Text("Your next adventure is loading.").font(.title3.bold())
                    Text("MCL still needs the bundled Java runtime and Amethyst engine before it can launch the game.").font(.subheadline).foregroundStyle(.white.opacity(0.58))
                    Button { tab = .accounts } label: {
                        HStack { Text(accounts.selected == nil ? "CREATE OFFLINE PROFILE" : "MANAGE PROFILES"); Spacer(); Image(systemName: "arrow.up.right") }
                            .font(.system(size: 11, weight: .black, design: .rounded)).tracking(1)
                            .padding(15).background(LinearGradient(colors: [cyan, violet], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 14)).foregroundStyle(.black)
                    }
                }.padding(18).mclPanel()

                VStack(alignment: .leading, spacing: 10) {
                    Label("LAUNCHER ROADMAP", systemImage: "cpu").font(.system(size: 11, weight: .black, design: .rounded)).tracking(1.4)
                    roadmapRow("Java runtime bundled in IPA", status: "INTEGRATION NEEDED", tint: .orange)
                    roadmapRow("In-app version & asset installer", status: "PLANNED", tint: violet)
                    roadmapRow("Pojav-style touch overlay", status: "SETTINGS UI ADDED", tint: cyan)
                    roadmapRow("One-tap Java launch", status: "WAITING FOR ENGINE", tint: .orange)
                }.padding(18).mclPanel()
            }.padding(.horizontal, 18).padding(.bottom, 22)
        }
    }

    private var accountsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeading("PLAYER PROFILES", subtitle: "Choose how your Java session identifies you.")
                Button { showAdd = true } label: {
                    Label("ADD OFFLINE ACCOUNT", systemImage: "plus").font(.system(size: 11, weight: .black, design: .rounded)).tracking(1).frame(maxWidth: .infinity).padding(16).background(LinearGradient(colors: [cyan, violet], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 14)).foregroundStyle(.black)
                }
                if accounts.accounts.isEmpty {
                    emptyCard("No profiles yet", detail: "Create an offline username to get started.", icon: "person.crop.circle.badge.plus")
                }
                ForEach(accounts.accounts) { a in
                    HStack(spacing: 12) {
                        Image(systemName: "person.crop.square.fill").font(.system(size: 30)).foregroundStyle(cyan)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(a.username).font(.headline)
                            Text(a.javaUUID.uuidString.lowercased()).font(.system(size: 9, design: .monospaced)).foregroundStyle(.white.opacity(0.45)).lineLimit(1)
                            Text("OFFLINE PROFILE").font(.system(size: 9, weight: .black)).tracking(1).foregroundStyle(cyan)
                        }
                        Spacer()
                        if accounts.selectedID == a.id { Image(systemName: "checkmark.seal.fill").foregroundStyle(cyan) }
                        Menu {
                            Button("Select profile") { accounts.select(a) }
                            Button("Delete profile", role: .destructive) { accounts.delete(a) }
                        } label: { Image(systemName: "ellipsis").foregroundStyle(.white).padding(10).background(.white.opacity(0.08), in: Circle()) }
                    }.padding(15).mclPanel()
                }
                Text("Offline profiles work only on servers that permit offline-mode identities. They do not authenticate ownership or replace a Microsoft account.").font(.footnote).foregroundStyle(.white.opacity(0.48))
            }.padding(18)
        }
    }

    private var controlsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeading("TOUCH CONTROLS", subtitle: "Tune the layout for your thumbs. These preferences are saved locally.")
                HStack(spacing: 10) {
                    controlPreviewButton("MOVE", icon: "gamecontroller.fill", tint: cyan)
                    controlPreviewButton("JUMP", icon: "arrow.up", tint: violet)
                    controlPreviewButton("SNEAK", icon: "arrow.down", tint: cyan)
                    controlPreviewButton("USE", icon: "hand.tap.fill", tint: violet)
                }.padding(16).mclPanel()
                VStack(alignment: .leading, spacing: 14) {
                    settingTitle("CONTROL PRESET")
                    Picker("Control preset", selection: $controlPreset) {
                        Text("Classic").tag("Classic")
                        Text("Compact").tag("Compact")
                        Text("Claw").tag("Claw")
                        Text("Minimal").tag("Minimal")
                    }.pickerStyle(.segmented)
                    settingTitle("BUTTON SIZE  ·  \(Int(controlScale * 100))%")
                    Slider(value: $controlScale, in: 0.7...1.4, step: 0.05).tint(cyan)
                    settingTitle("BUTTON OPACITY  ·  \(Int(controlOpacity * 100))%")
                    Slider(value: $controlOpacity, in: 0.25...1, step: 0.05).tint(violet)
                    Toggle("Left-handed layout", isOn: $leftHanded).tint(cyan)
                    Toggle("Show CPS counter", isOn: $showCPS).tint(cyan)
                    Toggle("Show coordinates", isOn: $showCoordinates).tint(cyan)
                }.padding(18).mclPanel()
                Text("Preview only: the control editor stores your preferences, but the live joystick and buttons will appear in-game after the Amethyst rendering/input layer is integrated.").font(.footnote).foregroundStyle(.orange.opacity(0.9))
            }.padding(18)
        }
    }

    private var settingsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeading("SYSTEM SETTINGS", subtitle: "MCL launcher preferences and build information.")
                VStack(alignment: .leading, spacing: 14) {
                    settingTitle("ABOUT MCL")
                    settingRow("Edition", value: "Minecraft Java")
                    settingRow("Platform", value: "iOS / iPadOS")
                    settingRow("Account mode", value: "Offline profiles")
                    settingRow("Runtime", value: "Not bundled yet")
                    settingRow("Game installer", value: "Not connected yet")
                }.padding(18).mclPanel()
                VStack(alignment: .leading, spacing: 10) {
                    settingTitle("REQUIREMENTS")
                    Label("A compatible Java runtime must ship inside MCL.", systemImage: "shippingbox").font(.subheadline)
                    Label("Game assets are downloaded by MCL from official metadata.", systemImage: "arrow.down.circle").font(.subheadline)
                    Label("JIT and suitable signing are needed for usable performance.", systemImage: "bolt.fill").font(.subheadline)
                }.padding(18).mclPanel()
            }.padding(18)
        }
    }

    private var addAccountSheet: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.045, green: 0.04, blue: 0.09).ignoresSafeArea()
                VStack(alignment: .leading, spacing: 18) {
                    Text("CREATE PLAYER").font(.title.bold())
                    Text("Make a local Java offline-mode profile.").foregroundStyle(.white.opacity(0.6))
                    TextField("Username", text: $username).textInputAutocapitalization(.never).autocorrectionDisabled().padding(15).background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                    Button {
                        if let error = accounts.add(username) { alertMessage = error; showAlert = true }
                        else { showAdd = false }
                    } label: {
                        Text("CREATE PROFILE").font(.system(size: 12, weight: .black)).tracking(1).frame(maxWidth: .infinity).padding(16).background(LinearGradient(colors: [cyan, violet], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 13)).foregroundStyle(.black)
                    }
                    Spacer()
                }.padding(22)
            }.toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Close") { showAdd = false } } }
        }.presentationDetents([.medium])
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            ForEach(MCLTab.allCases, id: \.self) { item in
                Button { withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) { tab = item } } label: {
                    VStack(spacing: 5) {
                        Image(systemName: item.icon).font(.system(size: 17, weight: .semibold))
                        Text(item.rawValue.uppercased()).font(.system(size: 8, weight: .black, design: .rounded)).tracking(0.8)
                    }.foregroundStyle(tab == item ? cyan : .white.opacity(0.42)).frame(maxWidth: .infinity).padding(.vertical, 12).background(tab == item ? cyan.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }.padding(8).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20)).overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.1))).padding(.horizontal, 16).padding(.bottom, 8)
    }

    private func pageHeading(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 22, weight: .black, design: .rounded)).tracking(1)
            Text(subtitle).font(.subheadline).foregroundStyle(.white.opacity(0.52))
        }.padding(.top, 8)
    }
    private func statCard(_ title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(title).font(.system(size: 9, weight: .black)).tracking(1.2).foregroundStyle(.white.opacity(0.45))
            Text(value).font(.system(size: 14, weight: .black, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(14).mclPanel()
    }
    private func roadmapRow(_ title: String, status: String, tint: Color) -> some View {
        HStack(spacing: 9) {
            Circle().fill(tint).frame(width: 6, height: 6)
            Text(title).font(.system(size: 12, weight: .medium))
            Spacer(minLength: 4)
            Text(status).font(.system(size: 8, weight: .black)).foregroundStyle(tint).multilineTextAlignment(.trailing)
        }
    }
    private func emptyCard(_ title: String, detail: String, icon: String) -> some View {
        VStack(spacing: 8) { Image(systemName: icon).font(.largeTitle).foregroundStyle(cyan); Text(title).font(.headline); Text(detail).font(.footnote).foregroundStyle(.white.opacity(0.5)) }.frame(maxWidth: .infinity).padding(25).mclPanel()
    }
    private func controlPreviewButton(_ title: String, icon: String, tint: Color) -> some View {
        VStack(spacing: 8) { Image(systemName: icon).font(.title3); Text(title).font(.system(size: 8, weight: .black)).tracking(0.7) }.foregroundStyle(tint).frame(maxWidth: .infinity).padding(.vertical, 14).background(tint.opacity(controlOpacity * 0.12), in: RoundedRectangle(cornerRadius: 13)).overlay(RoundedRectangle(cornerRadius: 13).stroke(tint.opacity(0.35)))
    }
    private func settingTitle(_ value: String) -> some View { Text(value).font(.system(size: 10, weight: .black, design: .rounded)).tracking(1.2).foregroundStyle(.white.opacity(0.62)) }
    private func settingRow(_ title: String, value: String) -> some View { HStack { Text(title).foregroundStyle(.white.opacity(0.58)); Spacer(); Text(value).fontWeight(.semibold) }.font(.subheadline) }
}

extension View {
    func mclPanel() -> some View {
        background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(LinearGradient(colors: [.white.opacity(0.16), .white.opacity(0.035)], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
    }
}
