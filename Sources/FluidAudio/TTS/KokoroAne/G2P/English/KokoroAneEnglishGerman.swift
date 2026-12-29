#if TTS
import Foundation

/// German names and places for the English frontend. A word the lexicon
/// doesn't know went to the G2P model, which reads every spelling as
/// English: "Wagner" came out "WAG-ner", "Scholz" "skolz", "Gelsenkirchen"
/// "JEL-sen-kur-chen". German spelling is regular enough to read by rule, so
/// a word that looks German is read here instead: German letters, said with
/// the English sounds closest to them (the way a careful American who knows
/// German says a name). The voice only learned English phonemes, so a German
/// sound English lacks gets its nearest English one: "ü" and "ö" are "oo"
/// and "er", the "ch" of "ich" is "sh", that of "Bach" is "k".
///
/// A port of the Notations web app's `lib/tts/builtin/german.ts`; the two
/// are tested against the same vectors. Words are handled as arrays of
/// `Character`, so ä, ö, ü and ß are one letter each, as in the web version.
enum KokoroAneEnglishGerman {

    private static let vowels: Set<Character> = Set("aeiouäöüy")
    private static func isVowel(_ c: Character?) -> Bool { c.map(vowels.contains) ?? false }

    /// Second halves of compound place names, said with their own (secondary) stress.
    private static let components: [String] = [
        "hausen", "kirchen", "münster", "brücken", "weiler", "brück", "stadt", "dorf", "burg", "berg",
        "heim", "feld", "bach", "wald", "stein", "furt", "thal", "hof", "tal", "see",
    ]

    /// Spellings only German uses: one is enough.
    private static let strong =
        "[äöüß]|(?<!mi|di)sch(?!ool|olar|olas|em|iz|edul)|tz|dt|^pf|pf$|mpf|^zw|"
        + "(?:hausen|kirchen|ingen|stadt|dorf|burg|berg|heim|feld|wald|furt|brück|brücken|münster|weiler)$|"
        + "[lrn]z$"

    /// German first names and surnames with no telltale spelling.
    private static let names: Set<String> = Set(
        ("wagner weber werner wolfgang wilhelm walther volker uwe jens klaus hans helmut horst gerhard "
            + "manfred rainer reiner gisela ursula olaf lindner kohl goethe hegel kant weil ernst egon ingrid "
            + "jutta heike frauke birgit dagmar sabine ralf rolf detlef dirk sven jan jakob johann johannes "
            + "anke silke elke wiebke merkel habeck baerbock steinmeier merz söder scholz kiel ulm jena bonn "
            + "trier essen erfurt kassel bochum wuppertal potsdam rostock lübeck mainz koblenz marburg giessen "
            + "aachen hannover luzern joachim dortmund duisburg kaiser bauer meyer meier mayer maier becker "
            + "hoffmann koch richter klein "
            + "wolf neumann schwarz braun zimmermann krüger hartmann lange krause lehmann köhler huber "
            + "kaufmann vogel friedrich heinrich dietrich ludwig gottfried siegfried wiener")
            .split(separator: " ").map(String.init))

    /// ICU regular expressions, which match on UTF-16 like JavaScript's.
    private static func test(_ pattern: String, _ s: String) -> Bool {
        s.range(of: pattern, options: .regularExpression) != nil
    }

    /// Whether a word the lexicon doesn't know should be read as German: a
    /// German-only spelling, or two weaker signs (a W, V or Z at the start,
    /// "ei"/"ie"/"eu", a German ending, a z after a consonant), or a common
    /// German name. Only proper nouns (capitalized) and words with umlauts:
    /// an unknown lower-case English word ("vibecoded") stays with the G2P model.
    static func looksGerman(_ word: String) -> Bool {
        guard test("^\\p{L}+$", word) else { return false }
        let lower = word.lowercased()
        let capitalized = word.first != lower.first
        if test("[äöüß]", lower) { return true }
        guard capitalized, lower.count >= 3 else { return false }
        if names.contains(lower) { return true }
        if test(strong, lower) { return true }
        var signs = 0
        if test("^[wvz][aeiouy]", lower) { signs += 1 }
        if test("ei|ie|eu|äu", lower) { signs += 1 }
        if test("(?:mann|ner|ler|rich|hard|helm|bert|olf|ke|el|ck|ern|auer)$", lower) { signs += 1 }
        if test("^kn|[^aeiouyz]z|z[^aeiouyz]|[aou]ch[st]?$", lower) { signs += 1 }
        if test("(?<![aeiq])(?:ae|oe|ue)(?!s?$|d$|ing|r)", lower) { signs += 1 }
        return signs >= 2
    }

