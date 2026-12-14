import Foundation
import Testing
@testable import Yanagi

struct CandidateWindowTests {
    @Test func rowLimitPersists() throws {
        let suite = "YanagiTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = YanagiSettings(defaults: defaults)
        #expect(settings.maximumVisibleRows == 10)
        settings.maximumVisibleRows = 4
        #expect(YanagiSettings(defaults: defaults).maximumVisibleRows == 4)
    }

    @MainActor @Test func focusRemainsVisible() {
        #expect(CandidateListView.visibleRowRange(count: 0, focus: nil, limit: 10) == 0..<0)
        #expect(CandidateListView.visibleRowRange(count: 25, focus: nil, limit: 4) == 0..<4)
        #expect(CandidateListView.visibleRowRange(count: 25, focus: 12, limit: 4) == 11..<15)
        for limit in [1, 4, 10, 20] {
            for focus in 0..<15 {
                let rows = CandidateListView.visibleRowRange(count: 15, focus: focus, limit: limit)
                #expect(rows.contains(focus))
                #expect(rows.count == min(15, limit))
                #expect(rows.lowerBound >= 0 && rows.upperBound <= 15)
            }
        }
    }
}
