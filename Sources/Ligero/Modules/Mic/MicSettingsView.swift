import LigeroCore
import SwiftUI

struct MicSettingsView: View {
    @ObservedObject var model: SettingsModel
    @StateObject private var recorder = ShortcutRecorder()

    private var settings: MicSettings { model.settings(MicSettings.self, module: MicModule.id) }

    var body: some View {
        Form {
            Section(L("mic.settings.behaviour")) {
                HStack {
                    Text(L("mic.settings.shortcut"))
                    Spacer()
                    ShortcutButton(recorder: recorder, id: "mic", combo: settings.shortcut) { combo in
                        model.update(MicSettings.self, module: MicModule.id) { $0.shortcut = combo }
                    }
                }
                Toggle(L("mic.settings.indicator"), isOn: Binding(
                    get: { settings.showIndicator },
                    set: { v in model.update(MicSettings.self, module: MicModule.id) { $0.showIndicator = v } }
                ))
                Text(L("mic.settings.hint")).font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onDisappear { recorder.stop() }
    }
}
