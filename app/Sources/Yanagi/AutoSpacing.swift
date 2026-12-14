import Foundation

enum AutoSpacing {
    // Printable ASCII on either side can make a quantity part of a URL, address or identifier.
    private static let quantity = try! NSRegularExpression(
        pattern: #"(?<![!-~])([0-9]+(?:\.[0-9]+)?)(km/s|km/h|m/s|[kMGTP]?Hz|[kKMGT]?bps|(?:[KMGT]i?)?B|kg|mg|g|km|cm|mm|m|ms|ns|μs|s|mL|L|kW|W|V|°C)(?=[.,;!?]?(?![!-~]))"#
    )

    static func format(_ text: String, after previous: Character? = nil) -> String {
        let spaced = quantity.stringByReplacingMatches(
            in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "$1 $2"
        )
        var result = ""
        var left = previous
        for right in spaced {
            if let left, needsSpace(left, right) {
                result.append(" ")
            }
            result.append(right)
            left = right
        }
        return result
    }

    private static func needsSpace(_ left: Character, _ right: Character) -> Bool {
        func japanese(_ c: Character) -> Bool {
            guard let scalar = c.unicodeScalars.first else { return false }
            switch scalar.value {
            case 0x3041...0x309F, 0x30A1...0x30FA, 0x30FC...0x30FF, 0x3400...0x4DBF,
                 0x4E00...0x9FFF, 0xF900...0xFAFF, 0x20000...0x323AF, 0x3005, 0x3007:
                return true
            default:
                return false
            }
        }
        func alphanumeric(_ c: Character) -> Bool {
            c.isASCII && (c.isLetter || c.isNumber)
        }
        return (japanese(left) && alphanumeric(right)) ||
            (japanese(right) && (alphanumeric(left) || "%°+#℃".contains(left)))
    }
}
