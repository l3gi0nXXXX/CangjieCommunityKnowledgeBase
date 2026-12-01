package cangjie_community_knowledge_base_test

import std.unittest.*
import std.unittest.testmacro.*

@Test
public class CkbXmlCompletionRecoveryTest {
    @TestCase
    public func xr01OneXmlCarrierPreservesUnicodeAndLongSource(): Unit {
        let body = StringBuilder()
        for (_ in 0..4000) { body.append("中文😀") }
        let source = "public func answer(): String { \"" + body.toString() + "\" }\r\n"
        let result = ckbAbcdeExtractSingleCompletion(xcrTranscript(
            "<solution_cj>" + xcrPayload(source) + "</solution_cj>").toArray())
        @Expect(result.ok, true)
        @Expect(result.solutionCj == source, true)
        @Expect(result.answerHash, benchmarkGapSha256(source))
        @Expect(result.completionCount, 1)
        @Expect(result.toolCallCount, 0)
    }

    @TestCase
    public func xr02AmbiguousAndMalformedCarriersRemainRejected(): Unit {
        let payload = xcrPayload("public func answer(): Int64 { 42 }")
        for (text in ["prose<solution_cj>" + payload + "</solution_cj>",
            "<solution_cj>" + payload + "</solution_cj>prose",
            "<solution_cj attr='x'>" + payload + "</solution_cj>",
            "<solution_cj>" + payload, "<solution_cj>{broken}</solution_cj>",
            "<solution_cj><solution_cj>" + payload + "</solution_cj></solution_cj>",
            "<solution_cj>" + payload + "</solution_cj><solution_cj>" + payload + "</solution_cj>",
            "<solution_cj>" + payload + payload + "</solution_cj>",
            "<solution_cj>{\"solution_cj\":\"a\",\"solution_cj\":\"b\"}</solution_cj>",
            "<solution_cj>{\"solution_cj\":\"a\",\"extra\":1}</solution_cj>",
            "<solution_cj>```json\n" + payload + "\n```</solution_cj>"]) {
            @Expect(ckbAbcdeExtractSingleCompletion(xcrTranscript(text).toArray()).ok, false)
        }
    }

    @TestCase
    public func xr03IdentityToolsMultiplicityAndEncodingStayEnforced(): Unit {
        let transcript = xcrTranscript("<solution_cj>" + xcrPayload("中文😀") + "</solution_cj>")
        @Expect(ckbAbcdeExtractSingleCompletion(transcript.replace("GLM-5.2", "other").toArray()).ok, false)
        @Expect(ckbAbcdeExtractSingleCompletion(transcript.replace("glm-5.2", "other").toArray()).ok, false)
        @Expect(ckbAbcdeExtractSingleCompletion((transcript + "\n" + transcript).toArray()).ok, false)
        let tool = "{\"type\":\"assistant\",\"message\":{\"model\":\"glm-5.2\",\"content\":[{\"type\":\"tool_use\",\"id\":\"x\",\"name\":\"shell\",\"input\":{}}]}}\n"
        @Expect(ckbAbcdeExtractSingleCompletion((tool + transcript).toArray()).ok, false)
        let invalid = ckbAbcdeExtractSingleCompletion([UInt8(255), UInt8(0), UInt8(254)])
        @Expect(invalid.ok, false)
        @Expect(invalid.diagnostic, "invalid_response_encoding")
    }

    @TestCase
    public func xr04ExistingCarriersAndAsciiWhitespaceKeepSourceExact(): Unit {
        let source = "public func answer(): String { \"中文😀\" }\n"
        let payload = xcrPayload(source)
        for (text in [payload, "```json\n" + payload + "\n```",
            " \r\n<solution_cj>\r\n" + payload + "\r\n</solution_cj>\t "]) {
            let result = ckbAbcdeExtractSingleCompletion(xcrTranscript(text).toArray())
            @Expect(result.ok, true)
            @Expect(result.solutionCj == source, true)
            @Expect(result.answerHash, benchmarkGapSha256(source))
        }
    }
}

private func xcrPayload(source: String): String {
    "{\"solution_cj\":\"" + ckbAbcdeJsonEscape(source) + "\"}"
}

private func xcrTranscript(payload: String): String {
    let escaped = ckbAbcdeJsonEscape(payload)
    "{\"type\":\"system\",\"subtype\":\"init\",\"model\":\"GLM-5.2\"}\n" +
        "{\"type\":\"assistant\",\"message\":{\"model\":\"glm-5.2\",\"content\":[{\"type\":\"text\",\"text\":\"" + escaped + "\"}]}}\n" +
        "{\"type\":\"result\",\"subtype\":\"success\",\"is_error\":false,\"modelUsage\":{\"GLM-5.2\":{}},\"result\":\"" + escaped + "\"}"
}
