// YanagiSettings — Yanagi’s local settings.
//
// #39: a process-wide singleton reading/writing UserDefaults directly,
// same pattern (.shared) as RecentEmojiStore/EmojiShortcodeDictionary.
// The settings window and the candidate window run in the same process,
// so @Published changes reach both immediately — no cross-process sync
// needed.

import Combine
import Foundation

final class YanagiSettings: ObservableObject {

    static let shared = YanagiSettings()

    private enum Keys {
        static let spaceOnModeSwitch = "YanagiSpaceOnModeSwitch"
        static let inputModeShortcut = "YanagiInputModeShortcut"
        static let maximumVisibleRows = "YanagiMaximumVisibleRows"
        static let candidateFontSize = "YanagiCandidateFontSize"
    }

    static let defaultCandidateFontSize: Double = 15
    /// Lower bound is roughly the smallest still-legible glyph size;
    /// upper bound keeps the candidate window from growing unreasonably
    /// wide. Neither is measured — both are common-sense values.
    static let candidateFontSizeRange: ClosedRange<Double> = 11...24

    static let maximumVisibleRowsRange = 1...20

    private let defaults: UserDefaults

    /// Font size for CandidateListView's candidate text. Defaults to the
    /// value that was previously hardcoded (15pt), so the look is
    /// unchanged until the user actually opens the settings window.
    @Published var candidateFontSize: Double {
        didSet {
            defaults.set(candidateFontSize, forKey: Keys.candidateFontSize)
        }
    }

    @Published var maximumVisibleRows: Int {
        didSet { defaults.set(maximumVisibleRows, forKey: Keys.maximumVisibleRows) }
    }

    @Published var inputModeShortcut: InputModeShortcut {
        didSet { defaults.set(inputModeShortcut.rawValue, forKey: Keys.inputModeShortcut) }
    }

    @Published var spaceOnModeSwitch: Bool {
        didSet { defaults.set(spaceOnModeSwitch, forKey: Keys.spaceOnModeSwitch) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        spaceOnModeSwitch = defaults.bool(forKey: Keys.spaceOnModeSwitch)
        inputModeShortcut = defaults.string(forKey: Keys.inputModeShortcut)
            .flatMap(InputModeShortcut.init(rawValue:)) ?? .shiftSpace
        let rows = defaults.object(forKey: Keys.maximumVisibleRows) as? Int ?? 10
        let range = Self.maximumVisibleRowsRange
        maximumVisibleRows = min(max(rows, range.lowerBound), range.upperBound)
        let stored = defaults.object(forKey: Keys.candidateFontSize) as? Double
        let raw = stored ?? Self.defaultCandidateFontSize
        self.candidateFontSize = Swift.min(
            Swift.max(raw, Self.candidateFontSizeRange.lowerBound),
            Self.candidateFontSizeRange.upperBound
        )
    }
}
