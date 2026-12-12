//
//  ParserTests.swift
//  SwiftCSV
//
//  Created by Christian Tietze on 22.11.21.
//  Copyright © 2021 Naoto Kaneko. All rights reserved.
//

import XCTest
@testable import SwiftCSV

class FinalEmptyFieldTests: XCTestCase {
    func testTrailingEmptyFieldIsPreservedWithoutNewline() throws {
        for suffix in [",", ",\"\"", ",,"] {
            let withoutNewline = try Parser.array(text: "value" + suffix, delimiter: .comma)
            let withNewline = try Parser.array(text: "value" + suffix + "\n", delimiter: .comma)
            XCTAssertEqual(withoutNewline, withNewline)
        }
    }

    func testQuotedEmptySingleFieldIsPreserved() throws {
        XCTAssertEqual(try Parser.array(text: "\"\"", delimiter: .comma), [[""]])
        let csv = try EnumeratedCSV(string: "header\n\"\"", delimiter: .comma)
        XCTAssertEqual(csv.rows, [[""]])
    }

    func testHeaderAndRowKeepTrailingEmptyColumns() throws {
        let csv = try EnumeratedCSV(string: "name,\nAlice,", delimiter: .comma)
        XCTAssertEqual(csv.header, ["name", ""])
        XCTAssertEqual(csv.rows, [["Alice", ""]])
        XCTAssertEqual(csv.serialized, "name,\nAlice,")
    }

    func testEmptyAndCompletedInputDoNotGainRows() throws {
        XCTAssertEqual(try Parser.array(text: "", delimiter: .comma), [])
        XCTAssertEqual(try Parser.array(text: " \t", delimiter: .comma), [])
        XCTAssertEqual(try Parser.array(text: "value\n", delimiter: .comma), [["value"]])
    }

    func testOffsetsAndLimitsStillExcludeRows() throws {
        XCTAssertEqual(try Parser.array(text: "value", delimiter: .comma, startAt: 1), [])
        XCTAssertEqual(try Parser.array(text: "\"\"", delimiter: .comma, rowLimit: 0), [])
        XCTAssertEqual(try Parser.array(text: "a\n\"\"", delimiter: .comma, rowLimit: 1), [["a"]])
    }
}

class ParserTests: XCTestCase {
    func testRejectsUnterminatedQuotedFieldAtEOF() {
        for row in ["\"", "\"partial", "\"line\nbreak", "\"a\"\""] {
            let text = "header\nvalue\n" + row
            XCTAssertThrowsError(try EnumeratedCSV(string: text, delimiter: .comma), row.debugDescription) { error in
                guard case CSVParseError.quotation = error else {
                    return XCTFail("Expected a quotation error for \(row.debugDescription), got \(error)")
                }
            }
        }
    }

    func testAcceptsClosingQuoteAfterDoubledQuoteAtEOF() throws {
        let csv = try EnumeratedCSV(string: "header\n\"a\"\"\"", delimiter: .comma)
        XCTAssertEqual(csv.rows, [["a\""]])
    }

    func testPreservesQuotedAndFollowingFieldsWithoutFinalNewline() throws {
        let mixed = try EnumeratedCSV(string: "first,second\n\"x\",y", delimiter: .comma)
        XCTAssertEqual(mixed.rows, [["x", "y"]])

        let trailingEmpty = try EnumeratedCSV(string: "first,second\n\"x\",", delimiter: .comma)
        XCTAssertEqual(trailingEmpty.rows, [["x", ""]])
    }

    func testRoundTripsQuotedCellEndingInUnicodePrependScalar() throws {
        let csv = try EnumeratedCSV(string: "header\nx,\u{0600}", delimiter: .semicolon)
        XCTAssertEqual(csv.rows, [["x,\u{0600}"]])

        let serialized = csv.content.serialize(header: csv.header, delimiter: .comma)
        let reparsed = try EnumeratedCSV(string: serialized, delimiter: .comma)
        XCTAssertEqual(reparsed.rows, [["x,\u{0600}"]])
    }

    func testRowLimitDoesNotReadUnterminatedQuotedField() throws {
        let csv = try EnumeratedCSV(string: "header\nvalue\n\"partial", delimiter: .comma, rowLimit: 1)
        XCTAssertEqual(csv.rows, [["value"]])
    }

    func testZeroRowLimitDoesNotParseSkippedRows() throws {
        let csv = try EnumeratedCSV(string: "header\nvalue\n\"partial", delimiter: .comma, rowLimit: 1)

        XCTAssertNoThrow(try csv.enumerateAsArray(startAt: 3, rowLimit: 0) { _ in
            XCTFail("Expected no rows for a zero row limit")
        })
    }

