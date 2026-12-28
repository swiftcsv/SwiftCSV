//
//  String+Lines.swift
//  SwiftCSV
//
//  Created by Naoto Kaneko on 2/24/16.
//  Copyright © 2016 Naoto Kaneko. All rights reserved.
//

extension Character {
    internal var isNewline: Bool {
        return self == "\n"
            || self == "\r\n"
            || self == "\r"
    }
}
