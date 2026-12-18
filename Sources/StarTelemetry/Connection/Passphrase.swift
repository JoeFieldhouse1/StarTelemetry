/// The telemetry passphrase from Options > Comms, FOIP, VR & Head Tracking in the game.
///
/// Rules match the SDK: surrounding whitespace is trimmed; at most 128 printable ASCII
/// characters. `description` never reveals the value.
public struct Passphrase: Sendable, Hashable, CustomStringConvertible {
    public static let maxLength = 128

    /// Shown when the game rejects the passphrase.
    public static let rejectionHint =
        "Wrong or missing passphrase. Copy it from Options > Comms, FOIP, VR & Head Tracking in the game."

    public enum ValidationError: Error, Sendable, Equatable {
        case empty
        case tooLong
        case notPrintableASCII
    }

    /// The trimmed passphrase. Treat as a secret: store it in the Keychain.
    public let value: String

    /// Validates a pasted passphrase.
    public init(_ pasted: String) throws(ValidationError) {
        let trimmed = pasted.trimmingASCIIWhitespace()
        guard !trimmed.isEmpty else { throw .empty }
        guard trimmed.utf8.allSatisfy({ (0x20..<0x7F).contains($0) }) else { throw .notPrintableASCII }
        guard trimmed.utf8.count <= Self.maxLength else { throw .tooLong }
        value = trimmed
    }

    /// The gRPC metadata value: `Bearer <passphrase>`. "Bearer " is case-sensitive.
    var authorizationValue: String { "Bearer \(value)" }

    public var description: String { "Passphrase(…)" }
}

extension String {
    fileprivate func trimmingASCIIWhitespace() -> String {
        let isSpace: (Character) -> Bool = { $0 == " " || $0 == "\t" || $0 == "\n" || $0 == "\r" }
        var slice = Substring(self)
        while let first = slice.first, isSpace(first) { slice.removeFirst() }
        while let last = slice.last, isSpace(last) { slice.removeLast() }
        return String(slice)
    }
}