    func testParsesMultiScalarCustomDelimiter() throws {
        let csv = try EnumeratedCSV(string: "first👩‍💻second\nx👩‍💻y", delimiter: .character("👩‍💻"))
        XCTAssertEqual(csv.header, ["first", "second"])
        XCTAssertEqual(csv.rows, [["x", "y"]])
    }

    func testKeepsQuoteBearingDelimiterIntact() throws {
        let csv = try EnumeratedCSV(string: "first\"\u{0301}second\n\"x\"\"\u{0301}y", delimiter: .character("\"\u{0301}"))
        XCTAssertEqual(csv.header, ["first", "second"])
        XCTAssertEqual(csv.rows, [["x", "y"]])
    }

    func testDoesNotTreatQuoteClusterFragmentAsDelimiter() {
        let text = "header\n\"x\"\u{0301}y"
        XCTAssertThrowsError(try EnumeratedCSV(string: text, delimiter: .character("\u{0301}"))) { error in
            guard case CSVParseError.quotation = error else {
                return XCTFail("Expected a quotation error, got \(error)")
            }
        }
    }

    func testRoundTripsEscapedQuotesJoinedToUnicodePayload() throws {
        let examples = [
            ("header\n\"\"\"\u{0301}\"", "\"\u{0301}"),
            ("header\n\"\"\"\u{0301},\"", "\"\u{0301},"),
            ("header\n\"\u{0600}\"\"\"", "\u{0600}\"")
        ]
        for (text, value) in examples {
            let csv = try EnumeratedCSV(string: text, delimiter: .comma)
            XCTAssertEqual(csv.rows, [[value]])
            XCTAssertEqual(csv.serialized, text)
            XCTAssertEqual(try EnumeratedCSV(string: csv.serialized, delimiter: .comma).rows, [[value]])
        }
    }

    func testParseArray_RowLimitAndOffset() throws {
        let string = "id,name\n1,foo\n2,bar\n3,baz"

        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 1, rowLimit: nil),
                       [["1","foo"], ["2","bar"], ["3","baz"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 2, rowLimit: nil),
                       [["2","bar"], ["3","baz"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 3, rowLimit: nil),
                       [["3","baz"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 4, rowLimit: nil),
                       [])

        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 0, rowLimit: nil),
                       [["id","name"], ["1","foo"], ["2","bar"], ["3","baz"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 0, rowLimit: -1),
                       [["id","name"], ["1","foo"], ["2","bar"], ["3","baz"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 0, rowLimit: 0),
                       [])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 0, rowLimit: 1),
                       [["id","name"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 0, rowLimit: 2),
                       [["id","name"], ["1","foo"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 0, rowLimit: 3),
                       [["id","name"], ["1","foo"], ["2","bar"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 0, rowLimit: 4),
                       [["id","name"], ["1","foo"], ["2","bar"], ["3","baz"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 0, rowLimit: 5),
                       [["id","name"], ["1","foo"], ["2","bar"], ["3","baz"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 0, rowLimit: 999),
                       [["id","name"], ["1","foo"], ["2","bar"], ["3","baz"]])

        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 1, rowLimit: 1),
                       [["1","foo"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 1, rowLimit: 2),
                       [["1","foo"], ["2","bar"]])

        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 2, rowLimit: 1),
                       [["2","bar"]])
        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 2, rowLimit: 2),
                       [["2","bar"], ["3","baz"]])


        XCTAssertEqual(try Parser.array(text: string, delimiter: ",", startAt: 5, rowLimit: 1),
                       [])
    }
}

final class DuplicateHeaderTests: XCTestCase {
    private let text = """
    en,comment,de,en,en-GB,fr,es,it
    ,,,,,,,
    Efficiency,,,,,,,
    %@,,,,,,,
    """

    func testNamedViewRejectsDuplicateHeaders() {
        XCTAssertThrowsError(try CSV<Named>(string: text)) { error in
            guard case CSVParseError.duplicateHeader(name: "en") = error else {
                return XCTFail("Expected a duplicate-header error, got \(error)")
            }
        }
    }

    func testEnumeratedViewPreservesDuplicateHeaderColumns() throws {
        let csv = try CSV<Enumerated>(string: text)

        XCTAssertEqual(csv.header, ["en", "comment", "de", "en", "en-GB", "fr", "es", "it"])
        XCTAssertEqual(csv.rows[1], ["Efficiency", "", "", "", "", "", "", ""])
        XCTAssertEqual(csv.columns?.filter { $0.header == "en" }.count, 2)
    }

    func testDictionaryEnumerationRejectsDuplicateHeaders() throws {
        let csv = try CSV<Enumerated>(string: text)

        XCTAssertThrowsError(try csv.enumerateAsDict { _ in }) { error in
            guard case CSVParseError.duplicateHeader(name: "en") = error else {
                return XCTFail("Expected a duplicate-header error, got \(error)")
            }
        }
    }
}
