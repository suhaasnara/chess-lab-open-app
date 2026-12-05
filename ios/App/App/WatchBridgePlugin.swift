import Foundation
import UIKit
import Capacitor
import WatchConnectivity
import WidgetKit
import StoreKit
import WebKit
import ThinkAheadKit

/*
 WatchBridge v2 (docs/01-design.md §2.3): the bridge between the site running in this app (Open's
 shared/native.js watchSync) and the Apple Watch app. Brought over from the private app's bridge
 (tools/import_private_swift.py); v2 reverses the direction of the puzzles: the watch has its own sets and progress.

 Watch -> site: the watch sends each result with transferUserInfo (queued by watchOS, delivered in order, even hours
 later). Results are kept in a file here first ("pending"), then offered to the site: getPending() returns them, the
 site records each one with its own code and calls ack({rids}) for the ones it has recorded. A "results" event tells an
 open page that new ones arrived. Nothing is lost if the page isn't loaded: results wait in the file until acked.
 A result can arrive twice (the watch sends again what isn't confirmed); the site records each rid once.

 Site -> watch: sendState({json}) hands the site's merged progress (kind "state") to transferFile. A newer state
 replaces one still waiting, so the watch never gets an old one after a new one.

 status() also says which device the app runs on (device: "phone" or "pad", 22 Nov 2026), so the site names the right
 device and hides the watch and vibration rows on an iPad. An older site ignores the field.

 print() (26 Nov 2026, roadmap #267): window.print() does nothing in a WKWebView on iOS, so Players' Print had no
 effect in the app. This shows iOS's print sheet (UIPrintInteractionController) for the web view as it prints (its
 print style sheet applies), so the page can go to a printer or be saved as a PDF. Resolves {printed} when the sheet
 closes. Not watch-related, but this is the app's one plugin of its own.

 Roadmap #34 (28 Nov 2026), also not watch-related:
 - setGlance({json}): the page's forecast of what is due (ThinkAheadKit's Glance, from the review counters) goes to the
   App Group folder the home-screen widget reads, and the widget is asked to redraw when what it shows changed.
 - incoming(): what iOS handed the app while the page wasn't listening (a .pgn file, a widget's link; Incoming.swift),
   taken once. An "incoming" event says more arrived.
 - getHistory() / clearHistory() and a "history" event (3 Dec 2026, option B): when a state showed this iPhone has less
   progress than the watch (the app reinstalled, a reset, an older backup), the watch sends its whole progress back as a
   file (kind "history"). It waits here until the page has asked "Bring them in?" and answered.
 - share({name, text}): iOS's share sheet for a file the page made (a game's PGN): AirDrop, Messages, Mail, Save to
   Files, another chess app. Resolves {shared} when the sheet closes.
 - saveTo({name, text}) (4 Dec 2026, roadmap #199): iOS's Save to sheet (a document picker exporting a copy) for the
   backup, so a copy can go to iCloud Drive or any folder in Files. Resolves {saved, folder} or {saved: false}.
 - requestReview() (roadmap #481): asks iOS to show the App Store rating prompt. iOS decides whether it shows (at most
   3 times a year, never in TestFlight or a development build); the page picks the moment.
*/
@objc(WatchBridgePlugin)
public class WatchBridgePlugin: CAPPlugin, CAPBridgedPlugin, WCSessionDelegate {
    public let identifier = "WatchBridgePlugin"
    public let jsName = "WatchBridge"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "status", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getPending", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "ack", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "sendState", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "print", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "setGlance", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "incoming", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "share", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getHistory", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "clearHistory", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveTo", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "requestReview", returnType: CAPPluginReturnPromise)
    ]

    private let queue = DispatchQueue(label: "thinkahead.watchbridge")
    private var device = "phone"   // read once on the main thread in load(): "phone" or "pad"

    private var pendingURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("watch-pending.json")
    }

    override public func load() {
        device = UIDevice.current.userInterfaceIdiom == .pad ? "pad" : "phone"
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
        NotificationCenter.default.addObserver(forName: Incoming.arrived, object: nil, queue: .main) { [weak self] _ in
            self?.notifyListeners("incoming", data: [:], retainUntilConsumed: true)
        }
    }

    // MARK: the widget, files from other apps, the share sheet (roadmap #34)

    @objc func setGlance(_ call: CAPPluginCall) {
        guard let json = call.getString("json"), let g = Glance.decode(Data(json.utf8)) else { call.reject("not a glance"); return }
        let changed = g.write(now: Date().timeIntervalSince1970 * 1000)
        if changed { WidgetCenter.shared.reloadAllTimelines() }
        call.resolve(["written": Glance.url != nil, "changed": changed])
    }

    @objc func incoming(_ call: CAPPluginCall) {
        call.resolve(["items": Incoming.shared.take()])
    }

    @objc func share(_ call: CAPPluginCall) {
        guard let text = call.getString("text") else { call.reject("text missing"); return }
        // a plain file name: no folders, no hidden file, a .pgn ending
        var name = (call.getString("name") ?? "game.pgn").components(separatedBy: CharacterSet(charactersIn: "/\\:")).joined(separator: "-")
        name = String(name.drop { $0 == "." }.prefix(100))
        if name.isEmpty { name = "game.pgn" }
        if !name.lowercased().hasSuffix(".pgn") { name += ".pgn" }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("share-\(UUID().uuidString)")
        let url = dir.appendingPathComponent(name)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url, options: .atomic)
        } catch { call.reject("could not write the file: \(error.localizedDescription)"); return }
        DispatchQueue.main.async { [weak self] in
            guard let host = self?.bridge?.viewController else { call.reject("no view"); return }
            let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            sheet.completionWithItemsHandler = { _, completed, _, _ in
                try? FileManager.default.removeItem(at: dir)
                call.resolve(["shared": completed])
            }
            if let pop = sheet.popoverPresentationController {           // an iPad shows it as a popover
                pop.sourceView = host.view
                pop.sourceRect = CGRect(x: host.view.bounds.midX, y: host.view.bounds.midY, width: 1, height: 1)
                pop.permittedArrowDirections = []
            }
            host.present(sheet, animated: true)
        }
    }

    /// The Save to sheet's delegate, kept while the sheet is up (a picker holds its delegate weakly).
    private var saving: SaveTo?

    @objc func saveTo(_ call: CAPPluginCall) {
        guard let text = call.getString("text") else { call.reject("text missing"); return }
        // a plain file name: no folders, no hidden file, a .json ending
        var name = (call.getString("name") ?? "backup.json").components(separatedBy: CharacterSet(charactersIn: "/\\:")).joined(separator: "-")
        name = String(name.drop { $0 == "." }.prefix(100))
        if name.isEmpty { name = "backup.json" }
        if !name.lowercased().hasSuffix(".json") { name += ".json" }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("save-\(UUID().uuidString)")
        let url = dir.appendingPathComponent(name)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url, options: .atomic)
        } catch { call.reject("could not write the file: \(error.localizedDescription)"); return }
        DispatchQueue.main.async { [weak self] in
            guard let self, let host = self.bridge?.viewController else { try? FileManager.default.removeItem(at: dir); call.reject("no view"); return }
            if let old = self.saving { old.finish(nil) }                      // one sheet at a time
            let picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
            let d = SaveTo(dir: dir) { [weak self] folder in
                call.resolve(folder.map { ["saved": true, "folder": $0] } ?? ["saved": false])
                self?.saving = nil
            }
            picker.delegate = d
            self.saving = d
            host.present(picker, animated: true)
        }
    }

    @objc func requestReview(_ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let scene = self?.bridge?.viewController?.view.window?.windowScene else { call.resolve(["asked": false]); return }
            AppStore.requestReview(in: scene)
            call.resolve(["asked": true])
        }
    }

    // MARK: pending results (a JSON array of result objects, each with a unique "rid")

    private func readPending() -> [[String: Any]] {
        guard let data = try? Data(contentsOf: pendingURL),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return arr
    }

    private func writePending(_ arr: [[String: Any]]) {
        if let data = try? JSONSerialization.data(withJSONObject: arr) {
            try? data.write(to: pendingURL, options: .atomic)
        }
    }

    // MARK: the watch's history (option B, 3 Dec 2026)

    /// Where a history from the watch waits until the page has asked about it (only the newest is kept).
    private var historyURL: URL { pendingURL.deletingLastPathComponent().appendingPathComponent("watch-history.json") }

    /// The watch's whole progress, if one arrived and the page hasn't answered yet: {history} or {} when there is none.
    @objc func getHistory(_ call: CAPPluginCall) {
        queue.async {
            guard let data = try? Data(contentsOf: self.historyURL),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  (obj["kind"] as? String) == "history" else { call.resolve([:]); return }
            call.resolve(["history": obj])
        }
    }

    /// The page answered (brought it in, or not): forget it.
    @objc func clearHistory(_ call: CAPPluginCall) {
        queue.async { try? FileManager.default.removeItem(at: self.historyURL); call.resolve() }
    }

    // MARK: methods called by the site

    @objc func status(_ call: CAPPluginCall) {
        guard WCSession.isSupported() else {
            call.resolve(["device": device, "supported": false, "paired": false, "installed": false]); return
        }
        let s = WCSession.default
        call.resolve([
            "device": device,
            "supported": true,
            "activated": s.activationState == .activated,
            "paired": s.isPaired,
            "installed": s.isWatchAppInstalled,
            "reachable": s.isReachable,
            "outstandingFiles": s.outstandingFileTransfers.count
        ])
    }

    @objc func getPending(_ call: CAPPluginCall) {
        queue.async { call.resolve(["results": self.readPending()]) }
    }

    @objc func ack(_ call: CAPPluginCall) {
        let rids = Set((call.getArray("rids") as? [String]) ?? [])
        queue.async {
            let left = self.readPending().filter { !rids.contains(($0["rid"] as? String) ?? "") }
            self.writePending(left)
            call.resolve(["left": left.count])
        }
    }

    @objc func sendState(_ call: CAPPluginCall) {
        guard let json = call.getString("json") else { call.reject("json missing"); return }
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else {
            call.resolve(["sent": false, "why": "not activated"]); return
        }
        let s = WCSession.default
        guard s.isPaired, s.isWatchAppInstalled else {
            call.resolve(["sent": false, "why": s.isPaired ? "watch app not installed" : "no watch paired"]); return
        }
        // one state in flight at a time: an older one still waiting is replaced by this one
        for t in s.outstandingFileTransfers where (t.file.metadata?["kind"] as? String) == "state" {
            t.cancel()
            try? FileManager.default.removeItem(at: t.file.fileURL)
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("state-\(UUID().uuidString).json")
        do {
            try Data(json.utf8).write(to: url, options: .atomic)
            s.transferFile(url, metadata: ["kind": "state"])
            call.resolve(["sent": true, "bytes": json.utf8.count])
        } catch {
            call.reject("could not write the state: \(error.localizedDescription)")
        }
    }

    // MARK: printing the page

    @objc(print:) func printPage(_ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let web = self?.bridge?.webView, let host = self?.bridge?.viewController?.view else {
                call.reject("no web view"); return
            }
            let info = UIPrintInfo(dictionary: nil)
            info.outputType = .general
            info.jobName = "Think Ahead"
            let pc = UIPrintInteractionController.shared
            pc.printInfo = info
            pc.printFormatter = web.viewPrintFormatter()
            let done: UIPrintInteractionController.CompletionHandler = { _, completed, error in
                call.resolve(["printed": completed && error == nil])
            }
            if UIDevice.current.userInterfaceIdiom == .pad {
                // an iPad shows it as a popover, from the middle of the page
                pc.present(from: CGRect(x: host.bounds.midX, y: host.bounds.midY, width: 1, height: 1), in: host, animated: true, completionHandler: done)
            } else {
                pc.present(animated: true, completionHandler: done)
            }
        }
    }

    // MARK: WCSessionDelegate

    public func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    public func sessionDidBecomeInactive(_ session: WCSession) {}
    public func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }

    /// The watch was paired, or the watch app installed or removed (23 Nov 2026, his device test: a reinstalled watch app
    /// waited for Sync now). The page answers "watch" by syncing, so a fresh watch app gets the progress straight away.
    public func sessionWatchStateDidChange(_ session: WCSession) {
        let installed = session.isPaired && session.isWatchAppInstalled
        DispatchQueue.main.async { self.notifyListeners("watch", data: ["installed": installed]) }
    }

    /// A state reached the watch (or failed for good): its temporary file is no longer needed.
    public func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        try? FileManager.default.removeItem(at: fileTransfer.file.fileURL)
    }

    /// The watch's history (kind "history"), sent when a state showed this iPhone has less than the watch: kept until
    /// the page asks whether to bring it in. The file is deleted when this method returns, so it is copied now.
    public func session(_ session: WCSession, didReceive file: WCSessionFile) {
        guard (file.metadata?["kind"] as? String) == "history", let data = try? Data(contentsOf: file.fileURL) else { return }
        queue.async {
            try? data.write(to: self.historyURL, options: .atomic)
            DispatchQueue.main.async { self.notifyListeners("history", data: [:], retainUntilConsumed: true) }
        }
    }

    public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard (userInfo["kind"] as? String) == "result", let rid = userInfo["rid"] as? String else { return }
        queue.async {
            var arr = self.readPending()
            if !arr.contains(where: { ($0["rid"] as? String) == rid }) {
                arr.append(userInfo)
                self.writePending(arr)
            }
            let n = arr.count
            DispatchQueue.main.async { self.notifyListeners("results", data: ["count": n], retainUntilConsumed: true) }
        }
    }
}

