import YanagiConversionProto

struct EnglishInput {
    private(set) var text = ""

    enum Action { case update, commit, passThrough }

    mutating func handle(_ key: Dojou_Ime_V1_KeyEvent?) -> Action {
        guard let key, !key.modifiers.contains(.control) else { return .passThrough }
        switch key.namedKey {
        case .keySpace:
            text.append(" ")
        case .keyBackspace where !text.isEmpty:
            text.removeLast()
        case .keyEscape where !text.isEmpty:
            text = ""
        case .keyEnter where !text.isEmpty:
            return .commit
        default:
            guard let c = key.character.first, c >= " ", c <= "~" else { return .passThrough }
            text.append(c)
        }
        return .update
    }
}
