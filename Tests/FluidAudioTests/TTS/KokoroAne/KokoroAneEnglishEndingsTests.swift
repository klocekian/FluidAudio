import Foundation
import XCTest

@testable import FluidAudio

/// Misaki's `-s` / `-ed` / `-ing` rules on a known stem, and heteronyms read
/// by their part of speech. The Misaki lexicon leaves regular inflections out
/// (Misaki derives them) and keeps one reading per heteronym.
final class KokoroAneEnglishEndingsTests: XCTestCase {

    private static func tokens(_ s: String) -> [String] { s.map(String.init) }

    private let phonemizer = KokoroAneEnglishPhonemizer(
        wordToPhonemes: [
            "character": tokens("kˈɛɹəktəɹ"), "reward": tokens("ɹəwˈɔɹd"), "establish": tokens("əstˈæblɪʃ"),
            "ability": tokens("əbˈɪləɾi"), "delete": tokens("dəlˈit"), "start": tokens("stˈɑɹt"),
            "read": tokens("ɹˈid"), "stop": tokens("stˈɑp"), "ask": tokens("ˈæsk"), "hand": tokens("hˈænd"),
            "the": tokens("ði"), "it": tokens("ɪt"), "she": tokens("ʃi"), "music": tokens("mjˈuzɪk"),
            "door": tokens("dˈɔɹ"), "well": tokens("wˈɛl"), "show": tokens("ʃˈO"), "please": tokens("plˈiz"),
            "this": tokens("ðɪs"), "record": tokens("ɹˈɛkəɹd"), "records": tokens("ɹˈɛkəɹdz"),
            "use": tokens("jˈuz"), "close": tokens("klˈOs"), "i": tokens("ˈI"), "have": tokens("hæv"),
            "book": tokens("bˈʊk"), "yesterday": tokens("jˈɛstəɹdˌA"), "every": tokens("ˈɛvəɹi"), "day": tokens("dˈA"),
            "note": tokens("nˈOt"), "did": tokens("dˈɪd"), "you": tokens("ju"), "used": tokens("jˈuzd"),
            "regime": tokens("ɹAʒˈim"), "resume": tokens("ɹəzˈum"), "zurich": tokens("zˈuɹɪk"),
            "is": tokens("ɪz"), "to": tokens("tu"), "cut": tokens("kˈʌt"), "we": tokens("wi"),
        ],
        allowedPunctuation: ["."])

    private func say(_ text: String, misses: inout [String]) async throws -> String {
        var missed: [String] = []
        let out = try await phonemizer.phonemize(text) { word in
            missed.append(word)
            return ["?"]
        }
        misses += missed
        return out
    }

    func testEndingsOnKnownStemsSkipTheModel() async throws {
        var misses: [String] = []
        let a = try await say("characters rewards", misses: &misses)
        XCTAssertEqual(a, "kˈɛɹəktəɹz ɹəwˈɔɹdz")
        let b = try await say("establishes abilities", misses: &misses)
        XCTAssertEqual(b, "əstˈæblɪʃᵻz əbˈɪləɾiz")
        let c = try await say("deleted started asked handed", misses: &misses)
        XCTAssertEqual(c, "dəlˈiɾᵻd stˈɑɹɾᵻd ˈæskt hˈændᵻd")
        let d = try await say("reading stopping deleting", misses: &misses)
        XCTAssertEqual(d, "ɹˈidɪŋ stˈɑpɪŋ dəlˈiɾɪŋ")
        XCTAssertEqual(misses, [])
    }

    func testUnknownStemStillGoesToTheModel() async throws {
        var misses: [String] = []
        _ = try await say("glorbs", misses: &misses)
        XCTAssertEqual(misses, ["glorbs"])
    }

