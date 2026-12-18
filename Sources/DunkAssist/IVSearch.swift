import Foundation

enum IVParity: String, CaseIterable, Codable, Identifiable {
    case even = "J"
    case odd = "U"

    var id: String { rawValue }

    func matches(_ value: String) -> Bool {
        guard let canonical = IVSearch.canonicalInteger(value),
              let lastDigit = canonical.last,
              let digit = lastDigit.wholeNumberValue else {
            return false
        }
        let isEven = digit.isMultiple(of: 2)
        return self == .even ? isEven : !isEven
    }
}

enum IVCountComparison: String, CaseIterable, Codable, Identifiable {
    case exactly = "exakt"
    case atLeast = "minst"
    case atMost = "högst"

    var id: String { rawValue }
}

enum IVSearchRule: Equatable, Codable {
    case exact([String])
    case parity([IVParity])
    case count(value: String, comparison: IVCountComparison, quantity: Int)
}

enum IVSearchError: LocalizedError, Equatable {
    case expectedSixValues(found: Int)
    case invalidIntegerToken(String)
    case invalidParityToken(String)
    case expectedSixParityTokens(found: Int)
    case invalidQuantity(Int)

    var errorDescription: String? {
        switch self {
        case .expectedSixValues(let found):
            return "Förväntade 6 värden men hittade \(found)."
        case .invalidIntegerToken(let token):
            return "Ogiltigt heltal: \(token)."
        case .invalidParityToken(let token):
            return "Ogiltigt jämn/udda-värde: \(token). Använd J eller U."
        case .expectedSixParityTokens(let found):
            return "Jämn/udda-mönstret måste innehålla 6 värden, men innehåller \(found)."
        case .invalidQuantity(let quantity):
            return "Antalet måste vara mellan 0 och 6. Du angav \(quantity)."
        }
    }
}

/// Parses and evaluates the six ordered values shown by the detector.
/// Decimal strings keep exact/count checks correct for values larger than Int64.
/// There is no Pokémon IV-specific 0–32 cap.
enum IVSearch {
    static let valueCount = 6

    /// Extracts signed decimal integer tokens from OCR text. Callers should pass
    /// text from the value region itself so unrelated digits elsewhere are excluded.
    static func parseValues(from text: String) -> [String] {
        // Vision occasionally confuses compact UI digits with O/0 and I/1.
        // Require at least one actual digit, then normalize only adjacent
        // glyphs in that token to avoid treating ordinary words as numbers.
        let expression = try! NSRegularExpression(pattern: #"[0-9OoIl|]*[0-9][0-9OoIl|]*"#)
        let fullRange = NSRange(text.startIndex..<text.endIndex, in: text)
        return expression.matches(in: text, range: fullRange).compactMap { match in
            guard let range = Range(match.range, in: text) else { return nil }
            var token = String(text[range])
                .replacingOccurrences(of: "O", with: "0")
                .replacingOccurrences(of: "o", with: "0")
                .replacingOccurrences(of: "I", with: "1")
                .replacingOccurrences(of: "l", with: "1")
                .replacingOccurrences(of: "|", with: "1")
            if let sign = signBefore(text, at: range.lowerBound) {
                token = sign + token
            }
            return canonicalInteger(token)
        }
    }

    static func parseSixValues(from text: String) throws -> [String] {
        let values = parseValues(from: text)
        guard values.count == valueCount else {
            throw IVSearchError.expectedSixValues(found: values.count)
        }
        return values
    }

    /// Parses a six-slot pattern such as `J J U U J U`. Commas and whitespace
    /// both separate slots. Letter case is ignored.
    static func parseParityPattern(_ text: String) throws -> [IVParity] {
        let tokens = text
            .split(whereSeparator: { $0.isWhitespace || $0 == "," })
            .map { String($0).uppercased() }

        guard tokens.count == valueCount else {
            throw IVSearchError.expectedSixParityTokens(found: tokens.count)
        }

        return try tokens.map { token in
            guard let parity = IVParity(rawValue: token) else {
                throw IVSearchError.invalidParityToken(token)
            }
            return parity
        }
    }

    static func matches(_ values: [String], rule: IVSearchRule) throws -> Bool {
        guard values.count == valueCount else {
            throw IVSearchError.expectedSixValues(found: values.count)
        }
        let normalizedValues = try values.map { value -> String in
            guard let canonical = canonicalInteger(value) else {
                throw IVSearchError.invalidIntegerToken(value)
            }
            return canonical
        }

        switch rule {
        case .exact(let expected):
            guard expected.count == valueCount else {
                throw IVSearchError.expectedSixValues(found: expected.count)
            }
            let normalizedExpected = try expected.map { value -> String in
                guard let canonical = canonicalInteger(value) else {
                    throw IVSearchError.invalidIntegerToken(value)
                }
                return canonical
            }
            return normalizedValues == normalizedExpected

        case .parity(let expected):
            guard expected.count == valueCount else {
                throw IVSearchError.expectedSixParityTokens(found: expected.count)
            }
            return zip(normalizedValues, expected).allSatisfy { value, parity in
                parity.matches(value)
            }

        case .count(let value, let comparison, let quantity):
            guard (0...valueCount).contains(quantity) else {
                throw IVSearchError.invalidQuantity(quantity)
            }
            guard let normalizedTarget = canonicalInteger(value) else {
                throw IVSearchError.invalidIntegerToken(value)
            }
            let actualCount = normalizedValues.filter { $0 == normalizedTarget }.count
            switch comparison {
            case .exactly: return actualCount == quantity
            case .atLeast: return actualCount >= quantity
            case .atMost: return actualCount <= quantity
            }
        }
    }

    /// Canonicalizes signed base-ten integers without converting to a bounded
    /// numeric type, so sequences may contain arbitrarily large values.
    static func canonicalInteger(_ rawValue: String) -> String? {
        let token = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return nil }

        var isNegative = false
        var digits = token[...]
        if let first = digits.first, first == "-" || first == "+" {
            isNegative = first == "-"
            digits = digits.dropFirst()
        }
        guard !digits.isEmpty, digits.allSatisfy({ $0 >= "0" && $0 <= "9" }) else {
            return nil
        }

        let significantDigits = digits.drop(while: { $0 == "0" })
        let magnitude = significantDigits.isEmpty ? "0" : String(significantDigits)
        return isNegative && magnitude != "0" ? "-\(magnitude)" : magnitude
    }

    private static func signBefore(_ text: String, at digitStart: String.Index) -> String? {
        guard digitStart > text.startIndex else { return nil }
        let signIndex = text.index(before: digitStart)
        let sign = text[signIndex]
        guard sign == "-" || sign == "+" else { return nil }

        if signIndex == text.startIndex {
            return String(sign)
        }
        let beforeSign = text[text.index(before: signIndex)]
        // Treat punctuation/whitespace as a token boundary. A hyphen between
        // adjacent values (for example `31-30`) is interpreted as a separator.
        guard beforeSign.isWhitespace || ",;|:=([{".contains(beforeSign) else {
            return nil
        }
        return String(sign)
    }
}
