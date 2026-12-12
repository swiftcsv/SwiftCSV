//
//  ParsingState.swift
//  SwiftCSV
//
//  Created by Christian Tietze on 25/10/16.
//  Copyright © 2016 Naoto Kaneko. All rights reserved.
//

public enum CSVParseError: Error {
    case generic(message: String)
    case quotation(message: String)
    /// A duplicate header cannot be represented without losing a column in dictionary-based access.
    case duplicateHeader(name: String)
}

/// State machine of parsing CSV contents character by character.
struct ParsingState {

    private(set) var atStart = true
    private(set) var parsingField = false
    private(set) var parsingQuotes = false
    private(set) var innerQuotes = false

    let delimiter: Character
    let finishRow: () throws -> Void
    let appendChar: (Character) throws -> Void
    let finishField: () throws -> Void

    init(delimiter: Character,
         finishRow: @escaping () throws -> Void,
         appendChar: @escaping (Character) throws -> Void,
         finishField: @escaping () throws -> Void) {

        self.delimiter = delimiter
        self.finishRow = finishRow
        self.appendChar = appendChar
        self.finishField = finishField
    }

    func finishInput() throws {
        if parsingQuotes && !innerQuotes {
            throw CSVParseError.quotation(message: "Unterminated quoted field at end of input")
        }
    }

    /// - Throws: `CSVParseError`
    mutating func change(_ char: Character) throws {
        // Quotes are scalar syntax, but a custom delimiter matches a whole grapheme.
        guard !char.isASCII, char != delimiter, char.unicodeScalars.contains("\"") else {
            try consume(char, recognizingSyntax: true)
            return
        }

        for scalar in char.unicodeScalars {
            try consume(Character(scalar), recognizingSyntax: scalar == "\"")
        }
    }

    private mutating func consume(_ char: Character, recognizingSyntax: Bool) throws {
        let isQuote = recognizingSyntax && char == "\""
        let isDelimiter = recognizingSyntax && char == delimiter

        if atStart {
            if isQuote {
                atStart = false
                parsingQuotes = true
            } else if isDelimiter {
                try finishField()
            } else if recognizingSyntax && char.isNewline {
                try finishRow()
            } else if recognizingSyntax && char.isWhitespace {
              // ignore whitespaces between fields
            } else {
                parsingField = true
                atStart = false
                try appendChar(char)
            }
        } else if parsingField {
            if innerQuotes {
                if isQuote {
                    try appendChar(char)
                    innerQuotes = false
                } else {
                    throw CSVParseError.quotation(message: "Can't have non-quote here: \(char)")
                }
            } else {
                if isQuote {
                    innerQuotes = true
                } else if isDelimiter {
                    atStart = true
                    parsingField = false
                    innerQuotes = false
                    try finishField()
                } else if recognizingSyntax && char.isNewline {
                    atStart = true
                    parsingField = false
                    innerQuotes = false
                    try finishRow()
                } else {
                    try appendChar(char)
                }
            }
        } else if parsingQuotes {
            if innerQuotes {
                if isQuote {
                    try appendChar(char)
                    innerQuotes = false
                } else if isDelimiter {
                    atStart = true
                    parsingQuotes = false
                    innerQuotes = false
                    try finishField()
                } else if recognizingSyntax && char.isNewline {
                    atStart = true
                    parsingQuotes = false
                    innerQuotes = false
                    try finishRow()
                } else if recognizingSyntax && char.isWhitespace {
                  // ignore whitespaces between fields
                } else {
                    throw CSVParseError.quotation(message: "Can't have non-quote here: \(char)")
                }
            } else {
                if isQuote {
                    innerQuotes = true
                } else {
                    try appendChar(char)
                }
            }
        } else {
            throw CSVParseError.generic(message: "me_irl")
        }
    }
}
