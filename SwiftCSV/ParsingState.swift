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
    private let delimiterScalar: Unicode.Scalar?
    let finishRow: () throws -> Void
    let appendChar: (Character) throws -> Void
    let finishField: () throws -> Void

    init(delimiter: Character,
         finishRow: @escaping () throws -> Void,
         appendChar: @escaping (Character) throws -> Void,
         finishField: @escaping () throws -> Void) {

        self.delimiter = delimiter
        self.delimiterScalar = CSVDelimiter.recognizedScalar(for: delimiter)
        self.finishRow = finishRow
        self.appendChar = appendChar
        self.finishField = finishField
    }

    /// - Throws: `CSVParseError`
    mutating func change(_ char: Character) throws {
        // Swift can group a quote or separator with a combining mark from the next field.
        // Keep custom delimiters whole and split only clusters containing CSV syntax.
        let isDelimiter = char == delimiter
        if !char.isASCII, !isDelimiter,
           char.unicodeScalars.contains(where: { $0 == "\"" || $0 == delimiterScalar }) {
            for scalar in char.unicodeScalars {
                try consume(Character(scalar), isDelimiter: scalar == delimiterScalar)
            }
        } else {
            try consume(char, isDelimiter: isDelimiter)
        }
    }

    private mutating func consume(_ char: Character, isDelimiter: Bool) throws {
        if atStart {
            if char == "\"" {
                atStart = false
                parsingQuotes = true
            } else if isDelimiter {
                try finishField()
            } else if char.isNewline {
                try finishRow()
            } else if char.isWhitespace {
              // ignore whitespaces between fields
            } else {
                parsingField = true
                atStart = false
                try appendChar(char)
            }
        } else if parsingField {
            if innerQuotes {
                if char == "\"" {
                    try appendChar(char)
                    innerQuotes = false
                } else {
                    throw CSVParseError.quotation(message: "Can't have non-quote here: \(char)")
                }
            } else {
                if char == "\"" {
                    innerQuotes = true
                } else if isDelimiter {
                    atStart = true
                    parsingField = false
                    innerQuotes = false
                    try finishField()
                } else if char.isNewline {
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
                if char == "\"" {
                    try appendChar(char)
                    innerQuotes = false
                } else if isDelimiter {
                    atStart = true
                    parsingField = false
                    innerQuotes = false
                    try finishField()
                } else if char.isNewline {
                    atStart = true
                    parsingQuotes = false
                    innerQuotes = false
                    try finishRow()
                } else if char.isWhitespace {
                  // ignore whitespaces between fields
                } else {
                    throw CSVParseError.quotation(message: "Can't have non-quote here: \(char)")
                }
            } else {
                if char == "\"" {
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
