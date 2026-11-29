//
//  TrimOutputForRestore.swift
//  RsyncUI
//
//  Created by Thomas Evensen on 05/05/2021.
//

import Foundation

@MainActor
final class TrimOutputForRestore {
    var trimmeddata: [String]?

    /// One `rsync --list-only` entry: permissions, size, date, time and the name.
    /// Example: `-rw-r--r--          1,234 2026/11/29 07:51:07 Documents/a file.txt`
    /// Summary lines such as "sent ... bytes" or "total size is ... speedup is ..."
    /// do not start with permissions and are left out.
    nonisolated static func filename(fromListLine line: String) -> String? {
        let pattern = #/^[-dlcbps][-rwxsStT]{9}[.+@]?\s+\S+\s+\S+\s+\S+ (.+)$/#
        guard let match = line.trimmingCharacters(in: .newlines).wholeMatch(of: pattern) else { return nil }
        let name = String(match.1)
        // Finder metadata is never offered for restore
        guard (name as NSString).lastPathComponent != ".DS_Store" else { return nil }
        return name
    }

    init(_ stringoutputfromrsync: [String]) {
        trimmeddata = stringoutputfromrsync.compactMap { line in
            Self.filename(fromListLine: line).map { "./" + $0 }
        }
    }
}
