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

final class CombiningMarkTests: XCTestCase {
    func testLeadingMarkAfterDelimiter() throws {
        for delimiter in CSVDelimiter.recognized {
            let separator = delimiter.rawValue
            let text = "x\(separator)y\r\na\(separator)\u{301}b"
            let csv = try EnumeratedCSV(string: text, delimiter: delimiter)
            XCTAssertEqual(csv.rows, [["a", "\u{301}b"]])
            XCTAssertEqual(try EnumeratedCSV(string: csv.serialized, delimiter: delimiter).rows, csv.rows)
        }
    }

    func testLeadingMarkAfterOpeningQuote() throws {
        let csv = try EnumeratedCSV(string: "x,y\n\"\u{301}b\",a", delimiter: .comma)
        XCTAssertEqual(csv.rows, [["\u{301}b", "a"]])
    }

    func testGuessDelimiterWithLeadingMarksInHeader() throws {
        let csv = try EnumeratedCSV(string: "\"\u{301}a,b\";\u{301}c\n1;2")
        XCTAssertEqual(csv.header, ["\u{301}a,b", "\u{301}c"])
        XCTAssertEqual(csv.rows, [["1", "2"]])
    }

    func testLiteralSeparatorAndEscapedQuoteBeforeMarksRoundTrip() throws {
        let csv = try EnumeratedCSV(string: "x,y\n\"a,\u{301}b\",\"c\"\"\u{301}d\"", delimiter: .comma)
        XCTAssertEqual(csv.rows, [["a,\u{301}b", "c\"\u{301}d"]])
        XCTAssertEqual(try EnumeratedCSV(string: csv.serialized, delimiter: .comma).rows, csv.rows)
    }

    func testCustomDelimiterStaysOneCharacter() throws {
        let separator: Character = ",\u{301}"
        let csv = try EnumeratedCSV(string: "x\(separator)y\na,b\(separator)c", delimiter: .character(separator))
        XCTAssertEqual(csv.header, ["x", "y"])
        XCTAssertEqual(csv.rows, [["a,b", "c"]])

        let accented = try EnumeratedCSV(string: "xey\ne\u{301}eok", delimiter: "e")
        XCTAssertEqual(accented.rows, [["é", "ok"]])
    }
}

class ParserTests: XCTestCase {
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
