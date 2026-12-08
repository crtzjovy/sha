import SwiftUI
import UniformTypeIdentifiers

// ---------- packing this app into an .ipa ----------
enum AppPackage {
    static var folder: URL {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AppShare")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }
    static var apkURL: URL { return folder.appendingPathComponent("Vyrel.apk") }

    // An .ipa is a zip holding Payload/Vyrel.app. The other person's sideloading tool signs it again,
    // so this phone's signature and provisioning profile are left out.
    static func makeIPA() throws -> URL {
        let app = Bundle.main.bundleURL
        let appName = app.lastPathComponent
        let executable = Bundle.main.object(forInfoDictionaryKey: "CFBundleExecutable") as? String ?? "Vyrel"
        guard let walker = FileManager.default.enumerator(atPath: app.path) else { throw CocoaError(.fileReadUnknown) }
        var zip = StoreZip()
        while let path = walker.nextObject() as? String {
            let parts = path.split(separator: "/").map(String.init)
            if parts.contains("_CodeSignature") || parts.contains("SC_Info") || parts.last == "embedded.mobileprovision" { continue }
            if walker.fileAttributes?[.type] as? FileAttributeType != .typeRegular { continue }
            var data = try Data(contentsOf: app.appendingPathComponent(path))
            if path == "Info.plist" { data = try cleanInfo(data) }
            let runs = path == executable || path.hasSuffix(".dylib") || path.contains(".framework/")
            zip.add("Payload/\(appName)/\(path)", data, executable: runs)
        }
        let out = folder.appendingPathComponent("Vyrel.ipa")
        try zip.finish().write(to: out, options: .atomic)
        return out
    }

    // sideloading tools change the bundle ID when installing: put the original back
    private static func cleanInfo(_ data: Data) throws -> Data {
        var format = PropertyListSerialization.PropertyListFormat.binary
        guard var info = try PropertyListSerialization.propertyList(from: data, options: [], format: &format) as? [String: Any] else { return data }
        info["CFBundleIdentifier"] = "com.vyrel.app"
        for key in Array(info.keys) where key.hasPrefix("ALT") { info.removeValue(forKey: key) }
        return try PropertyListSerialization.data(fromPropertyList: info, format: format, options: 0)
    }
}

// A small uncompressed zip writer that keeps the "can run" permission on program files.
struct StoreZip {
    private var body = Data()
    private var index = Data()
    private var count = 0

    private static let table: [UInt32] = (0..<256).map { n -> UInt32 in
        var c = UInt32(n)
        for _ in 0..<8 { c = (c & 1) == 1 ? 0xEDB88320 ^ (c >> 1) : c >> 1 }
        return c
    }

    private static func crc(_ data: Data) -> UInt32 {
        var c: UInt32 = 0xFFFFFFFF
        for byte in data { c = table[Int((c ^ UInt32(byte)) & 0xFF)] ^ (c >> 8) }
        return c ^ 0xFFFFFFFF
    }

    private static func two(_ v: Int) -> [UInt8] { return [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)] }
    private static func four(_ v: UInt32) -> [UInt8] {
        return [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF), UInt8((v >> 16) & 0xFF), UInt8((v >> 24) & 0xFF)]
    }

    mutating func add(_ name: String, _ data: Data, executable: Bool) {
        let n = Data(name.utf8)
        let offset = UInt32(body.count)
        let size = UInt32(data.count)
        // version needed, UTF-8 names, no compression, time, date (1 Jan 1980), checksum, sizes, name length, extra length
        var common = Data()
        common.append(contentsOf: Self.two(20))
        common.append(contentsOf: Self.two(0x0800))
        common.append(contentsOf: Self.two(0))
        common.append(contentsOf: Self.two(0))
        common.append(contentsOf: Self.two(0x21))
        common.append(contentsOf: Self.four(Self.crc(data)))
        common.append(contentsOf: Self.four(size))
        common.append(contentsOf: Self.four(size))
        common.append(contentsOf: Self.two(n.count))
        common.append(contentsOf: Self.two(0))

        body.append(contentsOf: Self.four(0x04034B50))
        body.append(common)
        body.append(n)
        body.append(data)

        let mode: UInt32 = executable ? 0o100755 : 0o100644
        index.append(contentsOf: Self.four(0x02014B50))
        index.append(contentsOf: Self.two(0x0314))      // made on Unix, so the permissions count
        index.append(common)
        index.append(contentsOf: Self.two(0))           // comment length
        index.append(contentsOf: Self.two(0))           // disk number
        index.append(contentsOf: Self.two(0))           // internal attributes
        index.append(contentsOf: Self.four(mode << 16))
        index.append(contentsOf: Self.four(offset))
        index.append(n)
        count += 1
    }

    func finish() -> Data {
        var out = body
        out.append(index)
        out.append(contentsOf: Self.four(0x06054B50))
        out.append(contentsOf: Self.two(0))
        out.append(contentsOf: Self.two(0))
        out.append(contentsOf: Self.two(count))
        out.append(contentsOf: Self.two(count))
        out.append(contentsOf: Self.four(UInt32(index.count)))
        out.append(contentsOf: Self.four(UInt32(body.count)))
        out.append(contentsOf: Self.two(0))
        return out
    }
}

