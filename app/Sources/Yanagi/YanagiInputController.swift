import Cocoa
import InputMethodKit
import YanagiConversionProto
import DojouIPC

@objc(YanagiInputController)
final class YanagiInputController: IMKInputController {

    // IMKit callbacks and the session task's completion run on the main
    // thread. Coordinate retries across controllers for the same service.
    private static var isConnecting = false
    private static var nextConnectionAttempt: TimeInterval = 0

    private var sessionID: UInt64?
    private var connectionTask: Task<Void, Never>?
    private var connectionFailed = false

    private let candidateWindow = CandidateWindowController()

    private var display = Dojou_Ime_V1_DisplayState()
    private var modifierTap = ModifierTap()
    private var english: EnglishInput?
    private var shortcodeQuery: String?
    private var shortcodeMatches: [String] = []
    private var shortcodeFocusedIndex: Int?

    override func activateServer(_ sender: Any!) {
        super.activateServer(sender)
        connectIfNeeded()
    }

    private func connectIfNeeded() {
        guard sessionID == nil, connectionTask == nil, !Self.isConnecting,
            ProcessInfo.processInfo.systemUptime >= Self.nextConnectionAttempt
        else { return }

        Self.isConnecting = true
        connectionTask = Task { @MainActor [weak self] in
            defer {
                Self.isConnecting = false
                if !Task.isCancelled { self?.connectionTask = nil }
            }
            do {
                let id = try await ConversionBridge.open()
                guard !Task.isCancelled, let self else {
                    // The focus may have changed while dojou was opening the session.
                    ConversionBridge.close(id)
                    return
                }
                self.sessionID = id
                self.connectionFailed = false
            } catch is CancellationError {
                // A focus change canceled the connection before it was sent.
            } catch {
                Self.deferConnectionAttempts()
                NSLog("Yanagi: failed to open conversion context: \(error)")
                if !Task.isCancelled { self?.connectionFailed = true }
            }
        }
    }

    private static func deferConnectionAttempts() {
        nextConnectionAttempt = ProcessInfo.processInfo.systemUptime + 1
    }

    override func deactivateServer(_ sender: Any!) {
        modifierTap = ModifierTap()
        connectionTask?.cancel()
        connectionTask = nil
        if let client = sender as? IMKTextInput {
            flush(client: client)
        }
        english = nil
        candidateWindow.hide()
        if let sessionID {
            ConversionBridge.close(sessionID)
        }
        sessionID = nil
        display = Dojou_Ime_V1_DisplayState()
        resetCandidateState()
        super.deactivateServer(sender)
    }

    override func recognizedEvents(_ sender: Any!) -> Int {
        Int(NSEvent.EventTypeMask([.keyDown, .flagsChanged, .leftMouseDown]).rawValue)
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event, let client = sender as? IMKTextInput else { return false }
        let shortcut = YanagiSettings.shared.inputModeShortcut
        if modifierTap.handle(event, shortcut: shortcut), shortcodeQuery == nil {
            toggleInputMode(client: client)
        }
        // IMKit only supplies default click-to-commit for a keyDown-only mask.
        if event.type == .leftMouseDown, client.markedRange().length > 0 {
            var inside: ObjCBool = false
            _ = client.characterIndex(for: NSEvent.mouseLocation, tracking: Int(kIMKNearestBoundaryMode),
                                      inMarkedRange: &inside)
            if !inside.boolValue { flush(client: client) }
        }
        guard event.type == .keyDown else { return false }
        let mapped = ConversionKeyEventMapping.keyEvent(for: event, hasPreedit: display.hasPreedit)
        if shortcut == .shiftSpace, shortcodeQuery == nil,
           let key = mapped, key.namedKey == .keySpace, key.modifiers == [.shift] {
            if !event.isARepeat { toggleInputMode(client: client) }
            return true
        }
        if english != nil {
            return handleEnglish(mapped, client: client)
        }
        guard let key = mapped else { return false }
        guard let sessionID else {
            connectIfNeeded()
            return false
        }
        if shortcodeQuery != nil {
            if key.modifiers.contains(.control) ||
                (key.modifiers.contains(.shift) && [.keyLeft, .keyRight].contains(key.namedKey)) {
                return false
            }
            return handleShortcodeSearchKey(key, client: client)
        }
        if key.character == ":", key.modifiers.allSatisfy({ $0 == .shift }), !display.hasPreedit {
            enterShortcodeSearchMode(client: client)
            return true
        }

        var request = Dojou_Ime_V1_ApplyRequest()
        request.contextID = sessionID
        request.key = key
        if !key.character.isEmpty, !key.modifiers.contains(.control), !display.hasPreedit,
           let surrounding = context(client) {
            request.surrounding = surrounding
        }
        do {
            let response = try ConversionBridge.apply(request)
            apply(response, client: client)
            return response.consumed
        } catch {
            let hadComposition = display.hasPreedit
            discardSession(after: error, client: client)
            return hadComposition
        }
    }

