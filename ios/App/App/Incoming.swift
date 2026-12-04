import Foundation
import UIKit
import ThinkAheadKit

/*
 What the system hands the app to open (roadmap #34), kept until the page takes it (WatchBridge.incoming()):
 - a .pgn file: from Files, Mail, Safari's downloads, AirDrop, or "Open in Think Ahead" in another app's share sheet
   (Info.plist declares the PGN type, so iOS offers this app for it). Its text is read here (PGN.text: any common
   encoding, at most 8 MB, nothing that isn't a PGN), then the page asks where it goes.
 - a link from the widget (thinkahead://open#drills): the page it names; or from the puzzle widget
   (thinkahead://puzzle?id=00FF5, roadmap #479): that puzzle, opened in Tactics.
 On a cold start the page isn't loaded yet when iOS hands over the file, so items wait here and the page asks for them
 when it starts; while it runs, a notification tells WatchBridge, which tells the page ("incoming").
*/
final class Incoming {
    static let shared = Incoming()
    static let arrived = Notification.Name("ThinkAheadIncoming")

    private let lock = NSLock()
    private var items: [[String: Any]] = []

    /// Takes what is waiting (oldest first) and clears it.
    func take() -> [[String: Any]] {
        lock.lock(); defer { lock.unlock() }
        let out = items
        items = []
        return out
    }

    private func add(_ item: [String: Any]) {
        lock.lock()
        items.append(item)
        if items.count > 10 { items.removeFirst(items.count - 10) }   // never a growing pile
        lock.unlock()
        DispatchQueue.main.async { NotificationCenter.default.post(name: Incoming.arrived, object: nil) }
    }

    func handle(_ contexts: Set<UIOpenURLContext>) {
        for c in contexts { handle(c.url, inPlace: c.options.openInPlace) }
    }

    func handle(_ url: URL, inPlace: Bool) {
        if url.scheme == "thinkahead" {
            if url.host == "puzzle" {
                let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value ?? ""
                if id.range(of: "^[A-Za-z0-9]{1,16}$", options: .regularExpression) != nil { add(["kind": "puzzle", "id": id]) }
            } else {
                open("#" + (url.fragment ?? ""))
            }
            return
        }
        guard url.isFileURL else { return }
        DispatchQueue.global(qos: .userInitiated).async { self.read(url, inPlace: inPlace) }
    }

    /// A page to open (a widget's link, an App Shortcut): only a page name, "#" and lowercase letters, as the
    /// reminder's taps (shared/native.js).
    func open(_ hash: String) {
        if hash.range(of: "^#[a-z]{1,20}$", options: .regularExpression) != nil { add(["kind": "open", "hash": hash]) }
    }

    private func read(_ url: URL, inPlace: Bool) {
        // a file opened in place (still in Files, iCloud Drive, another app's folder) is read through its security scope
        // and a file coordinator (it may still be downloading); a copy handed to this app is removed once read
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        var data: Data?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [.withoutChanges], error: &err) { u in
            if let size = try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 8 << 20 { return }
            data = try? Data(contentsOf: u)
        }
        let name = String(url.lastPathComponent.prefix(120))
        if !inPlace, isOurs(url) { try? FileManager.default.removeItem(at: url) }
        guard let data, let text = PGN.text(data) else {
            add(["kind": "pgn-error", "name": name]); return
        }
        add(["kind": "pgn", "name": name, "text": text])
    }

    /// A copy iOS made for this app (Documents/Inbox, or the app's tmp folder), never a file of the user's: the backups
    /// in Documents stay, wherever they are opened from.
    private func isOurs(_ url: URL) -> Bool {
        let p = url.resolvingSymlinksInPath().standardizedFileURL.path
        let inbox = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Documents/Inbox").resolvingSymlinksInPath().path
        let tmp = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().standardizedFileURL.path
        return p.hasPrefix(inbox + "/") || p.hasPrefix(tmp + "/")
    }
}
