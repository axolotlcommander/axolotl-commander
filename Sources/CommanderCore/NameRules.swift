// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 The Axolotl Commander Authors

public import Foundation

/// How file names compare on one volume. Canonical keys are for comparison
/// only and are never written to disk.
public struct NameRules: Sendable, Hashable {
    public let caseSensitive: Bool
    /// The alphabet names are ordered by: the user's language and region, as in Finder (Czech puts
    /// "Č" right after "C", not after "Z").
    public let locale: Locale

    public init(caseSensitive: Bool, locale: Locale = .autoupdatingCurrent) {
        self.caseSensitive = caseSensitive
        self.locale = locale
    }

    /// APFS and HFS+ default: case-insensitive, case-preserving.
    public static let apfsDefault = NameRules(caseSensitive: false)

    public static func forVolume(containing url: URL) -> NameRules {
        let probe = url.nearestExistingAncestor
        let values = try? probe.resourceValues(forKeys: [.volumeSupportsCaseSensitiveNamesKey])
        return NameRules(caseSensitive: values?.volumeSupportsCaseSensitiveNames ?? false)
    }

    /// Canonical form: NFC, plus case folding on case-insensitive volumes.
    public func key(_ name: String) -> String {
        // Most names are ASCII: NFC leaves them alone and case folding is lowercasing, so skip the
        // Unicode work (marking 100 000 items at once, spec 024).
        if name.utf8.allSatisfy({ $0 < 0x80 }) {
            return caseSensitive ? name : String(decoding: name.utf8.map { (0x41...0x5A).contains($0) ? $0 + 0x20 : $0 },
                                                 as: UTF8.self)
        }
        if caseSensitive { return name.precomposedStringWithCanonicalMapping }
        return name.folding(options: .caseInsensitive, locale: nil).precomposedStringWithCanonicalMapping
    }

    public func same(_ a: String, _ b: String) -> Bool {
        key(a) == key(b)
    }

    /// Finder-like natural order: by the locale's alphabet, case-insensitive, numbers compared by
    /// value ("file2" < "file10"), with a deterministic tie-break.
    public func order(_ a: String, _ b: String) -> ComparisonResult {
        let na = a.precomposedStringWithCanonicalMapping
        let nb = b.precomposedStringWithCanonicalMapping
        let primary = na.compare(nb, options: [.caseInsensitive, .numeric], range: nil, locale: locale)
        if primary != .orderedSame { return primary }
        let tie = Self.scalarCompare(na, nb)
        if tie != .orderedSame { return tie }
        return Self.scalarCompare(a, b)
    }

    private static func scalarCompare(_ a: String, _ b: String) -> ComparisonResult {
        var ia = a.unicodeScalars.makeIterator()
        var ib = b.unicodeScalars.makeIterator()
        while true {
            switch (ia.next(), ib.next()) {
            case (nil, nil): return .orderedSame
            case (nil, _): return .orderedAscending
            case (_, nil): return .orderedDescending
            case let (x?, y?):
                if x.value != y.value { return x.value < y.value ? .orderedAscending : .orderedDescending }
            }
        }
    }
}
