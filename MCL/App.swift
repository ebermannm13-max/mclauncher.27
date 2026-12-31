import SwiftUI
import CryptoKit
import Darwin

/// Verifies that this process can allocate, write, and execute a tiny MAP_JIT page.
/// This is a capability probe; it does not enable JIT or launch StikDebug.
enum MCLJITProbe {
    static func isAvailable() -> Bool {
        #if os(iOS) && arch(arm64)
        let pageSize = Int(getpagesize())
        guard pageSize > 0 else { return false }
        let flags = MAP_PRIVATE | MAP_ANON | MAP_JIT
        guard let memory = mmap(nil, pageSize, PROT_READ | PROT_WRITE | PROT_EXEC, flags, -1, 0),
              memory != MAP_FAILED else { return false }
        defer { munmap(memory, pageSize) }

        // ARM64 `mov w0, #42; ret`.
        pthread_jit_write_protect_np(0)
        let instructions = memory.assumingMemoryBound(to: UInt32.self)
        instructions[0] = 0x52800540
        instructions[1] = 0xD65F03C0
        pthread_jit_write_protect_np(1)

        let function = unsafeBitCast(memory, to: (@convention(c) () -> Int32).self)
        return function() == 42
        #else
        return false
        #endif
    }
}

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
        let savedSelection = d.string(forKey: selectedKey).flatMap(UUID.init(uuidString:))
        // Recover cleanly if a saved profile was deleted or the stored ID is invalid.
        selectedID = accounts.first(where: { $0.id == savedSelection })?.id ?? accounts.first?.id
        if d.string(forKey: selectedKey) != selectedID?.uuidString {
            d.set(selectedID?.uuidString, forKey: selectedKey)
        }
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
    case home = "Home", accounts = "Accounts", content = "Content", controls = "Controls", settings = "Settings"
    var icon: String {
        switch self {
        case .home: return "sparkles"
        case .accounts: return "person.crop.circle"
        case .content: return "square.grid.2x2.fill"
        case .controls: return "gamecontroller"
        case .settings: return "gearshape"
        }
    }
}

@main
struct MCLApp: App {
    var body: some Scene {
        WindowGroup { MCLRootView().preferredColorScheme(.dark).tint(.red) }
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
    @AppStorage("mcl.controlMoveX") private var moveX = 0.18
    @AppStorage("mcl.controlMoveY") private var moveY = 0.72
    @AppStorage("mcl.controlJumpX") private var jumpX = 0.83
    @AppStorage("mcl.controlJumpY") private var jumpY = 0.70
    @AppStorage("mcl.controlSneakX") private var sneakX = 0.66
    @AppStorage("mcl.controlSneakY") private var sneakY = 0.84
    @AppStorage("mcl.controlUseX") private var useX = 0.86
    @AppStorage("mcl.controlUseY") private var useY = 0.48
    @AppStorage("mcl.selectedMinecraftVersion") private var selectedMinecraftVersion = "1.21.11"
    @AppStorage("mcl.selectedModLoader") private var selectedModLoader = "Vanilla"
    @AppStorage("mcl.selectedLoaderVersion") private var selectedLoaderVersion = "Latest compatible"
    @State private var contentCategory = "Mods"
    @State private var tab: MCLTab = .home
    @State private var showAdd = false
    @State private var username = ""
    @State private var alertMessage: String?
    @State private var showAlert = false
    @State private var jitAvailable: Bool? = nil

    private let cyan = Color(red: 0.92, green: 0.12, blue: 0.16)
    private let violet = Color.white

    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.035, blue: 0.04).ignoresSafeArea()

