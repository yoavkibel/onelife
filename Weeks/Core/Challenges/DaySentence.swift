import Foundation

/// The sentence about what today is for, kept as a moment.
enum DaySentence {
    static let minimumWords = 3
    /// The moment's detail, which tells these apart from other rest.
    static let momentDetail = "What today is for"

    /// One line, without stray spaces.
    static func cleaned(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func isEnough(_ text: String) -> Bool {
        text.split(whereSeparator: \.isWhitespace).filter { $0.contains(where: \.isLetter) }.count >= minimumWords
    }
}
