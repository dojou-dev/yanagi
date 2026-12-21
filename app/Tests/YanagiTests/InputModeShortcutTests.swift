import Cocoa
import Testing
@testable import Yanagi

struct InputModeShortcutTests {
    @Test func spaceOnModeSwitchDefaultsOffAndPersists() throws {
        let name = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = YanagiSettings(defaults: defaults)
        #expect(!settings.spaceOnModeSwitch)
        for enabled in [true, false] {
            settings.spaceOnModeSwitch = enabled
            #expect(YanagiSettings(defaults: defaults).spaceOnModeSwitch == enabled)
        }
    }

    @Test func spaceOnModeSwitchRequiresNonWhitespaceBeforeCaret() {
        for before in ["今日は", "GitHub"] {
            #expect(YanagiInputController.needsSpaceAfterSwitch(before: before))
            #expect(!YanagiInputController.needsSpaceAfterSwitch(before: before + " "))
        }
        for before in [nil, "", "語　", "a\t", "a\n", "語\r\n"] {
            #expect(!YanagiInputController.needsSpaceAfterSwitch(before: before))
        }
    }

    @Test func savesChoiceAndDefaultsToShiftSpace() throws {
        let name = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = YanagiSettings(defaults: defaults)
        #expect(settings.inputModeShortcut == .shiftSpace)
        for shortcut in InputModeShortcut.allCases {
            settings.inputModeShortcut = shortcut
            #expect(YanagiSettings(defaults: defaults).inputModeShortcut == shortcut)
        }
    }

    private func event(_ code: UInt16, _ flags: NSEvent.ModifierFlags, _ time: TimeInterval,
                       type: NSEvent.EventType = .flagsChanged) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: type, location: .zero, modifierFlags: flags, timestamp: time,
            windowNumber: 0, context: nil, characters: "", charactersIgnoringModifiers: "",
            isARepeat: false, keyCode: code
        ))
    }

    @Test(arguments: InputModeShortcut.allCases)
    func onlySelectedSideTogglesOnRelease(_ shortcut: InputModeShortcut) throws {
        var tap = ModifierTap()
        for (code, flag, choice): (UInt16, NSEvent.ModifierFlags, InputModeShortcut) in [
            (56, .shift, .leftShift), (60, .shift, .rightShift),
            (58, .option, .leftOption), (61, .option, .rightOption)
        ] {
            let down = try event(code, flag, 0)
            let up = try event(code, [], 0.15)
            let onPress = tap.handle(down, shortcut: shortcut)
            let onRelease = tap.handle(up, shortcut: shortcut)
            #expect(!onPress)
            #expect(onRelease == (choice == shortcut))
        }
    }

    @Test func duplicateRightOptionEventsToggleOnceOnFirstRelease() throws {
        var tap = ModifierTap()
        let events = [
            try event(61, .option, 0), try event(61, .option, 0.002),
            try event(61, [], 0.18), try event(61, [], 0.181)
        ]
        let results = events.map { tap.handle($0, shortcut: .rightOption) }
        #expect(results == [false, false, true, false])
    }

    @Test func duplicatePressDoesNotRestartTimerOrRestoreCancelledTap() throws {
        let down = try event(61, .option, 0)
        let duplicate = try event(61, .option, 0.004)
        for sequence in [
            [down, duplicate, try event(61, [], 0.302)],
            [down, try event(0, .option, 0.002, type: .keyDown), duplicate, try event(61, [], 0.18)],
            [down, try event(58, .option, 0.002), duplicate, try event(61, [], 0.18)]
        ] {
            var tap = ModifierTap()
            for event in sequence {
                let toggled = tap.handle(event, shortcut: .rightOption)
                #expect(!toggled)
            }
        }
    }

    @Test func ignoresHoldsAndChords() throws {
        let down = try event(60, .shift, 0)
        let up = try event(60, [], 0.2)
        for sequence in [
            [down, try event(60, [], 0.3)],
            [down, try event(0, .shift, 0.1, type: .keyDown), up],
            [down, try event(58, [.shift, .option], 0.1), try event(58, .shift, 0.15), up],
            [try event(56, .shift, 0), down, try event(56, .shift, 0.1), up],
            [up]
        ] {
            var tap = ModifierTap()
            for e in sequence {
                let toggled = tap.handle(e, shortcut: .rightShift)
                #expect(!toggled)
            }
        }
    }
}
