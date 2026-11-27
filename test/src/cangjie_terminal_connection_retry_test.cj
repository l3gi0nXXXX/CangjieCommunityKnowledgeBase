package cangjie_community_knowledge_base_test

import std.fs.{Directory, File, Path, remove}
import std.unittest.testmacro.*

private func tcResetMessage(): String {
    "API Error: Connection to the API was lost (ECONNRESET)"
}

private func tcTranscript(message: String, error!: Bool = true): String {
    let escaped = message.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n")
    "{\"type\":\"system\",\"subtype\":\"init\",\"model\":\"GLM-5.2\"}\n" +
        "{\"type\":\"result\",\"subtype\":\"success\",\"is_error\":${error},\"result\":\"${escaped}\"}\n"
}

@Test
public class CkbTerminalConnectionRetryTest {
    @TestCase
    public func tc01TypedConnectionResetWithoutStderrIsRetryableNotASample(): Unit {
        let transcript = tcTranscript(tcResetMessage())
        let assessment = ckbAbcdeAssessSample(transcript, "GLM-5.2")
        @Expect(assessment.completeResult, false)
        @Expect(assessment.sampleAttempt, 0)
        @Expect(ckbAbcdeTransportClassification(1, assessment, ""), "connection_interrupted")
        @Expect(ckbAbcdeShouldRetryTransport(1, assessment), true)
        let diagnostic = ckbAbcdeRenderModelTransportDiagnostic(transcript, 1, assessment, 3600, "certification", "")
        @Expect(diagnostic.contains("provider_connection_interrupted"), true)
        @Expect(diagnostic.contains("ECONNRESET"), false)
    }

    @TestCase
    public func tc02SuccessfulOrUnrelatedErrorTextNeverTriggersRetry(): Unit {
        let success = ckbAbcdeAssessSample(tcTranscript(tcResetMessage(), error: false), "GLM-5.2")
        @Expect(ckbAbcdeTransportClassification(0, success, ""), "business_sample")
        @Expect(ckbAbcdeShouldRetryTransport(0, success), false)
        for (message in ["API Error: 401 Unauthorized", "API Error: context too long",
            "example: " + tcResetMessage(), "Connection to the API was lost", "ECONNRESET"]) {
            @Expect(ckbAbcdeShouldRetryTransport(1, ckbAbcdeAssessSample(tcTranscript(message), "GLM-5.2")), false)
        }
    }

    @TestCase
    public func tc03IntegrityAndKnowledgeFailureKeepPrecedence(): Unit {
        let transcript = tcTranscript(tcResetMessage())
        for (value in [transcript + "{坏🙂", transcript + transcript]) {
            @Expect(ckbAbcdeShouldRetryTransport(1, ckbAbcdeAssessSample(value, "GLM-5.2")), false)
        }
        let assessment = ckbAbcdeAssessSample(transcript, "GLM-5.2")
        for (diagnostic in ["invalid_response_encoding", "transcript_too_large", "malformed_json",
            "sandbox denied", "knowledge_transport_failure"]) {
            @Expect(ckbAbcdeShouldRetryTransport(1, assessment, diagnostic: diagnostic), false)
        }
        assessment.toolFailureCount = 1
        @Expect(ckbAbcdeShouldRetryTransport(1, assessment), false)
    }

    @TestCase
    public func tc04JsonCarriersUnicodeAndBinaryBoundariesRemainSafe(): Unit {
        let lines = tcTranscript(tcResetMessage() + " 中文🙂" + String(Array<Rune>(2048, repeat: r'中'))).trimAscii().split("\n")
        for (value in [lines[1], "[" + lines[0] + "," + lines[1] + "]", lines[0] + "\n" + lines[1]]) {
            let assessment = ckbAbcdeAssessSample(value, "GLM-5.2")
            @Expect(ckbAbcdeTransportClassification(1, assessment, ""), "connection_interrupted")
            @Expect(assessment.sampleAttempt, 0)
        }
        let root = Path("target/tc04-" + ckbCoreNowMillis().toString())
        Directory.create(root, recursive: true)
        try {
            let invalid: Array<UInt8> = [0xff, 0x80]
            File.writeTo(root.join("transcript"), invalid)
            @Expect(ckbAbcdeReadBoundedText(root.join("transcript").toString(), 1024,
                "transcript_too_large").diagnostic, "invalid_response_encoding")
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func tc05ExistingRetryCapRestoreAndSingleSampleAccountingRemain(): Unit {
        @Expect(ckbAbcdeDevelopmentTransportAttemptLimitForTest(2), 3)
        let root = Path("target/tc05-" + ckbCoreNowMillis().toString())
        Directory.create(root.join("authority"), recursive: true)
        Directory.create(root.join("workspace"), recursive: true)
        try {
            File.writeTo(root.join("authority/source.cj"), "// 中文🙂".toArray())
            File.writeTo(root.join("workspace/source.cj"), "dirty".toArray())
            File.writeTo(root.join("pointer"), "unchanged".toArray())
            let evidence = ckbAbcdeRunFakeTransportRetryForTest(root.toString(), root.join("workspace").toString(),
                root.join("authority").toString(), root.join("pointer").toString(), [1, 0], ["", ""],
                [tcTranscript(tcResetMessage()), tcTranscript("完成", error: false)], "GLM-5.2", 2)
            @Expect(evidence.contains("\"transportAttemptCount\":2"), true)
            @Expect(evidence.contains("\"sampleAttemptCount\":1"), true)
            @Expect(evidence.contains("\"lineageDiagnostic\":\"ok\""), true)
            @Expect(evidence.contains("\"frozenPointerUnchanged\":true"), true)
            let exhausted = ckbAbcdeRunFakeTransportRetryForTest(root.toString(), root.join("workspace").toString(),
                root.join("authority").toString(), root.join("pointer").toString(), [1, 0], ["", ""],
                [tcTranscript(tcResetMessage()), tcTranscript("完成", error: false)], "GLM-5.2", 0)
            @Expect(exhausted.contains("\"transportAttemptCount\":1"), true)
            @Expect(exhausted.contains("\"sampleAttemptCount\":0"), true)
        } finally { remove(root, recursive: true) }
        for (message in ["API Error: 502 Bad Gateway", "API Error: 503 unavailable", "API Error: 504 timeout"]) {
            @Expect(ckbAbcdeShouldRetryTransport(1, ckbAbcdeAssessSample(tcTranscript(message), "GLM-5.2")), true)
        }
    }
}
