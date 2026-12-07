// Copyright 2026 Apple Inc.
//
// Use of this source code is governed by a BSD-3-clause license that can
// be found in the LICENSE file or at https://opensource.org/licenses/BSD-3-Clause

import Foundation
import Tokenizers

/// Turns generated tokens into text deltas while re-decoding only a short tail of tokens per step.
///
/// After each clean decode the decoder keeps the last token as context: SentencePiece needs a prior
/// token to infer the leading space of the next one, and `decode([last])` is a prefix of
/// `decode([last, next])` for the supported tokenizers. A character spread over several tokens
/// (byte-fallback or byte-level emoji, for example) is the exception: its last token alone decodes
/// to U+FFFD, so the decoder keeps all of that character's tokens instead. Keeping only the last one
/// would make every later decode start with U+FFFD and hold the rest of the stream back.
struct IncrementalTextDecoder {
    private let tokenizer: any Tokenizer
    private var pendingTokens: [Int] = []
    private var previousText = ""

    init(tokenizer: any Tokenizer) {
        self.tokenizer = tokenizer
    }

    /// Adds `token` and returns the text it completes, or `nil` while the tokens so far end inside a
    /// multi-byte character. The text can be empty.
    mutating func append(_ token: Int) -> String? {
        pendingTokens.append(token)
        let decoded = tokenizer.decode(tokens: pendingTokens)
        // Check the whole decode, not only the delta: some tokenizers emit one U+FFFD per attempt at
        // an incomplete sequence, so two partial tokens can decode to the same text and an empty delta.
        if Self.isIncomplete(decoded) {
            previousText = decoded
            return nil
        }
        let common = decoded.commonPrefix(with: previousText)
        let delta = String(decoded.dropFirst(common.count))
        keepContext()
        return delta
    }

    /// Keeps the shortest tail of `pendingTokens` that decodes cleanly, normally just the last token.
    private mutating func keepContext() {
        for start in pendingTokens.indices.reversed() {
            let tail = Array(pendingTokens[start...])
            let text = tokenizer.decode(tokens: tail)
            if !Self.isIncomplete(text) {
                pendingTokens = tail
                previousText = text
                return
            }
        }
        pendingTokens.removeAll(keepingCapacity: true)
        previousText = ""
    }

    private static func isIncomplete(_ text: String) -> Bool {
        text.unicodeScalars.contains("\u{FFFD}")
    }
}
