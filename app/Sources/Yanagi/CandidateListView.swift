// CandidateListView — minimal SwiftUI candidate list.
//
// M2 scope only: a plain vertical list, focused candidate highlighted.
// No preview pane — that's M3c, and out of scope entirely (#15: mozc's
// OSS build has no usage-dictionary data to show). Visual design here
// is deliberately basic (system font, a material background, a
// highlight color) rather than invested in, since M3 revisits this
// file's contents wholesale.

import SwiftUI

struct CandidateListView: View {
    @ObservedObject var state: CandidateListState
    /// #39: observed via `@ObservedObject`, same as `state`, so a font
    /// size change in the settings window reaches whatever candidate
    /// window is currently on screen immediately rather than waiting for
    /// the next keystroke — just reading `YanagiSettings.shared` directly
    /// wouldn't trigger a SwiftUI redraw.
    @ObservedObject private var settings = YanagiSettings.shared

    /// M3a (#13): was a step-change (`background(condition ? color :
    /// .clear)` with no animation) — the highlight jumped instantly
    /// between candidates instead of visibly tracking arrow-key
    /// movement. A `matchedGeometryEffect` slide was tried first but
    /// conflicted with M3b's (#14) scrolling; a plain cross-fade doesn't
    /// have that per-row geometry coupling.
    private static let highlightAnimation = Animation.spring(response: 0.28, dampingFraction: 0.82)

    /// M3b/M3d follow-up (#14, #16, #21): earlier revisions rendered
    /// the *full* candidate list inside a `ScrollView` and called
    /// `ScrollViewReader.scrollTo(focusedID)` on every focus change to
    /// keep the highlight in view. That `scrollTo` turned out to be
    /// unreliable specifically in this app's setup — a `ScrollView`
    /// inside `NSHostingView`-hosted SwiftUI content floating in a
    /// plain `NSPanel`, not a normal SwiftUI window scene. Confirmed via
    /// file-based logging (Unified Logging/`NSLog` itself wasn't
    /// reaching `log stream` for this IMKit process, for reasons never
    /// pinned down) that `state.focusedID` advanced correctly and
    /// `scrollTo` was *called* on every single keystroke, all the way
    /// through a candidate list — yet the on-screen highlight still
    /// visibly froze partway through. Four different fixes aimed at
    /// *how* scrollTo was invoked (animated vs. not, `Grid` vs.
    /// `LazyVGrid`, deferring a runloop turn, skipping redundant
    /// `panel.setFrame` calls) all failed to change that.
    //
    // The fix here sidesteps the whole API rather than continuing to
    // chase it: instead of rendering everything and asking SwiftUI to
    // scroll to the focused one, `visibleRows` computes a bounded
    // *window* of rows around `focusedID` itself and only that window
    // is ever rendered. There's no scroll position for anything to fail
    // to update — "keeping the focused candidate in view" is just
    // "compute a slice that contains it", recomputed fresh on every
    // `focusedID` change like any other SwiftUI state.

    /// M3d (#16): emoji/kaomoji candidates (`Candidate.isPictograph`,
    /// see `CandidateListState`) render as fixed-size grid cells instead
    /// of full-width rows — a `9`-wide grid of 26pt glyphs reads far
    /// better than a scroll of one-per-line rows.
    ///
    /// Not `private`: M4's shortcode search (#19, YanagiInputController)
    /// reuses this same grid for its own results and needs the same
    /// column count to compute Up/Down as "±one grid row" the way this
    /// view lays them out — see YanagiInputController's
    /// `moveShortcodeFocus`.
    static let gridColumnCount = 9
    private static let gridCellSize: CGFloat = 26

    /// One visual row of the list: either a single plain-text candidate,
    /// or a full row of up to `gridColumnCount` pictograph candidates.
    /// `groupedCandidates`/`allRows` build these from `state.candidates`
    /// (see their docs); `visibleRows` windows them for `body`.
    private enum Row: Identifiable {
        case text(CandidateListState.Candidate)
        case grid([CandidateListState.Candidate])

        var id: Int {
            switch self {
            case .text(let candidate): return candidate.id
            case .grid(let candidates): return candidates.first?.id ?? -1
            }
        }

