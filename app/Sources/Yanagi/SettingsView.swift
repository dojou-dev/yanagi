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
                Toggle(isOn: $settings.autoSpacing) {
                    Text("Auto Spacing")
                    Text("Add spaces between Japanese and English or numbers, and before common units.")
                }
                Text("Press Shift-Space to switch between Japanese and English.")
                    .foregroundStyle(.secondary)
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
