//
//  Serializer.swift
//  SwiftCSV
//

import Foundation

enum Serializer {

    static let newline = "\n"

    static func serialize(header: [String], rows: [[String]], delimiter: CSVDelimiter) -> String {
        let head = serializeRow(row: header, delimiter: delimiter) + newline

        let content = rows.map { row -> String in
            // In a single-column table an empty cell is written as "", because a blank last line is read as no row.
            if header.count == 1 && row == [""] {
                return "\"\""
            }
            return serializeRow(row: row, delimiter: delimiter)
        }.joined(separator: newline)

        return head + content
    }


    static func serializeRow(row: [String], delimiter: CSVDelimiter) -> String {
        let separator = String(delimiter.rawValue)

        let content = row.map { cell in
            cell.enquoted(whenContaining: separator)
        }.joined(separator: separator)

        return content
    }

}

fileprivate extension String {

    static let quote = "\""

    func enquoted(whenContaining separator: String) -> String {
        // Quote fields containing delimiters, quotes or line breaks, and double embedded quotes.
        // For more information, see https://www.rfc-editor.org/rfc/rfc4180.html
        // Also quote fields with leading whitespace, which the parser skips outside of quotes.
        if self.contains(separator) || self.contains(Self.quote) || self.contains(where: { $0.isNewline })
            || self.first?.isWhitespace == true {
            return Self.quote + self.replacingOccurrences(of: Self.quote, with: Self.quote + Self.quote) + Self.quote
        } else {
            return self
        }
    }

}