/* The app's main screen: Capacitor's view controller plus this app's own plugin, registered before the page loads, so
   window.Capacitor.Plugins.WatchBridge is there from the first script.
   No pinch-zoom in the app (18 Nov 2026, his first run on the phone): a page zoomed in by accident scrolled sideways and
   couldn't be reset. The website keeps pinch-zoom; the app's pages are laid out for the phone. */
class ThinkAheadViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(WatchBridgePlugin())
        if let sv = webView?.scrollView {
            sv.pinchGestureRecognizer?.isEnabled = false
            sv.minimumZoomScale = 1
            sv.maximumZoomScale = 1
            sv.bouncesZoom = false
        }
        #if DEBUG
        loadDemoState()
        #endif
    }

    #if DEBUG
    /* App Store screenshots only (tools/store_screenshots, roadmap CLR-545); compiled out of Release, so nothing of it
       ships. `xcrun simctl launch <iPhone> <bundle id> -demoState demo-state.json`, with that file copied into the
       app's Library folder first: {"state": {localStorage key: string value}, "script": "optional JS"}, written by
       tools/store_screenshots/demo_state.js. Before the page's first script, the page's storage is cleared and filled
       from "state" (once per launch: later loads in the same run keep what the page saved), so every screenshot starts
       from the same made-up progress; "script" runs once the page has loaded (the screenshot tool's helpers), with
       `-demoPage <name>` as window.demoPage: which screen to show (a launch argument, as a thinkahead:// link makes
       iOS ask "Open in Think Ahead?" first). */
    private func loadDemoState() {
        guard let name = UserDefaults.standard.string(forKey: "demoState"), !name.contains("/"),
              let data = FileManager.default.contents(atPath: NSHomeDirectory() + "/Library/" + name),
              let file = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let state = file["state"] as? [String: String],
              let stateData = try? JSONSerialization.data(withJSONObject: state),
              let json = String(data: stateData, encoding: .utf8)
        else { return }
        let fill = """
        (function(){ if(sessionStorage.getItem('demo-loaded')) return; localStorage.clear();
          const m=\(json); for(const k in m) localStorage.setItem(k,m[k]); sessionStorage.setItem('demo-loaded','1') })();
        """
        let ucc = webView?.configuration.userContentController
        ucc?.addUserScript(WKUserScript(source: fill, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        if let script = file["script"] as? String, !script.isEmpty {
            let page = UserDefaults.standard.string(forKey: "demoPage") ?? ""
            let arg = String(data: (try? JSONSerialization.data(withJSONObject: [page])) ?? Data(), encoding: .utf8) ?? "[\"\"]"
            ucc?.addUserScript(WKUserScript(source: "window.demoPage=\(arg)[0];\n" + script,
                                            injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
    }
    #endif
}

/// The Save to sheet's delegate: says which folder the copy went to (its name only), or nil when cancelled, once, then
/// removes the temporary copy.
final class SaveTo: NSObject, UIDocumentPickerDelegate {
    private let dir: URL
    private var done: ((String?) -> Void)?

    init(dir: URL, done: @escaping (String?) -> Void) { self.dir = dir; self.done = done }

    func finish(_ folder: String?) {
        try? FileManager.default.removeItem(at: dir)
        done?(folder); done = nil
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        finish(urls.first.map { $0.deletingLastPathComponent().lastPathComponent } ?? "Files")
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finish(nil) }
}
