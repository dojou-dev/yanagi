import Foundation
import Testing
import YanagiConversionProto
@testable import Yanagi

struct TypingTests {
    @Test(arguments: [
        ("今日はGitHubで開発する。", "今日は GitHub で開発する。"),
        ("第3章ではApple Neural Engineを使う", "第 3 章では Apple Neural Engine を使う"),
        ("「GitHub」、（API）。", "「GitHub」、（API）。"),
        ("CPU使用率は95%です。", "CPU 使用率は 95% です。"),
        ("速度は120km/sです。", "速度は 120 km/s です。"),
        ("16GBと3.5GHz、90°と25°C", "16 GB と 3.5 GHz、90° と 25 °C"),
        ("C++とC#でNode.jsを使う", "C++ と C# で Node.js を使う"),
        ("OAuth2とGPT-5とM2", "OAuth2 と GPT-5 と M2"),
        ("foo_16GB a16GB@foo.com https://example.com/16GB", "foo_16GB a16GB@foo.com https://example.com/16GB"),
        ("16GB@example.com", "16GB@example.com"),
        ("https://example.com?q=16GB", "https://example.com?q=16GB"),
        ("16GB.txt", "16GB.txt"),
        ("既存  の  空白  A  ", "既存  の  空白  A  "),
        ("あ・ア／漢字🙂", "あ・ア／漢字🙂"),
    ])
    func spacing(_ input: (String, String)) {
        let formatted = AutoSpacing.format(input.0)
        #expect(formatted == input.1)
        #expect(AutoSpacing.format(formatted) == formatted)
    }

    @Test func consecutiveCommits() {
        var document = ""
        for part in ["今日は", "GitHub", "で", "dojou", "を使う。", "CPU", "使用率は", "95%", "です。"] {
            document += AutoSpacing.format(part, after: document.last)
        }
        #expect(document == "今日は GitHub で dojou を使う。CPU 使用率は 95% です。")
        #expect(AutoSpacing.format("。", after: "B") == "。")
        #expect(AutoSpacing.format("GitHub", after: " ") == "GitHub")
    }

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

    @Test func spacingIsOptIn() throws {
        let suite = "YanagiTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = YanagiSettings(defaults: defaults)
        #expect(!settings.autoSpacing)
        settings.autoSpacing = true
        #expect(YanagiSettings(defaults: defaults).autoSpacing)
    }
}
