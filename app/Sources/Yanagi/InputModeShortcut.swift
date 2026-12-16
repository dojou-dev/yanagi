import Cocoa
import Carbon.HIToolbox

enum InputModeShortcut: String, CaseIterable {
    case shiftSpace, rightShift, leftShift, rightOption, leftOption

    var label: String {
        switch self {
        case .shiftSpace: "Shift-Space"
        case .rightShift: "Right Shift"
        case .leftShift: "Left Shift"
        case .rightOption: "Right Option"
        case .leftOption: "Left Option"
        }
    }

    var modifier: (code: Int, flag: NSEvent.ModifierFlags)? {
        switch self {
        case .shiftSpace: nil
        case .rightShift: (kVK_RightShift, .shift)
        case .leftShift: (kVK_Shift, .shift)
        case .rightOption: (kVK_RightOption, .option)
        case .leftOption: (kVK_Option, .option)
        }
    }
}

struct ModifierTap {
    private var pending: (shortcut: InputModeShortcut, start: TimeInterval)?
    private var previous: NSEvent.ModifierFlags = []

    // Observe key downs even when Yanagi won't consume them (e.g. Option shortcuts).
    mutating func handle(_ event: NSEvent, shortcut: InputModeShortcut) -> Bool {
        let flags = event.modifierFlags.intersection([.shift, .option, .control, .command, .function])
        defer { if event.type == .flagsChanged { previous = flags } }
        let press = pending
        pending = nil
        guard event.type == .flagsChanged, let modifier = shortcut.modifier,
              Int(event.keyCode) == modifier.code else { return false }

        if flags == modifier.flag {
            if previous.isEmpty {
                pending = (shortcut, event.timestamp)
            } else if previous == flags, press?.shortcut == shortcut {
                // Some clients deliver flagsChanged twice. Keep the original tap deadline.
                pending = press
            }
        } else if flags.isEmpty, let press, press.shortcut == shortcut {
            return (0..<0.3).contains(event.timestamp - press.start)
        }
        return false
    }
}
