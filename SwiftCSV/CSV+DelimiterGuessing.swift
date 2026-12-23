//
//  CSV+DelimiterGuessing.swift
//  SwiftCSV
//
//  Created by Christian Tietze on 21.12.21.
//  Copyright © 2021 SwiftCSV. All rights reserved.
//

import Foundation

extension CSVDelimiter {
    public static let recognized: [CSVDelimiter] = [.comma, .tab, .semicolon]

    /// - Returns: Delimiter between cells based on the first row in the CSV. Falls back to `.comma`.
    public static func guessed(string: String) -> CSVDelimiter {
        let recognizedDelimiterCharacters = CSVDelimiter.recognized.map(\.rawValue)

        // Trim newline and spaces, but keep tabs (as delimiters)
        var trimmedCharacters = CharacterSet.whitespacesAndNewlines
        trimmedCharacters.remove("\t")
        let content = string.trimmingCharacters(in: trimmedCharacters)

        var index = content.startIndex
        while index < content.endIndex {
            let character = content[index]
            switch character {
            case "\"":
                // When encountering an open quote, skip to the closing counterpart.
                // The quoted cell may span multiple lines. If no closing quote is found, skip to the end.

                // 1) Advance one character to skip the quote
                index = content.index(after: index)

                // 2) Look for the closing quote and move current position after it
                if index < content.endIndex,
                   let closingQuoteInddex = content[index...].firstIndex(of: character) {
                    index = content.index(after: closingQuoteInddex)
                } else {
                    index = content.endIndex
                }
            case _ where character.isNewline:
                // End of the first row
                return .comma
            case _ where recognizedDelimiterCharacters.contains(character):
                return CSVDelimiter(rawValue: character)
            default:
                index = content.index(after: index)
            }
        }

        // Fallback value
        return .comma
    }
}