    /// "Goethe", "Mueller", "Baerbock": the umlaut written out as two letters.
    private static func umlauts(_ word: String) -> String {
        word
            .replacingOccurrences(of: "(?<![aeiouq])ae", with: "ä", options: .regularExpression)
            .replacingOccurrences(of: "(?<![aeiouq])oe", with: "ö", options: .regularExpression)
            .replacingOccurrences(of: "(?<![aeiouq])ue", with: "ü", options: .regularExpression)
    }

    /// The word cut before a compound's last part ("gelsen" + "kirchen"), or nil.
    private static func splitCompound(_ word: String) -> (String, String)? {
        for part in components where word.count - part.count >= 3 && word.hasSuffix(part) {
            return (String(word.dropLast(part.count)), part)
        }
        return nil
    }

    /// Misaki phonemes for a German word: stress on the first syllable (German
    /// names nearly always have it), and a compound's last part ("-burg",
    /// "-kirchen") gets its own secondary stress.
    static func germanPhonemes(_ word: String) -> String {
        let lower = umlauts(word.lowercased())
        var parts: [(String, String)] = []
        var rest = lower
        while let split = splitCompound(rest) {
            parts.insert((split.1, "ˌ"), at: 0)
            rest = split.0
        }
        parts.insert((rest, "ˈ"), at: 0)
        return parts.map { syllables($0.0, stress: $0.1) }.joined()
    }

    private struct Unit {
        /// Letters this unit spells.
        let text: String
        let vowel: Bool
        /// Phonemes; vowels are filled in once length and stress are known.
        var said: String
    }

    /// Letter groups, longest first; vowels and consonants apart.
    private static let vowelGroups: [[Character]] = [
        "ieh", "äu", "eu", "ei", "ey", "ai", "ay", "au", "ie", "aa", "ee", "oo", "ah", "eh", "ih", "oh", "uh",
        "äh", "öh", "üh",
    ].map { Array($0) }

    /// Vowels before which the "ch" is the back "ach" sound, "k".
    private static let backVowels: Set<String> = ["a", "o", "u", "au", "aa", "oo", "ah", "oh", "uh"]

    private static func units(_ word: [Character]) -> [Unit] {
        var out: [Unit] = []
        var i = 0
        func at(_ k: Int) -> Character? { k < word.count ? word[k] : nil }
        func startsWith(_ prefix: String) -> Bool {
            let p = Array(prefix)
            return i + p.count <= word.count && Array(word[i..<(i + p.count)]) == p
        }
        while i < word.count {
            if let group = vowelGroups.first(where: { g in
                i + g.count <= word.count && Array(word[i..<(i + g.count)]) == g
                    && !(g.last == "h" && isVowel(at(i + g.count)))
            }) {
                out.append(Unit(text: String(group), vowel: true, said: ""))
                i += group.count
                continue
            }
            let c = word[i]
            if isVowel(c) {
                out.append(Unit(text: String(c), vowel: true, said: ""))
                i += 1
                continue
            }
            let start = i == 0
            let before = out.last
            func take(_ n: Int, _ said: String) {
                out.append(Unit(text: String(word[i..<min(i + n, word.count)]), vowel: false, said: said))
                i += n
            }
            if startsWith("tsch") {
                take(4, "ʧ")
            } else if startsWith("sch") {
                take(3, "ʃ")
            } else if startsWith("chs") {
                take(3, "ks")
            } else if startsWith("ch") {
                // The "ach" sound (after a, o, u, au) is "k"; the "ich" sound is "sh".
                let back = before.map { $0.vowel && backVowels.contains($0.text) } ?? false
                take(2, start || back ? "k" : "ʃ")
            } else if startsWith("ck") {
                take(2, "k")
            } else if startsWith("tz") {
                take(2, "ts")
            } else if startsWith("dt") {
                take(2, "t")
            } else if startsWith("th") {
                take(2, "t")
            } else if startsWith("ph") {
                take(2, "f")
            } else if startsWith("pf") {
                take(2, "pf")
            } else if startsWith("qu") {
                take(2, "kv")
            } else if startsWith("ng") {
                take(2, "ŋ")
            } else if startsWith("nk") {
                take(2, "ŋk")
            } else if start && (startsWith("sp") || startsWith("st")) {
                take(2, at(i + 1) == "p" ? "ʃp" : "ʃt")
            } else if c == "s" && at(i + 1) == "s" {
                take(2, "s")
            } else if c == "ß" {
                take(1, "s")
            } else if c == "s" {
                let voiced =
                    isVowel(at(i + 1))
                    && (start || (before?.vowel ?? false)
                        || (before?.text ?? "").contains(where: { "lnr".contains($0) }))
                take(1, voiced ? "z" : "s")
            } else if c == "z" {
                take(1, "ts")
            } else if c == "w" {
                take(1, "v")
            } else if c == "v" {
                take(1, "f")
            } else if c == "j" {
                take(1, "j")
            } else if c == "x" {
                take(1, "ks")
            } else if c == "c" {
                take(1, at(i + 1).map { "eiäy".contains($0) } ?? false ? "ts" : "k")
            } else if c == "h" {
                // A length mark after a vowel ("Ruhe", "Wohnung"), except "Johann", "Johanna".
                let mark = ((before?.vowel ?? false) && at(i + 1) != "a") || before?.text == "r"
                take(1, mark ? "" : "h")
            } else if c == "r" {
                take(1, "ɹ")
            } else if c == at(i + 1) {
                take(2, plain(c))
            } else {
                take(1, plain(c))
            }
        }
        return out
    }

