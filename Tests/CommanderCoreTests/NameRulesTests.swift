// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 The Axolotl Commander Authors

import Testing
import Foundation
@testable import CommanderCore

@Suite struct NameRulesTests {
    @Test func normalizationInsensitive() {
        let r = NameRules.apfsDefault
        #expect(r.same("\u{E9}", "e\u{301}"))
        #expect(NameRules(caseSensitive: true).same("\u{E9}", "e\u{301}"))
        #expect(r.key("e\u{301}") == "\u{E9}")
    }

    @Test func asciiKeysMatchTheUnicodePath() {
        let all = String((1..<128).map { Character(UnicodeScalar(UInt8($0))) })
        for rules in [NameRules(caseSensitive: false), NameRules(caseSensitive: true)] {
            let slow = rules.caseSensitive ? all.precomposedStringWithCanonicalMapping
                : all.folding(options: .caseInsensitive, locale: nil).precomposedStringWithCanonicalMapping
            #expect(rules.key(all) == slow)
            #expect(rules.key("Read Me.TXT") == (rules.caseSensitive ? "Read Me.TXT" : "read me.txt"))
        }
    }

    @Test func caseHandling() {
        #expect(NameRules.apfsDefault.same("Readme.TXT", "readme.txt"))
        #expect(!NameRules(caseSensitive: true).same("Readme", "readme"))
    }

    @Test func naturalOrder() {
        let r = NameRules.apfsDefault
        #expect(r.order("file2", "file10") == .orderedAscending)
        #expect(r.order("File2", "file10") == .orderedAscending)
        #expect(r.order("b", "A") == .orderedDescending)
        #expect(r.order("a", "a") == .orderedSame)
        // Deterministic tie-break between names equal under folding.
        #expect(r.order("a", "A") != .orderedSame)
        #expect(r.order("a", "A") == (r.order("A", "a") == .orderedAscending ? .orderedDescending : .orderedAscending))
    }

    @Test func orderFollowsTheLocaleAlphabet() {
        let cs = NameRules(caseSensitive: false, locale: Locale(identifier: "cs_CZ"))
        let names = ["Zebra", "Čáp", "Cesta", "Šnek", "Sova", "Řeka", "Rak", "Žába", "Adam", "Ábel", "dům", "Ďábel"]
        #expect(names.sorted { cs.order($0, $1) == .orderedAscending }
            == ["Ábel", "Adam", "Cesta", "Čáp", "Ďábel", "dům", "Rak", "Řeka", "Sova", "Šnek", "Zebra", "Žába"])
        // Other languages keep accented letters next to their base letter, never after "Z".
        let en = NameRules(caseSensitive: false, locale: Locale(identifier: "en_US"))
        #expect(en.order("Čáp", "Zebra") == .orderedAscending)
        #expect(cs.order("file2", "file10") == .orderedAscending)
    }

    @Test func volumeRulesDefaultForMissingPath() {
        _ = NameRules.forVolume(containing: URL(fileURLWithPath: "/definitely/not/here"))
        #expect(!NameRules.forVolume(containing: URL(fileURLWithPath: "/")).caseSensitive)
    }
}
