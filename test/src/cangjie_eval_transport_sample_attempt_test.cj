package cangjie_community_knowledge_base_test

import std.fs.{Directory, File, Path, exists}
import std.process.launch
import std.time.DateTime
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class CangjieEvalTransportSampleAttemptTest {
    // R13-502-08: raw-byte hashing preserves validated UTF-8 content identity.
    @TestCase
    public func r13BoundedReadHashPreservesUtf8AndSizeContract(): Unit {
        let root = "target/r13-byte-hash-${DateTime.now().toUnixTimeStamp().toMilliseconds()}"
        Directory.create(Path(root), recursive: true)
        let path = "${root}/transcript"
        try {
            for (text in ["", "中文😀", "{malformed JSON"]) {
                File.writeTo(Path(path), text.toArray())
                let read = ckbAbcdeReadBoundedText(path, text.toArray().size, "transcript_too_large")
                @Expect(read.ok, true)
                @Expect(read.text, text)
                @Expect(read.contentHash, benchmarkGapSha256(text))
            }
            for (offset in [Int64(65533), Int64(65534), Int64(65535)]) {
                let prefix = StringBuilder()
                for (_ in 0..offset) { prefix.append("x") }
                let unicode = "${prefix.toString()}😀中文😀"
                File.writeTo(Path(path), unicode.toArray())
                let decoded = ckbAbcdeReadBoundedText(path, unicode.size, "transcript_too_large")
                @Expect(decoded.ok, true)
                @Expect(decoded.text, unicode)
                @Expect(decoded.contentHash, benchmarkGapSha256(unicode))
            }
            File.writeTo(Path(path), [UInt8(0xf0), UInt8(0x9f), UInt8(0x98)])
            @Expect(ckbAbcdeReadBoundedText(path, 3, "transcript_too_large").diagnostic, "invalid_response_encoding")
            File.writeTo(Path(path), "中文😀".toArray())
            let oversized = ckbAbcdeReadBoundedText(path, 1, "transcript_too_large")
            @Expect(oversized.ok, false)
            @Expect(oversized.diagnostic, "transcript_too_large")
            @Expect(oversized.contentHash, "")
            File.writeTo(Path(path), [UInt8(0xff), UInt8(0x80)])
            let invalid = ckbAbcdeReadBoundedText(path, 2, "transcript_too_large")
            @Expect(invalid.ok, false)
            @Expect(invalid.diagnostic, "invalid_response_encoding")
            @Expect(invalid.contentHash, "")
        } finally { _ = launch("/bin/rm", ["-rf", root]).wait() }
    }

    // R13-502-01/02/06: provider error, not a business sample; safe diagnostic.
    @TestCase
    public func r13ProviderTransientResultRetriesWithoutStderr(): Unit {
        for (code in ["502", "503", "504"]) {
            let transcript = p5ProviderError("API Error: ${code} Bad Gateway 中文😀")
            let assessment = ckbAbcdeAssessSample(transcript, "GLM-5.2")
            let lines = transcript.trimAscii().split("\n")
            let terminal = lines[1]
            let array = "[${lines[0]},${terminal}]"
            @Expect(ckbAbcdeShouldRetryTransport(1, ckbAbcdeAssessSample(terminal, "GLM-5.2")), true)
            @Expect(ckbAbcdeShouldRetryTransport(1, ckbAbcdeAssessSample(array, "GLM-5.2")), true)
            @Expect(assessment.sampleAttempt, 0)
            @Expect(ckbAbcdeTransportClassification(1, assessment, ""), "service_unavailable")
            @Expect(ckbAbcdeShouldRetryTransport(1, assessment), true)
            let diagnostic = ckbAbcdeRenderModelTransportDiagnostic(transcript, 1, assessment, 3600, "certification", "")
            @Expect(diagnostic.contains("provider_service_unavailable"), true)
            @Expect(diagnostic.contains("Bad Gateway"), false)
        }
        for (message in ["API Error: 401 Unauthorized", "API Error: 403 Forbidden", "API Error: 5020", "unknown error"]) {
            @Expect(ckbAbcdeShouldRetryTransport(1, ckbAbcdeAssessSample(p5ProviderError(message), "GLM-5.2")), false)
        }
    }

    // R13-502-03/04: preserve success, identity and integrity precedence.
    @TestCase
    public func r13ProviderTransientResultPreservesBoundaries(): Unit {
        let error = p5ProviderError("API Error: 502 Bad Gateway")
        let success = error.replace("\"is_error\":true", "\"is_error\":false")
        @Expect(ckbAbcdeTransportClassification(0, ckbAbcdeAssessSample(success, "GLM-5.2"), ""), "business_sample")
        @Expect(ckbAbcdeTransportClassification(0, ckbAbcdeAssessSample(success, "other"), ""), "model_identity_mismatch")
        @Expect(ckbAbcdeShouldRetryTransport(1, ckbAbcdeAssessSample(error + "{bad 中文😀", "GLM-5.2")), false)
        let assessment = ckbAbcdeAssessSample(error, "GLM-5.2")
        for (diagnostic in ["invalid_response_encoding", "transcript_too_large", "malformed_json", "sandbox denied", "knowledge_transport_failure"]) {
            @Expect(ckbAbcdeShouldRetryTransport(1, assessment, diagnostic: diagnostic), false)
        }
        assessment.toolFailureCount = 1
        @Expect(ckbAbcdeShouldRetryTransport(1, assessment), false)
        var longMessage = "API Error: 502 "
        for (_ in 0..10000) { longMessage += "中文😀" }
        @Expect(ckbAbcdeShouldRetryTransport(1, ckbAbcdeAssessSample(p5ProviderError(longMessage), "GLM-5.2")), true)
    }

    // R13-502-05: exercise actual retry accounting and workspace restoration.
    @TestCase
    public func r13ProviderRetryRestoresWorkspaceAndCountsOneSample(): Unit {
        let root = "target/r13-provider-${DateTime.now().toUnixTimeStamp().toMilliseconds()}"
        let authority = "${root}/authority"
        let workspace = "${root}/workspace"
        Directory.create(Path(authority), recursive: true)
        Directory.create(Path(workspace), recursive: true)
        try {
            File.writeTo(Path(authority).join("source.cj"), "// 中文😀".toArray())
            File.writeTo(Path(workspace).join("source.cj"), "dirty".toArray())
            File.writeTo(Path(root).join("pointer"), "unchanged".toArray())
            File.writeTo(Path(root).join("binary-transcript"), [UInt8(0xff), UInt8(0xfe), UInt8(0x80)])
            let invalid = ckbAbcdeReadBoundedText("${root}/binary-transcript", 1024, "transcript_too_large")
            @Expect(invalid.ok, false)
            @Expect(invalid.diagnostic, "invalid_response_encoding")
            let error = p5ProviderError("API Error: 502 Bad Gateway")
            let evidence = ckbAbcdeRunFakeTransportRetryForTest(root, workspace, authority, "${root}/pointer",
                [1, 0], ["", ""], [error, p5AttemptTranscript("GLM-5.2", true)], "GLM-5.2", 2)
            @Expect(evidence.contains("\"transportAttemptCount\":2"), true)
            @Expect(evidence.contains("\"sampleAttemptCount\":1"), true)
            @Expect(evidence.contains("\"lineageDiagnostic\":\"ok\""), true)
            @Expect(evidence.contains("\"frozenPointerUnchanged\":true"), true)
            let exhausted = ckbAbcdeRunFakeTransportRetryForTest(root, workspace, authority, "${root}/pointer",
                [1, 1], ["", ""], [error, error], "GLM-5.2", 0)
            @Expect(exhausted.contains("\"transportAttemptCount\":1"), true)
            @Expect(exhausted.contains("\"sampleAttemptCount\":0"), true)
        } finally { _ = launch("/bin/rm", ["-rf", root]).wait() }
    }

    @TestCase
    public func p5AttemptUt01OnlyCompleteIdentityMatchedResultCreatesSample(): Unit {
        let complete = ckbAbcdeAssessSample(p5AttemptTranscript("GLM-5.2", true), "GLM-5.2")
        @Expect(complete.completeResult, true); @Expect(complete.identityMatched, true); @Expect(complete.sampleAttempt, 1)
        let timeout = ckbAbcdeAssessSample("{\"type\":\"system\",\"subtype\":\"init\",\"model\":\"GLM-5.2\"}\n", "GLM-5.2")
        @Expect(timeout.completeResult, false); @Expect(timeout.sampleAttempt, 0)
    }

    @TestCase
    public func p5AttemptBnd01MalformedInterruptedAndIdentityMismatchDoNotConsumeSample(): Unit {
        let malformed = ckbAbcdeAssessSample("{\"type\":\"result\" 中文😀", "GLM-5.2")
        @Expect(malformed.completeResult, false); @Expect(malformed.identityMatched, false)
        let mismatch = ckbAbcdeAssessSample(p5AttemptTranscript("other-model", true), "GLM-5.2")
        @Expect(mismatch.completeResult, true); @Expect(mismatch.identityMatched, false); @Expect(mismatch.sampleAttempt, 0)
        let errored = ckbAbcdeAssessSample(p5AttemptTranscript("GLM-5.2", false), "GLM-5.2")
        @Expect(errored.completeResult, false)
    }

    @TestCase
    public func p5AttemptPos01TransportFailureThenFirstSamplePassIsPassAt1(): Unit {
        let attempts = "{\"attempt\":1,\"transportAttempt\":1,\"sampleAttempt\":0,\"exitCode\":124,\"completeResult\":false}\n{\"attempt\":2,\"transportAttempt\":2,\"sampleAttempt\":1,\"exitCode\":0,\"completeResult\":true,\"identityMatched\":true}\n"
        @Expect(ckbAbcdeUnitPassAt1FromAttemptsForTest(true, attempts), true)
        @Expect(ckbAbcdeUnitPassAt1FromAttemptsForTest(false, attempts), false)
        @Expect(ckbAbcdeAgentRetryCountFromAttemptsForTest(attempts), 0)
        @Expect(ckbAbcdeBusinessRetryUsedFromAttemptsForTest(attempts), false)
    }

    @TestCase
    public func p5AttemptNeg01CompleteSampleNeverRetriesToForgePassAt1(): Unit {
        let sample = ckbAbcdeAssessSample(p5AttemptTranscript("GLM-5.2", true), "GLM-5.2")
        @Expect(ckbAbcdeShouldRetryTransport(0, sample), false)
        @Expect(ckbAbcdeUnitPassAt1FromAttemptsForTest(false, "{\"attempt\":1,\"transportAttempt\":1,\"sampleAttempt\":1,\"exitCode\":0}\n"), false)
        let retriedSample = "{\"attempt\":1,\"transportAttempt\":1,\"sampleAttempt\":1,\"exitCode\":0}\n{\"attempt\":2,\"transportAttempt\":2,\"sampleAttempt\":2,\"exitCode\":0}\n"
        @Expect(ckbAbcdeAgentRetryCountFromAttemptsForTest(retriedSample), 1)
        @Expect(ckbAbcdeBusinessRetryUsedFromAttemptsForTest(retriedSample), true)
        let incomplete = ckbAbcdeAssessSample("", "GLM-5.2")
        @Expect(ckbAbcdeShouldRetryTransport(124, incomplete), true)
    }

    @TestCase
    public func p5AttemptE2e01DirtyTimeoutWorkspaceIsReplacedFromAuthority(): Unit {
        let suffix = DateTime.now().toUnixTimeStamp().toMilliseconds()
        let root = "target/p5-attempt-恢复😀-${suffix}"
        let authority = "${root}/权威😀"
        let workspace = "${root}/工作区😀"
        Directory.create(Path(authority).join("src"), recursive: true)
        Directory.create(Path(workspace).join("src"), recursive: true)
        File.writeTo(Path(authority).join("src/solution.cj"), "// 权威中文😀\npublic func answer(): Int64 { 1 }\n".toArray())
        File.writeTo(Path(workspace).join("src/solution.cj"), "// timeout 脏修改😀\npublic func answer(): Int64 { 999 }\n".toArray())
        File.writeTo(Path(workspace).join("timeout-dirty-secret.txt"), "must disappear".toArray())
        let evidence = ckbAbcdeRestoreWorkspaceForRetry(workspace, authority, 2)
        @Expect(evidence.contains("\"restored\":true"), true)
        @Expect(evidence.contains("\"evidenceHash\":\"sha256:"), true)
        @Expect(String.fromUtf8(File.readFrom(Path(workspace).join("src/solution.cj"))).contains("权威中文😀"), true)
        @Expect(exists(Path(workspace).join("timeout-dirty-secret.txt")), false)
        _ = launch("/bin/rm", ["-rf", root]).wait()
    }
}

private func p5AttemptTranscript(model: String, success: Bool): String {
    "{\"type\":\"system\",\"subtype\":\"init\",\"model\":\"${model}\"}\n{\"type\":\"result\",\"subtype\":\"success\",\"is_error\":${!success},\"result\":\"完成中文😀\"}\n"
}

private func p5ProviderError(message: String): String {
    p5AttemptTranscript("GLM-5.2", false).replace("完成中文😀", message)
}
