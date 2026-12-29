//
//  Serializer.swift
//  SwiftCSV
//

import Foundation

enum Serializer {

    static let newline = "\n"

    static func serialize(header: [String], rows: [[String]], delimiter: CSVDelimiter) -> String {
        let head = serializeRow(row: header, delimiter: delimiter) + newline

        let content = rows.map { row in
            serializeRow(row: row, delimiter: delimiter)
        }.joined(separator: newline)

        return head + content
    }


    static func serializeRow(row: [String], delimiter: CSVDelimiter) -> String {
        let separator = delimiter.rawValue

        let content = row.map { cell in
            cell.enquoted(whenContaining: separator)
        }.joined(separator: String(separator))

        return content
    }

}

fileprivate extension String {

    static let quote = "\""

    func enquoted(whenContaining separator: Character) -> String {
        // Quote fields containing delimiters, quotes or line breaks, and double embedded quotes.
        // For more information, see https://www.rfc-editor.org/rfc/rfc4180.html
        // Also quote fields with leading whitespace, which the parser skips outside of quotes.
        let hasSeparator = CSVDelimiter.recognizedScalar(for: separator)
            .map { unicodeScalars.contains($0) } ?? contains(separator)
        if hasSeparator || unicodeScalars.contains("\"") || self.contains(where: { $0.isNewline })
            || self.first?.isWhitespace == true {
            let escaped = replacingOccurrences(of: Self.quote, with: Self.quote + Self.quote, options: .literal)
            return Self.quote + escaped + Self.quote
        } else {
            return self
        }
    }

}