            VStack(spacing: 0) {
                header
                Group {
                    switch tab {
                    case .home: homePage
                    case .accounts: accountsPage
                    case .content: contentPage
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
        .onAppear { refreshJITStatus() }
    }

    private func refreshJITStatus() {
        jitAvailable = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let available = MCLJITProbe.isAvailable()
            DispatchQueue.main.async {
                jitAvailable = available
            }
        }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 9) {
                Image("MCL-icon-1024")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 38, height: 38)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(.white.opacity(0.12), lineWidth: 1))
                VStack(alignment: .leading, spacing: 0) {
                    Text("MCL").font(.system(size: 21, weight: .bold, design: .default)).tracking(2)
                    Text("JAVA EDITION").font(.system(size: 9, weight: .semibold, design: .default)).tracking(2).foregroundStyle(.white.opacity(0.58))
                }
            }
            Spacer()
            HStack(spacing: 6) {
                Circle().fill(jitAvailable == true ? Color.green : (jitAvailable == false ? Color.orange : Color.gray)).frame(width: 6, height: 6)
                Text(jitAvailable == true ? "JIT ENABLED" : (jitAvailable == false ? "JIT UNAVAILABLE" : "CHECKING JIT"))
                    .font(.system(size: 9, weight: .bold, design: .rounded)).tracking(0.7)
                    .foregroundStyle(jitAvailable == true ? Color.green : (jitAvailable == false ? Color.orange : Color.gray))
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(.white.opacity(0.06), in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.1)))
            .accessibilityLabel(jitAvailable == true ? "Just-in-time compilation is available" : (jitAvailable == false ? "Just-in-time compilation is unavailable" : "Checking just-in-time compilation"))
        }.padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 14)
    }

    private var homePage: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("YOUR WORLD.").font(.system(size: 30, weight: .bold, design: .default)).tracking(-0.8)
                    Text("YOUR RULES.").font(.system(size: 31, weight: .black, design: .rounded)).tracking(-1).foregroundStyle(LinearGradient(colors: [cyan, cyan.opacity(0.82)], startPoint: .leading, endPoint: .trailing))
                    Text("A Java experience built for your iPhone.").font(.subheadline).foregroundStyle(.white.opacity(0.58))
                }.padding(.top, 14)

                HStack(spacing: 10) {
                    statCard("PROFILE", value: accounts.selected?.username ?? "NONE", icon: "person.fill", tint: cyan)
                    statCard("CONTROL", value: controlPreset.uppercased(), icon: "gamecontroller.fill", tint: violet)
                }

                versionSelectionCard

                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Label("QUICK PLAY", systemImage: "play.fill").font(.system(size: 11, weight: .bold, design: .default)).tracking(1.1)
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
                    Label("LAUNCHER ROADMAP", systemImage: "cpu").font(.system(size: 11, weight: .bold, design: .default)).tracking(1.0)
                    roadmapRow("Java runtime bundled in IPA", status: "INTEGRATION NEEDED", tint: .orange)
                    roadmapRow("In-app version & asset installer", status: "PLANNED", tint: violet)
                    roadmapRow("Pojav-style touch overlay", status: "SETTINGS UI ADDED", tint: cyan)
                    roadmapRow("One-tap Java launch", status: "WAITING FOR ENGINE", tint: .orange)
                }.padding(18).mclPanel()
            }.padding(.horizontal, 18).padding(.bottom, 22)
        }
    }


    private var versionSelectionCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Label("GAME VERSION", systemImage: "square.stack.3d.up.fill")
                    .font(.system(size: 11, weight: .bold, design: .default)).tracking(1.0)
                Spacer()
                Text("PROFILE SETUP").font(.system(size: 8, weight: .black)).foregroundStyle(cyan)
            }
            VStack(alignment: .leading, spacing: 6) {
                settingTitle("MINECRAFT JAVA VERSION")
                Picker("Minecraft version", selection: $selectedMinecraftVersion) {
                    ForEach(["1.21.11", "1.21.10", "1.21.8", "1.21.4", "1.20.1", "1.19.2", "1.18.2", "1.16.5"], id: \.self) { version in
                        Text(version).tag(version)
                    }
                }.pickerStyle(.menu).tint(cyan).frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 6) {
                settingTitle("MOD LOADER")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(["Vanilla", "Fabric", "Forge", "NeoForge", "Quilt"], id: \.self) { loader in
                        Button { selectedModLoader = loader; selectedLoaderVersion = "Latest compatible" } label: {
                            HStack(spacing: 6) {
                                Image(systemName: selectedModLoader == loader ? "checkmark.circle.fill" : "circle")
                                Text(loader).font(.system(size: 11, weight: .bold))
                                Spacer(minLength: 0)
                            }.foregroundStyle(selectedModLoader == loader ? .black : .white.opacity(0.82))
                                .padding(11).background(selectedModLoader == loader ? cyan : .white.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(selectedModLoader == loader ? cyan : .white.opacity(0.10)))
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack {
                Text("Loader build")
                Spacer()
                Text(selectedLoaderVersion).foregroundStyle(cyan).fontWeight(.semibold)
            }.font(.caption)
            Text("Your selection is saved on this device. Live version and loader metadata, installation and compatibility checks still need the Java engine integration.")
                .font(.footnote).foregroundStyle(.orange.opacity(0.9))
        }.padding(17).mclPanel()
    }

    private var contentPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeading("CONTENT LIBRARY", subtitle: "Manage Java mods and visual content for the selected game profile.")
                VStack(alignment: .leading, spacing: 10) {
                    settingTitle("ACTIVE TARGET")
                    Text("\(selectedMinecraftVersion) · \(selectedModLoader)").font(.title3.bold())
                    Text("Content is kept separate by game version and loader so incompatible files aren't mixed between profiles.")
                        .font(.footnote).foregroundStyle(.white.opacity(0.55))
                }.padding(16).mclPanel()
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                    ForEach(["Mods", "Modpacks", "Shaders", "Resource Packs", "Datapacks", "Worlds"], id: \.self) { category in
                        Button { contentCategory = category } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                Image(systemName: contentIcon(category)).font(.title2).foregroundStyle(contentCategory == category ? cyan : violet)
                                Text(category).font(.system(size: 12, weight: .bold))
                                Text(contentCategory == category ? "SELECTED" : "OPEN LIBRARY").font(.system(size: 8, weight: .black)).foregroundStyle(.white.opacity(0.42))
                            }.frame(maxWidth: .infinity, minHeight: 82, alignment: .leading).padding(13)
                                .background(contentCategory == category ? cyan.opacity(0.12) : .white.opacity(0.045), in: RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(contentCategory == category ? cyan.opacity(0.55) : .white.opacity(0.09)))
                        }.buttonStyle(.plain)
                    }
                }
                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        Text(contentCategory.uppercased()).font(.system(size: 11, weight: .black, design: .rounded)).tracking(1.2)
                        Spacer()
                        Text("NOT CONNECTED").font(.system(size: 8, weight: .black)).foregroundStyle(.orange)
                    }
                    if contentCategory == "Shaders" {
                        Label("Iris Shaders support planned for compatible Fabric profiles.", systemImage: "sparkles")
                        Label("Shader packs will be installed separately from shader loader mods.", systemImage: "lightbulb")
                    } else if contentCategory == "Modpacks" {
                        Label("Modrinth .mrpack import and supported pack sources planned.", systemImage: "shippingbox")
                        Label("Pack dependencies and loader requirements will be checked.", systemImage: "checkmark.shield")
                    } else {
                        Label("Browse, install, update, disable and remove content.", systemImage: "arrow.down.circle")
                        Label("Compatibility will be checked against the selected game version and loader.", systemImage: "checkmark.shield")
                    }
                    Text("This is the content-manager interface preview. Downloads and file installation are not active until the Java engine and installer are integrated.")
                        .font(.footnote).foregroundStyle(.orange.opacity(0.9))
                }.font(.subheadline).padding(17).mclPanel()
            }.padding(18)
        }
    }

    private func contentIcon(_ category: String) -> String {
        switch category {
        case "Mods": return "puzzlepiece.extension.fill"
        case "Modpacks": return "shippingbox.fill"
        case "Shaders": return "sparkles"
        case "Resource Packs": return "paintpalette.fill"
        case "Datapacks": return "doc.zipper"
        default: return "globe"
        }
    }

    private var accountsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeading("OFFLINE ACCOUNTS", subtitle: "Create local Java profiles. No Microsoft login or paid Minecraft account is needed.")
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
                VStack(alignment: .leading, spacing: 7) {
                    Label("No Microsoft account required", systemImage: "checkmark.circle.fill").foregroundStyle(.white.opacity(0.82))
                    Label("Profiles are saved only on this iPhone", systemImage: "iphone").foregroundStyle(.white.opacity(0.82))
                    Text("Offline profiles can be used in single-player once the Java engine is connected, and on servers that allow offline-mode identities. They cannot sign in to premium-only servers or authenticate Minecraft ownership.")
                        .font(.footnote).foregroundStyle(.white.opacity(0.48))
                }.padding(15).mclPanel()
            }.padding(18)
        }
    }

    private var controlsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeading("TOUCH CONTROLS", subtitle: "Tune the layout for your thumbs. These preferences are saved locally.")
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        settingTitle("DRAG CONTROLS TO REPOSITION")
                        Spacer()
                        Button("RESET LAYOUT") {
                            moveX = 0.18; moveY = 0.72
                            jumpX = 0.83; jumpY = 0.70
                            sneakX = 0.66; sneakY = 0.84
                            useX = 0.86; useY = 0.48
                        }
                        .font(.system(size: 9, weight: .black))
                        .foregroundStyle(cyan)
                    }
                    GeometryReader { geo in
                        ZStack {
                            RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.28))
                            RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
                            Text("GAME SCREEN PREVIEW")
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .tracking(1.4).foregroundStyle(.white.opacity(0.2))
                            draggableControl("MOVE", icon: "gamecontroller.fill", tint: cyan, x: $moveX, y: $moveY, size: geo.size)
                            draggableControl("JUMP", icon: "arrow.up", tint: violet, x: $jumpX, y: $jumpY, size: geo.size)
                            draggableControl("SNEAK", icon: "arrow.down", tint: cyan, x: $sneakX, y: $sneakY, size: geo.size)
                            draggableControl("USE", icon: "hand.tap.fill", tint: violet, x: $useX, y: $useY, size: geo.size)
                        }
                        .coordinateSpace(name: "mclControlEditor")
                    }
                    .frame(height: 250)
                    Text("Touch and drag each control anywhere inside the preview. Positions are saved automatically.")
                        .font(.footnote).foregroundStyle(.white.opacity(0.55))
                }.padding(14).mclPanel()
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
                    Text("CREATE OFFLINE ACCOUNT").font(.title2.bold())
                    Text("No purchase or Microsoft sign-in is needed. Choose a Java username (1–16 letters, numbers, or underscores).").font(.subheadline).foregroundStyle(.white.opacity(0.6))
                    TextField("Player username", text: $username).textInputAutocapitalization(.never).autocorrectionDisabled().textContentType(.username).padding(15).background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                    Button {
                        if let error = accounts.add(username) { alertMessage = error; showAlert = true }
                        else { username = ""; showAdd = false }
                    } label: {
                        Text("CREATE PROFILE").font(.system(size: 12, weight: .black)).tracking(1).frame(maxWidth: .infinity).padding(16).background(LinearGradient(colors: [cyan, violet], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 13)).foregroundStyle(.black)
                    }
                    Spacer()
                }.padding(22)
            }.toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Close") { username = ""; showAdd = false } } }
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
        }.padding(8).background(Color(red: 0.075, green: 0.075, blue: 0.08), in: RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.09))).padding(.horizontal, 16).padding(.bottom, 8)
    }

    private func pageHeading(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 22, weight: .bold, design: .default)).tracking(0.2)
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
    private func draggableControl(_ title: String, icon: String, tint: Color, x: Binding<Double>, y: Binding<Double>, size: CGSize) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 17, weight: .bold))
            Text(title).font(.system(size: 8, weight: .black)).tracking(0.6)
        }
        .foregroundStyle(tint)
        .frame(width: 66, height: 62)
        .background(tint.opacity(controlOpacity * 0.20), in: RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(tint.opacity(0.75), lineWidth: 1.2))
        .scaleEffect(controlScale)
        .position(x: size.width * x.wrappedValue, y: size.height * y.wrappedValue)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .named("mclControlEditor")).onChanged { value in
            x.wrappedValue = min(0.94, max(0.06, value.location.x / max(size.width, 1)))
            y.wrappedValue = min(0.90, max(0.10, value.location.y / max(size.height, 1)))
        })
    }

    private func controlPreviewButton(_ title: String, icon: String, tint: Color) -> some View {
        VStack(spacing: 8) { Image(systemName: icon).font(.title3); Text(title).font(.system(size: 8, weight: .black)).tracking(0.7) }.foregroundStyle(tint).frame(maxWidth: .infinity).padding(.vertical, 14).background(tint.opacity(controlOpacity * 0.12), in: RoundedRectangle(cornerRadius: 13)).overlay(RoundedRectangle(cornerRadius: 13).stroke(tint.opacity(0.35)))
    }
    private func settingTitle(_ value: String) -> some View { Text(value).font(.system(size: 10, weight: .semibold, design: .default)).tracking(0.9).foregroundStyle(.white.opacity(0.62)) }
    private func settingRow(_ title: String, value: String) -> some View { HStack { Text(title).foregroundStyle(.white.opacity(0.58)); Spacer(); Text(value).fontWeight(.semibold) }.font(.subheadline) }
}

extension View {
    func mclPanel() -> some View {
        background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.09), lineWidth: 1))
    }
}
