import SwiftUI

struct SettingsView: View {
    private typealias ViewState<Value> = State<Value>

    @ObservedObject private var settings = YanagiSettings.shared
    @ViewState private var statusMessage: String?

    var body: some View {
        Form {
            Section("Candidate Window") {
                Slider(
                    value: $settings.candidateFontSize,
                    in: YanagiSettings.candidateFontSizeRange,
                    step: 1
                ) {
                    Text("Candidate font size")
                } minimumValueLabel: {
                    Text("Small")
                } maximumValueLabel: {
                    Text("Large")
                }
                Text("\(Int(settings.candidateFontSize)) pt")
                    .foregroundStyle(.secondary)
                Stepper("Maximum visible rows: \(settings.maximumVisibleRows)",
                        value: $settings.maximumVisibleRows,
                        in: YanagiSettings.maximumVisibleRowsRange)
            }

            Section("Typing") {
                Picker("Switch Japanese / English", selection: $settings.inputModeShortcut) {
                    ForEach(InputModeShortcut.allCases, id: \.self) { shortcut in
                        Text(shortcut.label).tag(shortcut)
                    }
                }
                if settings.inputModeShortcut != .shiftSpace {
                    Text("Tap the key by itself to switch languages.")
                        .foregroundStyle(.secondary)
                }
                Toggle("Automatically insert spaces between Japanese and English",
                       isOn: $settings.spaceOnModeSwitch)
            }

            Section("Emoji") {
                Button("Clear recent emoji") {
                    RecentEmojiStore.shared.clear()
                    statusMessage = "Recent emoji cleared."
                }
                if let statusMessage {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}
