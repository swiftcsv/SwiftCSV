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

    /// Custom delimiters match whole characters. For example, the delimiter "e"
    /// must not split an accented "é" written as two scalars.
    static func recognizedScalar(for delimiter: Character) -> Unicode.Scalar? {
        guard recognized.contains(where: { $0.rawValue == delimiter }) else { return nil }
        return delimiter.unicodeScalars.first
    }

    /// - Returns: Delimiter between cells based on the first row in the CSV. Falls back to `.comma`.
    public static func guessed(string: String) -> CSVDelimiter {
        let recognizedDelimiterCharacters = CSVDelimiter.recognized.map(\.rawValue)

        // Trim newline and spaces, but keep tabs (as delimiters)
        var trimmedCharacters = CharacterSet.whitespacesAndNewlines
        trimmedCharacters.remove("\t")
        let content = string.trimmingCharacters(in: trimmedCharacters)

        // Recognized separators and quotes are single scalars, even when a combining
        // mark in the next cell joins them into one Character.
        var quoted = false
        for scalar in content.unicodeScalars {
            if scalar == "\"" {
                quoted.toggle()
            } else if !quoted {
                let character = Character(scalar)
                if character.isNewline { break }
                if recognizedDelimiterCharacters.contains(character) {
                    return CSVDelimiter(rawValue: character)
                }
            }
        }

        // Fallback value
        return .comma
    }
}
