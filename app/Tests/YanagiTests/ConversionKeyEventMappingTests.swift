import Cocoa
import Testing
@testable import Yanagi

struct ConversionKeyEventMappingTests {
    private func event(_ code: UInt16, flags: NSEvent.ModifierFlags = []) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags.union(.function),
            timestamp: 0, windowNumber: 0, context: nil, characters: "",
            charactersIgnoringModifiers: "", isARepeat: false, keyCode: code
        ))
    }

    @Test func conversionKeysDuringComposition() throws {
        let codes: [UInt16] = [0x61, 0x62, 0x64, 0x65, 0x6D]
        let keys = try codes.map { code in
            ConversionKeyEventMapping.keyEvent(for: try event(code), hasPreedit: true)?.namedKey
        }
        #expect(keys == [.keyF6, .keyF7, .keyF8, .keyF9, .keyF10])
    }

    @Test(arguments: [false, true])
    func shiftSpaceKeepsItsModifierDuringComposition(_ hasPreedit: Bool) throws {
        let space = try event(0x31, flags: .shift)
        let key = try #require(ConversionKeyEventMapping.keyEvent(for: space, hasPreedit: hasPreedit))
        #expect(key.namedKey == .keySpace)
        #expect(key.modifiers == [.shift])
    }

    @Test func preservesAppShortcuts() throws {
        let plain = try event(0x62)
        #expect(ConversionKeyEventMapping.keyEvent(for: plain, hasPreedit: false) == nil)
        for flag in [NSEvent.ModifierFlags.shift, .control, .option, .command] {
            let shortcut = try event(0x62, flags: flag)
            #expect(ConversionKeyEventMapping.keyEvent(for: shortcut, hasPreedit: true) == nil)
        }
    }
}
