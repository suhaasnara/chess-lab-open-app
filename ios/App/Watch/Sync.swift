import Foundation
import WatchConnectivity
import ThinkAheadKit

/*
 The watch's half of the sync with the iPhone app (docs/01-design.md §2.3). The watch never needs the iPhone; when the
 iPhone app is there, it is a second place that keeps the same progress, and the source of truth.
 - Each result goes with transferUserInfo (watchOS queues it and delivers it in order, even hours later).
 - Delivery is "at least once": a result stays in the log until a state from the iPhone lists its rid; one not
   confirmed 10 minutes after it was sent, and no longer in watchOS's queue, is sent again (WatchProgress.toSend).
   The iPhone records each rid once, so a repeat is harmless.
 - A state (the iPhone's merged progress, a file) becomes the base; what it has recorded leaves the log.
*/
@MainActor
final class Sync: NSObject, ObservableObject {
    @Published private(set) var companion = false        // the iPhone app is installed
    @Published private(set) var syncedAt: Date? = UserDefaults.standard.object(forKey: "syncedAt") as? Date

    private weak var store: Store?
    private var session: WCSession? { WCSession.isSupported() ? WCSession.default : nil }

    func start(_ store: Store) {
        self.store = store
        guard let s = session else { return }
        s.delegate = self
        s.activate()
    }

    /// Hands what needs sending to watchOS: new results, and old ones that weren't confirmed in time.
    func flush() {
        guard let s = session, s.activationState == .activated, s.isCompanionAppInstalled, let store else { return }
        let queued = Set(s.outstandingUserInfoTransfers.compactMap { $0.userInfo["rid"] as? String })
        let due = store.progress.toSend(now: Store.now, outstanding: queued)
        guard !due.isEmpty else { return }
        for r in due { s.transferUserInfo(r.userInfo()) }
        store.markSent(due.map(\.rid))
    }

    /// The watch's whole progress, for an iPhone that lost it (`WatchHistory`; Store.apply). A file, as large as it needs
    /// to be; one at a time (an older one still waiting is replaced).
    func sendHistory(_ data: Data) {
        guard let s = session, s.activationState == .activated, s.isCompanionAppInstalled else { return }
        for t in s.outstandingFileTransfers where (t.file.metadata?["kind"] as? String) == "history" { t.cancel() }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("history-\(UUID().uuidString).json")
        do {
            try data.write(to: url, options: .atomic)
            s.transferFile(url, metadata: ["kind": "history"])
        } catch { print("[watch] history not sent: \(error)") }
    }

    private func refresh() {
        companion = session?.isCompanionAppInstalled ?? false
        flush()
    }

    fileprivate func received(_ data: Data) {
        guard let st = PhoneState.decode(data), let store else { return }
        store.apply(st)
        syncedAt = Date()
        UserDefaults.standard.set(syncedAt, forKey: "syncedAt")
        flush()                                                  // anything the state didn't include goes again later
    }
}

extension Sync: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        Task { @MainActor in self.refresh() }
    }

    nonisolated func sessionCompanionAppInstalledDidChange(_ session: WCSession) {
        Task { @MainActor in self.refresh() }
    }

    /// A history file reached the iPhone (or failed for good): the copy here is no longer needed.
    nonisolated func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        try? FileManager.default.removeItem(at: fileTransfer.file.fileURL)
    }

    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        guard (file.metadata?["kind"] as? String) == "state" else { return }
        // the file is deleted when this method returns: read it now
        guard let data = try? Data(contentsOf: file.fileURL) else { return }
        Task { @MainActor in self.received(data) }
    }
}
