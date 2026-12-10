/// A middleware text mark. `type` is the middleware's raw mark type; offsets are UTF-16, as in the middleware.
public struct Mark: Hashable, Sendable, Codable {
    public var key: MarkKey
    public var range: Range<Int>

    public init(type: Int, param: String = "", range: Range<Int>) {
        self.key = MarkKey(type: type, param: param)
        self.range = range
    }

    public init(key: MarkKey, range: Range<Int>) {
        self.key = key
        self.range = range
    }
}

/// What a mark applies, without where: two marks with equal keys covering touching ranges are one mark.
public struct MarkKey: Hashable, Comparable, Sendable, Codable {
    public var type: Int
    public var param: String

    public init(type: Int, param: String = "") {
        self.type = type
        self.param = param
    }

    public static func < (lhs: MarkKey, rhs: MarkKey) -> Bool {
        (lhs.type, lhs.param) < (rhs.type, rhs.param)
    }
}

// A canonical string for a set of keys, stored on a Lexical text node so marks the editor can't show yet
// survive splits and merges. Equal sets always give equal strings, which is what Lexical compares.
public extension MarkKey {
    static func encode(_ keys: Set<MarkKey>) -> String {
        keys.sorted().map { "\($0.type):\(escape($0.param))" }.joined(separator: ";")
    }

    static func decode(_ string: String) -> Set<MarkKey> {
        Set(string.split(separator: ";").compactMap { entry in
            guard let colon = entry.firstIndex(of: ":"), let type = Int(entry[..<colon]) else { return nil }
            return MarkKey(type: type, param: unescape(entry[entry.index(after: colon)...]))
        })
    }

    private static func escape(_ param: String) -> String {
        param.replacing("%", with: "%25").replacing(";", with: "%3B")
    }

    private static func unescape(_ param: Substring) -> String {
        String(param).replacing("%3B", with: ";").replacing("%25", with: "%")
    }
}
