import AppKit
import LigeroCore

/// Now-playing info and media controls for the notch (SPEC §4.4).
///
/// Idle cost: zero. Spotify and Music post a distributed notification only
/// when playback changes; nothing is polled. When the notch opens before any
/// notification arrived, one AppleScript query asks the running player
/// (macOS asks the user once for permission to control it). The controls
/// post the system media keys, so they drive whatever app is playing.
@MainActor
final class NowPlayingCenter {
    private(set) var current: NowPlaying?
    var onChange: @MainActor (NowPlaying?) -> Void = { _ in }
    private var tokens: [NSObjectProtocol] = []
    private var queried = false

    enum Key: Int32 {
        case playPause = 16, next = 17, previous = 18 // NX_KEYTYPE_*
    }

    func start() {
        guard tokens.isEmpty else { return }
        let center = DistributedNotificationCenter.default()
        for name in NowPlayingParser.notifications.keys {
            tokens.append(center.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { [weak self] note in
                // Parsed here: the result is Sendable, the userInfo isn't.
                let playing = NowPlayingParser.parse(notification: note.name.rawValue,
                                                     userInfo: note.userInfo as? [String: Any] ?? [:])
                MainActor.assumeIsolated { self?.update(playing) }
            })
        }
    }

    func stop() {
        let center = DistributedNotificationCenter.default()
        for t in tokens { center.removeObserver(t) }
        tokens.removeAll()
        current = nil
        queried = false
    }

    /// Called when the notch opens: ask the player once if nothing is known.
    func refreshIfNeeded() {
        guard current == nil, !queried else { return }
        queried = true
        for bundle in [NowPlayingParser.spotifyBundle, NowPlayingParser.musicBundle]
        where !NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty {
            var error: NSDictionary?
            let result = NSAppleScript(source: NowPlayingParser.query(bundle: bundle))?.executeAndReturnError(&error)
            if let text = result?.stringValue, let playing = NowPlayingParser.parse(appleScript: text, player: bundle) {
                update(playing)
                return
            }
        }
    }

    private func update(_ playing: NowPlaying?) {
        // A stopped player clears only its own track.
        if playing == nil, current != nil { current = nil } else if let playing { current = playing }
        onChange(current)
    }

    /// Posts a system media key (down + up), like the keyboard's own keys.
    func press(_ key: Key) {
        for down in [true, false] {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00)
            let data1 = Int((key.rawValue << 16) | ((down ? 0xA : 0xB) << 8))
            let event = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags, timestamp: 0,
                                           windowNumber: 0, context: nil, subtype: 8, data1: data1, data2: -1)
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }
}