// ---------- the page the new phone sees ----------
extension ShareServer {
    func appPage() -> String {
        var cards = ""
        for f in files {
            let android = f.name.hasSuffix(".apk")
            let steps = android
                ? "Tap Download, then open the file. If Android asks, allow your browser to install apps."
                : "Tap Download, then open the file from the Files app with AltStore, SideStore or TrollStore. An iPhone cannot install it without one of these tools."
            cards += "<div class=\"card\"><h2>\(android ? "Android" : "iPhone")</h2><p>\(steps)</p><a href=\"f/\(f.id)/\(f.name)\" download>Download \(f.name) (\(sizeText(f.size)))</a></div>\n"
        }
        return #"""
        <!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
        <title>Get Vyrel</title>
        <style>
        body{font-family:-apple-system,Roboto,Helvetica,Arial,sans-serif;background:#000;color:#fff;padding:18px;max-width:640px;margin:auto}
        h1 i{color:#e5283b;font-style:normal}h2{margin:0 0 8px;font-size:19px}p{color:#b3b3b3;line-height:1.5}
        .card{background:#121212;border-radius:14px;padding:16px;margin:14px 0}
        a{display:block;text-align:center;background:#e5283b;color:#fff;border-radius:26px;padding:14px;font-weight:700;text-decoration:none}
        </style></head><body>
        <h1>Get <i>Vyrel</i></h1>
        \#(cards)
        </body></html>
        """#
    }
}

// ---------- the screen ----------
struct ShareAppView: View {
    @StateObject private var server = ShareServer()
    @State private var hasAPK = FileManager.default.fileExists(atPath: AppPackage.apkURL.path)
    @State private var pickAPK = false
    @State private var busy = false
    @State private var problem = ""

    var body: some View {
        List {
            if server.running {
                Section {
                    VStack(spacing: 12) {
                        if let img = LocalNet.qr(server.address) {
                            Image(uiImage: img).interpolation(.none).resizable().scaledToFit()
                                .frame(width: 220, height: 220).padding(10).background(Color.white).cornerRadius(12)
                        }
                        Text("Scan this with the other phone's camera").font(.footnote).foregroundColor(Theme.muted)
                        Text(server.address).font(.system(size: 14, design: .monospaced)).textSelection(.enabled).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                } footer: { Text("Keep this screen open until the download finishes.") }
                Section {
                    Text("Downloads finished: \(server.sentCount)")
                    Button(role: .destructive) { server.stop() } label: { Label("Stop sharing", systemImage: "stop.circle.fill") }
                }
            } else {
                Section {
                    Button { start() } label: { Label(busy ? "Preparing..." : "Start sharing the app", systemImage: "antenna.radiowaves.left.and.right") }
                        .buttonStyle(PillButtonStyle())
                        .disabled(busy)
                        .listRowSeparator(.hidden)
                    if !problem.isEmpty { Text(problem).font(.footnote).foregroundColor(Theme.accent) }
                    if !server.error.isEmpty { Text(server.error).font(.footnote).foregroundColor(Theme.accent) }
                    Text("Both phones must be on the same Wi-Fi, or the other phone can join your Personal Hotspot. Your songs and account are not sent.")
                        .font(.footnote).foregroundColor(Theme.muted)
                }
                Section {
                    Button { pickAPK = true } label: { Label(hasAPK ? "Replace the Android app file" : "Add the Android app file (.apk)", systemImage: "doc.badge.plus") }
                    if hasAPK {
                        Button("Remove it", role: .destructive) {
                            try? FileManager.default.removeItem(at: AppPackage.apkURL)
                            hasAPK = false
                        }
                    }
                } header: { Text("Android") } footer: {
                    Text(hasAPK ? "Android phones will be offered this file."
                         : "The iPhone app cannot run on Android. If you have the Android version of Vyrel, add its .apk file here to share it too.")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Share the app")
        .onDisappear { server.stop() }
        .fileImporter(isPresented: $pickAPK, allowedContentTypes: [UTType(filenameExtension: "apk") ?? .data]) { result in
            addAPK(result)
        }
    }

    private func addAPK(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        guard url.pathExtension.lowercased() == "apk" else { problem = "Choose a file that ends in .apk."; return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            try data.write(to: AppPackage.apkURL, options: .atomic)
            hasAPK = true
            problem = ""
        } catch {
            problem = "Could not add the file: \(error.localizedDescription)"
        }
    }

    private func start() {
        busy = true
        problem = ""
        Task { @MainActor in
            do {
                let ipa = try await Task.detached { try AppPackage.makeIPA() }.value
                server.startApp(files: hasAPK ? [ipa, AppPackage.apkURL] : [ipa])
            } catch {
                problem = "Could not prepare the app: \(error.localizedDescription)"
            }
            busy = false
        }
    }
}
