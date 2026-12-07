import AppKit
import CoreAudio
import LigeroCore

/// Mute the microphone in every app with a shortcut (SPEC §4.14).
///
/// Idle cost: zero. Only a Carbon hotkey is registered. While muted, a
/// status item shows a crossed-out microphone and a CoreAudio listener on
/// the default input device follows a device change (AirPods connected
/// while muted stay muted); both exist only while muted. Turning the module
/// off unmutes.
@MainActor
final class MicModule: LigeroModule, MenuContributing {
    static let id = "mic"
    static let requiredPermissions: Set<Permission> = []

    static var descriptor: ModuleDescriptor {
        ModuleDescriptor(MicModule.self, titleKey: "module.mic.title", summaryKey: "module.mic.summary") {
            MicModule(context: $0)
        }
    }

    private let context: AppContext
    private let settings: MicSettings
    private var hotKey: HotKeyToken?
    /// Devices muted by this module and how to undo it.
    private var muted: [AudioObjectID: MicMuteMethod] = [:]
    private var indicator: NSStatusItem?
    private var deviceListener: AudioObjectPropertyListenerBlock?
    private let clickTarget = MicIndicatorTarget()

    init(context: AppContext) {
        self.context = context
        settings = context.settings.load(MicSettings.self, module: Self.id)
    }

    func start() {
        if let combo = settings.shortcut {
            hotKey = context.hotKeys.register(combo) { [weak self] in self?.toggle() }
        }
    }

    func stop() {
        if let hotKey { context.hotKeys.unregister(hotKey) }
        hotKey = nil
        if isMuted { unmute() }
    }

    var isMuted: Bool { !muted.isEmpty }

    func menuItems() -> [NSMenuItem] {
        let item = ClosureMenuItem(title: L(isMuted ? "mic.menu.unmute" : "mic.menu.mute")) { [weak self] in self?.toggle() }
        item.showShortcut(settings.shortcut)
        return [item]
    }

    func toggle() {
        isMuted ? unmute() : mute()
    }

    // MARK: Mute

    private func mute() {
        guard let device = CoreAudioInput.defaultDevice(), muteDevice(device) else {
            NSSound.beep()
            return
        }
        watchDefaultDevice()
        if settings.showIndicator { showIndicator() }
        Log.modules.info("Mic muted")
    }

    @discardableResult
    private func muteDevice(_ device: AudioObjectID) -> Bool {
        guard muted[device] == nil else { return true }
        let method = MicMuteMethod.choose(muteSettable: CoreAudioInput.isMuteSettable(device),
                                          volume: CoreAudioInput.volume(device))
        switch method {
        case .muteProperty:
            guard CoreAudioInput.setMute(device, true) else { return false }
        case .volume:
            guard CoreAudioInput.setVolume(device, 0) else { return false }
        case .unsupported:
            return false
        }
        muted[device] = method
        return true
    }

    private func unmute() {
        for (device, method) in muted {
            switch method {
            case .muteProperty: CoreAudioInput.setMute(device, false)
            case .volume(let v): CoreAudioInput.setVolume(device, v)
            case .unsupported: break
            }
        }
        muted.removeAll()
        stopWatchingDefaultDevice()
        hideIndicator()
        Log.modules.info("Mic unmuted")
    }

    // MARK: Device changes while muted

    private func watchDefaultDevice() {
        guard deviceListener == nil else { return }
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self, self.isMuted, let device = CoreAudioInput.defaultDevice() else { return }
                    self.muteDevice(device)
                }
            }
        }
        var addr = CoreAudioInput.defaultInputAddress
        if AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &addr, nil, block) == noErr {
            deviceListener = block
        }
    }

    private func stopWatchingDefaultDevice() {
        guard let block = deviceListener else { return }
        var addr = CoreAudioInput.defaultInputAddress
        AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &addr, nil, block)
        deviceListener = nil
    }

    // MARK: Indicator

    private func showIndicator() {
        guard indicator == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "mic.slash.fill", accessibilityDescription: L("mic.indicator"))
            image?.isTemplate = true
            button.image = image
            button.toolTip = L("mic.indicator")
            clickTarget.onClick = { [weak self] in self?.unmute() }
            button.target = clickTarget
            button.action = #selector(MicIndicatorTarget.clicked)
        }
        indicator = item
    }

    private func hideIndicator() {
        if let indicator { NSStatusBar.system.removeStatusItem(indicator) }
        indicator = nil
        clickTarget.onClick = {}
    }
}

/// Click target of the indicator (the module itself is not an NSObject).
@MainActor
private final class MicIndicatorTarget: NSObject {
    var onClick: @MainActor () -> Void = {}
    @objc func clicked() { onClick() }
}

/// Thin CoreAudio helpers for the default input device.
enum CoreAudioInput {
    static let defaultInputAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultInputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )

    static func defaultDevice() -> AudioObjectID? {
        var device = AudioObjectID(0)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = defaultInputAddress
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &device) == noErr,
              device != 0 else { return nil }
        return device
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeInput,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    static func isMuteSettable(_ device: AudioObjectID) -> Bool {
        var addr = address(kAudioDevicePropertyMute)
        guard AudioObjectHasProperty(device, &addr) else { return false }
        var settable: DarwinBoolean = false
        return AudioObjectIsPropertySettable(device, &addr, &settable) == noErr && settable.boolValue
    }

    @discardableResult
    static func setMute(_ device: AudioObjectID, _ on: Bool) -> Bool {
        var addr = address(kAudioDevicePropertyMute)
        var value: UInt32 = on ? 1 : 0
        return AudioObjectSetPropertyData(device, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value) == noErr
    }

    static func volume(_ device: AudioObjectID) -> Double? {
        var addr = address(kAudioDevicePropertyVolumeScalar)
        guard AudioObjectHasProperty(device, &addr) else { return nil }
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &value) == noErr else { return nil }
        return Double(value)
    }

    @discardableResult
    static func setVolume(_ device: AudioObjectID, _ v: Double) -> Bool {
        var addr = address(kAudioDevicePropertyVolumeScalar)
        var value = Float32(v)
        return AudioObjectSetPropertyData(device, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &value) == noErr
    }
}