    private static func plain(_ c: Character) -> String {
        if c == "g" { return "ɡ" }
        return ("a"..."z").contains(c) ? String(c) : ""
    }

    private static let voiced: [String: String] = ["b": "p", "d": "t", "ɡ": "k", "z": "s"]

    /// Final devoicing: b, d, g at the end of a word or before another consonant are p, t, k.
    private static func devoice(_ u: inout [Unit]) {
        for k in u.indices {
            guard !u[k].vowel, let unvoiced = voiced[u[k].said] else { continue }
            let next = k + 1 < u.count ? u[k + 1] : nil
            // "-ig" stays "ig" (Leipzig, König), as English says it.
            if u[k].said == "ɡ" && k > 0 && u[k - 1].text == "i" && next == nil { continue }
            if let next, next.vowel || ["l", "r", "n", "j"].contains(next.text) { continue }
            u[k].said = unvoiced
        }
    }

    private static let long: [String: String] = [
        "a": "ɑ", "e": "A", "i": "i", "o": "O", "u": "u", "ä": "A", "ö": "ɜ", "ü": "u", "y": "i",
    ]
    private static let short: [String: String] = [
        "a": "ɑ", "e": "ɛ", "i": "ɪ", "o": "ɔ", "u": "ʊ", "ä": "ɛ", "ö": "ɜ", "ü": "ʊ", "y": "ɪ",
    ]
    private static let groups: [String: String] = [
        "ie": "i", "ieh": "i", "ih": "i", "ei": "I", "ey": "I", "ai": "I", "ay": "I", "au": "W", "eu": "Y",
        "äu": "Y", "aa": "ɑ", "ah": "ɑ", "ee": "A", "eh": "A", "oo": "O", "oh": "O", "uh": "u", "äh": "A",
        "öh": "ɜ", "üh": "u",
    ]

    /// Consonants after an unstressed e that make it an ending (-e, -en, -el, -er, -es, -et, -em).
    private static let lastEndings: Set<String> = ["", "l", "n", "r", "s", "t", "m", "rn", "rs", "ns", "rt", "nd"]

    /// One part of a word to phonemes, `stress` on its first vowel.
    private static func syllables(_ part: String, stress: String) -> String {
        var u = units(Array(part))
        devoice(&u)
        let vowelIndices = u.indices.filter { u[$0].vowel }
        for (n, k) in vowelIndices.enumerated() {
            let text = u[k].text
            let after = u[(k + 1)...]
            let nextVowel = after.firstIndex(where: { $0.vowel })
            let between = nextVowel.map { after[..<$0] } ?? after
            let letters = between.map(\.text).joined()
            let last = n == vowelIndices.count - 1
            let r = between.first?.said == "ɹ"
            var said: String
            if let group = groups[text] {
                said = group
            } else if text == "e" && n > 0
                && (last ? lastEndings.contains(letters) : letters.first.map { "lnrstm".contains($0) } ?? false)
            {
                // Unstressed e in an ending is "uh".
                said = "ə"
            } else if text == "ö" || (text == "ü" && r) {
                said = "ɜ"
            } else {
                // Long before one consonant and a vowel, at the end, or in a word of
                // one syllable ending in one consonant ("Graz"); else short.
                let open = between.isEmpty || (between.count == 1 && letters.count == 1 && nextVowel != nil)
                let closedMono = vowelIndices.count == 1 && between.count == 1 && letters.count == 1
                said = ((open || closedMono) ? long : short)[text] ?? ""
            }
            // ö and ü before r share it ("Jörg", "Nürnberg"); ö elsewhere is "er".
            if said == "ɜ" && !r { said = "ɜɹ" }
            u[k].said = (n == 0 ? stress : "") + said
        }
        return u.map(\.said).joined()
    }
}
#endif