    func testHeteronymsByPartOfSpeech() async throws {
        var misses: [String] = []
        let noun = try await say("The records show it.", misses: &misses)
        XCTAssertEqual(noun, "ði ɹˈɛkəɹdz ʃˈO ɪt.")
        let verb = try await say("She records music.", misses: &misses)
        XCTAssertEqual(verb, "ʃi ɹəkˈɔɹdz mjˈuzɪk.")
        let please = try await say("Please record this.", misses: &misses)
        XCTAssertEqual(please, "plˈiz ɹəkˈɔɹd ðɪs.")
        let command = try await say("Close the door.", misses: &misses)
        XCTAssertEqual(command, "klˈOz ði dˈɔɹ.")
        let use = try await say("Use it well.", misses: &misses)
        XCTAssertEqual(use, "jˈuz ɪt wˈɛl.")
    }

    func testPastTenseFromTheWordsAround() async throws {
        var misses: [String] = []
        let cases: [(String, String)] = [
            ("I have read it.", "ˈI hæv ɹˈɛd ɪt."),
            ("She read the book.", "ʃi ɹˈɛd ði bˈʊk."),
            ("I read it yesterday.", "ˈI ɹˈɛd ɪt jˈɛstəɹdˌA."),
            ("I read every day.", "ˈI ɹˈid ˈɛvəɹi dˈA."),
            ("Read the note.", "ɹˈid ði nˈOt."),
            ("Did you read it.", "dˈɪd ju ɹˈid ɪt."),
            ("I used to read.", "ˈI jˈust tu ɹˈid."),
            ("It is used to cut.", "ɪt ɪz jˈuzd tu kˈʌt."),
            ("We used it.", "wi jˈuzd ɪt."),
        ]
        for (text, expected) in cases {
            let said = try await say(text, misses: &misses)
            XCTAssertEqual(said, expected, text)
        }
        XCTAssertEqual(misses, [])
    }

    func testReadStaysPresentWhereThePastOnlyLooksLikely() async throws {
        func tense(_ s: String) -> String? {
            let words = s.split(separator: " ").map(String.init)
            return KokoroAneEnglishPhonemizer.tense(words, words.firstIndex(of: "read")!)
        }
        XCTAssertNil(tense("i'll read the last chapter tonight"))
        XCTAssertNil(tense("we'll read it later"))
        XCTAssertNil(tense("make it read better"))
        XCTAssertNil(tense("let it read aloud"))
        XCTAssertNil(tense("i read the last page every night"))
        XCTAssertEqual(tense("i read it last night"), "VBD")
        XCTAssertEqual(tense("have it read to you"), "VBD")
        // A past-time word counts in the read's own clause or an earlier one.
        var misses: [String] = []
        let later = try await say("When you read this, it is already late.", misses: &misses)
        XCTAssertTrue(later.contains("ɹˈid"), later)
        let earlier = try await say("Yesterday, I read the note.", misses: &misses)
        XCTAssertTrue(earlier.contains("ɹˈɛd"), earlier)
    }

    func testAccentsAreDroppedUnlessOnTheLastLetter() async throws {
        var misses: [String] = []
        let regime = try await say("régime Zürich", misses: &misses)
        XCTAssertEqual(regime, "ɹAʒˈim zˈuɹɪk")
        XCTAssertEqual(misses, [])
        _ = try await say("résumé", misses: &misses)
        XCTAssertEqual(misses, ["résumé"])  // not "resume" the verb
        XCTAssertEqual(KokoroAneEnglishPhonemizer.stripAccents("naïve"), "naive")
        XCTAssertTrue(KokoroAneEnglishPhonemizer.endsAccented("rosés"))
    }

    func testMisakiEndingSounds() {
        XCTAssertEqual(KokoroAneEnglishPhonemizer.suffixEd("ˈæsk"), "ˈæskt")
        XCTAssertEqual(KokoroAneEnglishPhonemizer.suffixEd("hˈænd"), "hˈændᵻd")
        XCTAssertEqual(KokoroAneEnglishPhonemizer.suffixEd("dəlˈit"), "dəlˈiɾᵻd")
        XCTAssertEqual(KokoroAneEnglishPhonemizer.suffixEd("dəlˈit", british: true), "dəlˈitɪd")
        XCTAssertEqual(KokoroAneEnglishPhonemizer.suffixIng("stˈɑɹt"), "stˈɑɹɾɪŋ")
        XCTAssertEqual(KokoroAneEnglishPhonemizer.suffixS("bˈɔs"), "bˈɔsᵻz")
    }
}