        func contains(candidateID: Int) -> Bool {
            switch self {
            case .text(let candidate): return candidate.id == candidateID
            case .grid(let candidates): return candidates.contains { $0.id == candidateID }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(visibleRows) { row in
                switch row {
                case .text(let candidate):
                    self.row(for: candidate)
                case .grid(let candidates):
                    pictographRow(candidates)
                }
            }
        }
        .padding(4)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .fixedSize(horizontal: true, vertical: false)
        .animation(Self.highlightAnimation, value: state.focusedID)
    }

    /// Splits `state.candidates` into consecutive runs sharing the same
    /// `isPictograph` value, preserving order — e.g. for "かお":
    /// [顔, かお, カオ, 買お] (text) then [☠️, ☹️, ☺️, …] (pictograph).
    /// Candidates aren't pre-grouped by mozc itself (see
    /// `CandidateListState.Candidate.isPictograph`).
    private var groupedCandidates: [[CandidateListState.Candidate]] {
        state.candidates.reduce(into: [[CandidateListState.Candidate]]()) { groups, candidate in
            if groups.last?.first?.isPictograph == candidate.isPictograph {
                groups[groups.count - 1].append(candidate)
            } else {
                groups.append([candidate])
            }
        }
    }

    /// Flattens `groupedCandidates` into `Row`s: one `Row.text` per
    /// plain candidate, one `Row.grid` per `gridColumnCount`-sized chunk
    /// of a pictograph run.
    private var allRows: [Row] {
        groupedCandidates.flatMap { group -> [Row] in
            guard group.first?.isPictograph == true else {
                return group.map { .text($0) }
            }
            return stride(from: 0, to: group.count, by: Self.gridColumnCount).map { start in
                .grid(Array(group[start..<min(start + Self.gridColumnCount, group.count)]))
            }
        }
    }

    private var visibleRows: [Row] {
        let rows = allRows
        let focus = state.focusedID.flatMap { id in
            rows.firstIndex { $0.contains(candidateID: id) }
        }
        let range = Self.visibleRowRange(count: rows.count, focus: focus, limit: settings.maximumVisibleRows)
        return Array(rows[range])
    }

    // Keep the focused row near the center, favoring the next row for even limits.
    static func visibleRowRange(count: Int, focus: Int?, limit: Int) -> Range<Int> {
        let length = min(count, limit)
        let start = min(max(0, (focus ?? 0) - (length - 1) / 2), count - length)
        return start..<(start + length)
    }

    @ViewBuilder
    private func pictographRow(_ candidates: [CandidateListState.Candidate]) -> some View {
        HStack(spacing: 4) {
            ForEach(candidates) { candidate in
                Text(candidate.text)
                    .font(.system(size: 20))
                    .frame(width: Self.gridCellSize, height: Self.gridCellSize)
                    .background(candidate.id == state.focusedID ? Color.accentColor.opacity(0.25) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(candidate.text)
                    .accessibilityAddTraits(candidate.id == state.focusedID ? [.isSelected] : [])
            }
            if candidates.count < Self.gridColumnCount {
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func row(for candidate: CandidateListState.Candidate) -> some View {
        HStack(spacing: 6) {
            Text("\(candidate.id + 1)")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 14, alignment: .trailing)
            Text(candidate.text)
                .font(.system(size: settings.candidateFontSize))
            if candidate.hasSubCandidates {
                // Visual cue that further variants (half/full-width
                // etc., under "そのほかの文字種" and similar) are one
                // more press away — only ever true for the focused row
                // (see CandidateListState.Candidate.hasSubCandidates),
                // so there's nothing to show on rows the user hasn't
                // reached yet.
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(candidate.id == state.focusedID ? Color.accentColor.opacity(0.25) : Color.clear)
        // VoiceOver doesn't pick this list up via normal focus-follows —
        // see CandidateWindowController.announceFocusChange for the
        // actual announcement. These traits/labels are still worth
        // setting for Rotor-based exploration and consistency with how
        // any other selectable list should describe itself.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(candidate.id + 1). \(candidate.text)" + (candidate.hasSubCandidates ? ", more options available" : ""))
        .accessibilityAddTraits(candidate.id == state.focusedID ? [.isSelected] : [])
    }
}
