//
//  EnumeratedViewTests.swift
//  SwiftCSV
//
//  Created by Christian Tietze on 2016-10-25.
//  Copyright © 2016 Naoto Kaneko. All rights reserved.
//

import XCTest
@testable import SwiftCSV

class EnumeratedViewTests: XCTestCase {
    let string = "id,name,age\n1,Alice,18\n2,Bob,19\n3,Charlie,20"
    var csv: CSV<Enumerated>!

    override func setUpWithError() throws {
        csv = try CSV<Enumerated>(string: string, delimiter: ",", loadColumns: true)
    }

    override func tearDownWithError() throws {
        csv = nil
    }

    func testRows() {
        let expected = [
            ["1", "Alice", "18"],
            ["2", "Bob", "19"],
            ["3", "Charlie", "20"]
        ]
        XCTAssertEqual(csv.rows, expected)
    }

    func testRows_WithLimit() throws {
        csv = try CSV<Enumerated>(string: string, delimiter: ",", rowLimit: 2)
        let expected = [
            ["1", "Alice", "18"],
            ["2", "Bob", "19"]
        ]
        XCTAssertEqual(csv.rows, expected)
    }

    func testEnumerateAsArrayWithOverflowingRowLimit() throws {
        var rows = [[String]]()
        try csv.enumerateAsArray(startAt: 1, rowLimit: Int.max) { rows.append($0) }
        XCTAssertEqual(rows, csv.rows)

        rows = []
        try csv.enumerateAsArray(startAt: Int.max, rowLimit: 1) { rows.append($0) }
        XCTAssertTrue(rows.isEmpty)
    }

    func testEnumerateAsArrayWithNonOverflowingRowLimits() throws {
        for limit in [nil, -1, Int.max - 1] as [Int?] {
            var rows = [[String]]()
            try csv.enumerateAsArray(startAt: 1, rowLimit: limit) { rows.append($0) }
            XCTAssertEqual(rows, csv.rows)
        }

        for limit in [0, 1, 2] {
            var rows = [[String]]()
            try csv.enumerateAsArray(startAt: 1, rowLimit: limit) { rows.append($0) }
            XCTAssertEqual(rows, Array(csv.rows.prefix(limit)))
        }
    }

    func testEnumerateAsArrayWithNegativeOffsetPreservesExistingLimits() throws {
        let text = "a\nb\nc"
        let allRows = [["a"], ["b"], ["c"]]
        func expectRows(offset: Int, limit: Int?, expected: [[String]]) throws {
            var rows = [[String]]()
            try Parser.enumerateAsArray(text: text, delimiter: CSVDelimiter.comma,
                                        startAt: offset, rowLimit: limit) { rows.append($0) }
            XCTAssertEqual(rows, expected, "offset: \(offset), limit: \(String(describing: limit))")
        }
        try expectRows(offset: -1, limit: nil, expected: allRows)
        try expectRows(offset: -1, limit: -1, expected: allRows)
        try expectRows(offset: -1, limit: 0, expected: [])
        try expectRows(offset: -1, limit: 1, expected: [])
        try expectRows(offset: -1, limit: 2, expected: [["a"]])
        try expectRows(offset: -1, limit: Int.max, expected: allRows)
        try expectRows(offset: Int.min, limit: Int.max, expected: [])
    }

    func testCSVInitializersWithOverflowingRowLimit() throws {
        let enumerated = try CSV<Enumerated>(string: string, delimiter: ",", rowLimit: Int.max)
        XCTAssertEqual(enumerated.rows, csv.rows)

        let named = try CSV<Named>(string: string, delimiter: ",", rowLimit: Int.max)
        XCTAssertEqual(named.rows, [
            ["id": "1", "name": "Alice", "age": "18"],
            ["id": "2", "name": "Bob", "age": "19"],
            ["id": "3", "name": "Charlie", "age": "20"]
        ])
    }

    func testColumns() {
        let expected = [
            Enumerated.Column(header: "id", rows: ["1", "2", "3"]),
            Enumerated.Column(header: "name", rows: ["Alice", "Bob", "Charlie"]),
            Enumerated.Column(header: "age", rows: ["18", "19", "20"])
        ]
        XCTAssertEqual(csv.columns, expected)
    }

    func testColumns_WithLimit() throws {
        csv = try CSV<Enumerated>(string: string, delimiter: ",", rowLimit: 2)
        let expected = [
            Enumerated.Column(header: "id", rows: ["1", "2"]),
            Enumerated.Column(header: "name", rows: ["Alice", "Bob"]),
            Enumerated.Column(header: "age", rows: ["18", "19"])
        ]
        XCTAssertEqual(csv.columns, expected)
    }

    func testFillsIncompleteRows() throws {
        csv = try CSV<Enumerated>(string: "id,name,age\n1,Alice,18\n2\n3,Charlie", delimiter: ",", loadColumns: true)

        let expectedRows = [
            ["1", "Alice", "18"],
            ["2", "", ""],
            ["3", "Charlie", ""]
        ]
        XCTAssertEqual(csv.rows, expectedRows)

        let expectedColumns = [
            Enumerated.Column(header: "id", rows: ["1", "2", "3"]),
            Enumerated.Column(header: "name", rows: ["Alice", "", "Charlie"]),
            Enumerated.Column(header: "age", rows: ["18", "", ""])
        ]
        XCTAssertEqual(csv.columns, expectedColumns)
    }

    func testSerialization() throws {
        // Comma-separated values.
        XCTAssertEqual(csv.serialized, "id,name,age\n1,Alice,18\n2,Bob,19\n3,Charlie,20")

        // Comma-separated values with double quotes and embedded delimiters in cells.
        csv = try CSV<Enumerated>(string: "id,\"the, name\",age\n1,\"Alice, In, Wonderland\",18\n2,Bob,19\n3,Charlie,20")
        XCTAssertEqual(csv.serialized, "id,\"the, name\",age\n1,\"Alice, In, Wonderland\",18\n2,Bob,19\n3,Charlie,20")

        // Tab-separated values with implicit delimiter (delimiter guessing).
        csv = try CSV<Enumerated>(string: "id\tname\tage\n1\tAlice\t18\n2\tBob\t19\n3\tCharlie\t20")
        XCTAssertEqual(csv.serialized, "id\tname\tage\n1\tAlice\t18\n2\tBob\t19\n3\tCharlie\t20")

        // Tab-separated values with double quotes and embedded delimiters in cells.
        csv = try CSV<Enumerated>(string: "id\t\"the\t name\"\tage\n1\t\"Alice\t In\t Wonderland\"\t18\n2\tBob\t19\n3\tCharlie\t20")
        XCTAssertEqual(csv.serialized, "id\t\"the\t name\"\tage\n1\t\"Alice\t In\t Wonderland\"\t18\n2\tBob\t19\n3\tCharlie\t20")

        // Tab-separated values with explicit alternate delimiter (tab) and embedded default delimiters (commas) in cells.
        csv = try CSV<Enumerated>(string: "id\tthe, name,age\n1\tAlice, In, Wonderland\t18\n2\tBob\t19\n3\tCharlie\t20", delimiter: .tab)
        XCTAssertEqual(csv.serialized, "id\tthe, name,age\n1\tAlice, In, Wonderland\t18\n2\tBob\t19\n3\tCharlie\t20")
    }
}