    private func context(_ client: IMKTextInput, requireCaret: Bool = false) -> Dojou_Ime_V1_SurroundingText? {
        ClientDocumentContext.read(
            bundleID: client.bundleIdentifier(), requireCaret: requireCaret,
            length: client.length, selection: client.selectedRange,
            substring: { client.string(from: $0, actualRange: $1) }
        )
    }

    private func toggleInputMode(client: IMKTextInput) {
        if english != nil {
            commitEnglish(client)
            english = nil
        } else {
            if display.hasPreedit {
                flush(client: client)
                guard sessionID != nil, !display.hasPreedit else { return }
            }
            english = EnglishInput()
        }

        if YanagiSettings.shared.spaceOnModeSwitch,
           Self.needsSpaceAfterSwitch(before: context(client, requireCaret: true)?.before) {
            insert(" ", client: client)
        }
    }

    static func needsSpaceAfterSwitch(before: String?) -> Bool {
        before?.last?.isWhitespace == false
    }

    private func handleEnglish(_ key: Dojou_Ime_V1_KeyEvent?, client: IMKTextInput) -> Bool {
        guard let action = english?.handle(key), let text = english?.text else { return false }
        switch action {
        case .update:
            mark(text, client: client)
            return true
        case .commit:
            commitEnglish(client)
            return true
        case .passThrough:
            commitEnglish(client)
            return false
        }
    }

    private func commitEnglish(_ client: IMKTextInput) {
        guard let text = english?.text, !text.isEmpty else { return }
        english = EnglishInput()
        insert(text, client: client)
    }

    override func commitComposition(_ sender: Any!) {
        guard let client = sender as? IMKTextInput else { return }
        flush(client: client)
    }

    /// #39: the item shown in the menu bar's Input Source menu. Passing
    /// only `action` with no explicit target has IMKit route it to
    /// whichever object implements the selector — the controller itself
    /// (self) — the same wiring macSKK uses (InputController.swift's
    /// `menu()`). The settings window is a single process-wide
    /// singleton, so it doesn't matter which YanagiInputController
    /// instance this gets called on; it always shows the same window.
    override func menu() -> NSMenu! {
        let menu = NSMenu()
        menu.addItem(
            withTitle: "Settings…",
            action: #selector(showSettings),
            keyEquivalent: ""
        )
        if sessionID == nil, connectionFailed {
            menu.addItem(
                withTitle: "Cannot connect to the conversion service. Check setup…",
                action: #selector(showConversionSetup),
                keyEquivalent: ""
            )
        }
        return menu
    }

