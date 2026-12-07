// Copyright 2026 Apple Inc.
//
// Use of this source code is governed by a BSD-3-clause license that can
// be found in the LICENSE file or at https://opensource.org/licenses/BSD-3-Clause

import TestUtilities
import Testing

@testable import CoreAILanguageModels

/// `MockTokenizer` has one token per UTF-8 byte, so every non-ASCII character spans several tokens,
/// as emoji do with byte-level and byte-fallback tokenizers.
@Suite("IncrementalTextDecoder")
struct IncrementalTextDecoderTests {
    private func stream(_ text: String) -> (deltas: [String?], joined: String) {
        var decoder = IncrementalTextDecoder(tokenizer: MockTokenizer())
        let deltas = text.utf8.map { decoder.append(Int($0)) }
        return (deltas, deltas.compactMap { $0 }.joined())
    }

    @Test("Streams ASCII text one token at a time")
    func ascii() {
        let (deltas, joined) = stream("hello")
        #expect(deltas == ["h", "e", "l", "l", "o"])
        #expect(joined == "hello")
    }

    @Test("Keeps streaming after a character split across several tokens", arguments: ["a😀 b", "😀😀", "日本語 ok"])
    func multiTokenCharacter(text: String) {
        #expect(stream(text).joined == text)
    }

    @Test("Holds the partial tokens of a character until it is complete")
    func holdsPartialCharacter() {
        let (deltas, _) = stream("😀x")
        #expect(deltas == [nil, nil, nil, "😀", "x"])
    }
}
