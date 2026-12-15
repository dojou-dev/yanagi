import Testing
import YanagiConversionProto
@testable import Yanagi

struct TypingTests {
    @Test func englishComposition() {
        var input = EnglishInput()
        #expect(input.handle(.with { $0.namedKey = .keyBackspace }) == .passThrough)
        for c in "Apple Neural Enginex" {
            let key = Dojou_Ime_V1_KeyEvent.with {
                if c == " " { $0.namedKey = .keySpace } else { $0.character = String(c) }
            }
            #expect(input.handle(key) == .update)
        }
        #expect(input.handle(.with { $0.namedKey = .keyBackspace }) == .update)
        #expect(input.handle(.with { $0.namedKey = .keyEnter }) == .commit)
        #expect(input.text == "Apple Neural Engine")
        #expect(input.handle(nil) == .passThrough)
        #expect(input.handle(.with { $0.namedKey = .keyEscape }) == .update)
        #expect(input.text.isEmpty)
        #expect(input.handle(.with { $0.namedKey = .keyEnter }) == .passThrough)
    }
}