    @objc private func showConversionSetup() {
        guard let url = URL(string: "https://github.com/dojou-dev/yanagi#readme") else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func showSettings() {
        SettingsWindowController.shared.show()
    }

    private func flush(client: IMKTextInput) {
        if english != nil {
            commitEnglish(client)
            return
        }
        guard let sessionID else { return }
        var request = Dojou_Ime_V1_ApplyRequest()
        request.contextID = sessionID
        request.commit = .init()
        do {
            apply(try ConversionBridge.apply(request), client: client)
            resetCandidateState()
        } catch {
            discardSession(after: error, client: client)
        }
    }

    private func resetCandidateState() {
        shortcodeQuery = nil
        shortcodeMatches = []
        shortcodeFocusedIndex = nil
    }

    private func discardSession(after error: Error, client: IMKTextInput) {
        NSLog("Yanagi: lost conversion context: \(error)")
        if let sessionID { ConversionBridge.close(sessionID) }
        sessionID = nil
        connectionFailed = true
        if case .invalidContext? = error as? ConversionClient.Failure {
            connectIfNeeded()
        } else {
            Self.deferConnectionAttempts()
        }
        resetCandidateState()
        apply(Dojou_Ime_V1_ApplyResponse(), client: client)
    }

    private func enterShortcodeSearchMode(client: IMKTextInput) {
        shortcodeQuery = ""
        shortcodeMatches = []
        shortcodeFocusedIndex = nil
        candidateWindow.hide()
        updateShortcodeMarkedText(client: client)
    }

    private func handleShortcodeSearchKey(_ keyEvent: Dojou_Ime_V1_KeyEvent, client: IMKTextInput) -> Bool {
        switch keyEvent.namedKey {
        case .keyEnter:
            commitShortcodeCandidate(client: client)
            return true
        case .keyTab:
            if (shortcodeQuery ?? "").isEmpty {
                browseAllShortcodeCandidates(client: client)
            } else {
                commitShortcodeCandidate(client: client)
            }
            return true
        case .keyEscape:
            commitShortcodeQueryAsLiteralText(client: client)
            return true
        case .keyBackspace:
            deleteLastShortcodeQueryCharacter(client: client)
            return true
        case .keyLeft:
            moveShortcodeFocus(by: -1, client: client)
            return true
        case .keyRight:
            moveShortcodeFocus(by: 1, client: client)
            return true
        case .keyUp:
            moveShortcodeFocus(by: -CandidateListView.gridColumnCount, client: client)
            return true
        case .keyDown:
            moveShortcodeFocus(by: CandidateListView.gridColumnCount, client: client)
            return true
        default:
            break
        }

        if let character = keyEvent.character.first {
            appendToShortcodeQuery(character, client: client)
        }
        return true
    }

    private func appendToShortcodeQuery(_ character: Character, client: IMKTextInput) {
        guard var query = shortcodeQuery else { return }
        query.append(character)
        shortcodeQuery = query
        refreshShortcodeMatches(client: client)
    }

    private func deleteLastShortcodeQueryCharacter(client: IMKTextInput) {
        guard var query = shortcodeQuery else { return }
        guard !query.isEmpty else {
            cancelShortcodeSearch(client: client)
            return
        }
        query.removeLast()
        shortcodeQuery = query
        refreshShortcodeMatches(client: client)
    }

    private func refreshShortcodeMatches(client: IMKTextInput) {
        guard let query = shortcodeQuery else { return }
        shortcodeMatches = EmojiShortcodeDictionary.shared.search(query)
        shortcodeFocusedIndex = shortcodeMatches.isEmpty ? nil : 0
        updateShortcodeMarkedText(client: client)
        renderShortcodeCandidates(client: client)
    }

    /// Show recent emoji first and leave the query empty so typing can filter the list.
    private func browseAllShortcodeCandidates(client: IMKTextInput) {
        let recents = RecentEmojiStore.shared.recentEmoji
        let recentsSet = Set(recents)
        let rest = EmojiShortcodeDictionary.shared.allEmoji.filter { !recentsSet.contains($0) }
        shortcodeMatches = recents + rest
        shortcodeFocusedIndex = shortcodeMatches.isEmpty ? nil : 0
        renderShortcodeCandidates(client: client)
    }

    /// Shortcode search runs locally, so Yanagi supplies its own marked text.
    private func updateShortcodeMarkedText(client: IMKTextInput) {
        guard let shortcodeQuery else { return }
        mark(":" + shortcodeQuery, client: client)
    }

    // Let the client replace the current marked text or selection.
    private static let defaultReplacementRange = NSRange(location: NSNotFound, length: 0)

    private func insert(_ text: String, client: IMKTextInput) {
        client.insertText(text, replacementRange: Self.defaultReplacementRange)
    }

    private func mark(_ text: String, client: IMKTextInput) {
        let attributed = NSAttributedString(string: text, attributes: [.underlineStyle: NSUnderlineStyle.single.rawValue])
        client.setMarkedText(
            attributed,
            selectionRange: NSRange(location: text.utf16.count, length: 0),
            replacementRange: Self.defaultReplacementRange
        )
    }

    private func renderShortcodeCandidates(client: IMKTextInput) {
        guard !shortcodeMatches.isEmpty else {
            candidateWindow.hide()
            return
        }
        candidateWindow.showShortcodeCandidates(shortcodeMatches, focusedIndex: shortcodeFocusedIndex, belowCaret: caretRect(client: client))
    }

    /// Arrow keys move by one item or one grid row without wrapping past the list bounds.
    private func moveShortcodeFocus(by delta: Int, client: IMKTextInput) {
        guard let index = shortcodeFocusedIndex, shortcodeMatches.indices.contains(index + delta) else { return }
        shortcodeFocusedIndex = index + delta
        renderShortcodeCandidates(client: client)
    }

    private func endShortcodeSearch() {
        resetCandidateState()
        candidateWindow.hide()
    }

    private func commitShortcodeCandidate(client: IMKTextInput) {
        guard let index = shortcodeFocusedIndex, shortcodeMatches.indices.contains(index) else {
            commitShortcodeQueryAsLiteralText(client: client)
            return
        }
        let emoji = shortcodeMatches[index]
        RecentEmojiStore.shared.record(emoji)
        endShortcodeSearch()
        insert(emoji, client: client)
    }

    /// Preserve the typed query, using a fullwidth colon only for a lone trigger.
    private func commitShortcodeQueryAsLiteralText(client: IMKTextInput) {
        let query = shortcodeQuery ?? ""
        let text = query.isEmpty ? "：" : ":" + query
        endShortcodeSearch()
        insert(text, client: client)
    }

    /// Backspace on an empty query removes the trigger without committing it.
    private func cancelShortcodeSearch(client: IMKTextInput) {
        endShortcodeSearch()
        client.setMarkedText(
            "",
            selectionRange: NSRange(location: 0, length: 0),
            replacementRange: Self.defaultReplacementRange
        )
    }

    private func apply(_ response: Dojou_Ime_V1_ApplyResponse, client: IMKTextInput) {
        for text in response.committedText {
            insert(text, client: client)
        }
        display = response.display
        let preedit = display.preedit
        let text = NSMutableAttributedString(
            string: preedit.text, attributes: [.underlineStyle: NSUnderlineStyle.single.rawValue]
        )
        let offsets = utf16Offsets(in: preedit.text)
        for span in preedit.decorations where span.start < span.end && Int(span.end) < offsets.count {
            let start = offsets[Int(span.start)]
            let range = NSRange(location: start, length: offsets[Int(span.end)] - start)
            switch span.decoration {
            case .highlight, .reverse:
                text.addAttributes([
                    .underlineStyle: NSUnderlineStyle.thick.rawValue,
                    .backgroundColor: NSColor.selectedTextBackgroundColor,
                ], range: range)
            case .doubleUnderline:
                text.addAttribute(.underlineStyle, value: NSUnderlineStyle.double.rawValue, range: range)
            default:
                break
            }
        }
        let caret = offsets[min(Int(preedit.caret), offsets.count - 1)]
        client.setMarkedText(
            text,
            selectionRange: NSRange(location: caret, length: 0),
            replacementRange: Self.defaultReplacementRange
        )

        if display.candidates.items.isEmpty {
            candidateWindow.hide()
        } else {
            candidateWindow.show(display.candidates, belowCaret: caretRect(client: client))
        }
    }

    /// Caret geometry in screen coordinates, per
    /// `IMKTextInput.attributes(forCharacterIndex:lineHeightRectangle:)`
    /// — the only documented way to place a candidate window under the
    /// caret across arbitrary target apps.
    private func caretRect(client: IMKTextInput) -> NSRect {
        var lineRect = NSRect.zero
        _ = client.attributes(forCharacterIndex: 0, lineHeightRectangle: &lineRect)
        return lineRect
    }
}
