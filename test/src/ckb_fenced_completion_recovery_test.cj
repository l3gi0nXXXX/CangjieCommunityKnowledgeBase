package cangjie_community_knowledge_base_test

import std.fs.{Directory, File, Path, canonicalize, remove}
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class CkbFencedCompletionRecoveryTest {
    @TestCase
    public func fn01CanonicalJsonRemainsByteIdentical(): Unit {
        let source = "public func answer(): String { \"中文😀\" }"
        let result = ckbAbcdeExtractSingleCompletion(fcrTranscript(fcrPayload(source)).toArray())
        @Expect(result.ok, true)
        @Expect(result.solutionCj == source, true)
        @Expect(result.answerHash, benchmarkGapSha256(source))
        @Expect(result.completionCount, 1)
        @Expect(result.toolCallCount, 0)
    }

    @TestCase
    public func fn02JsonFenceExtractsOneOriginalProgram(): Unit {
        let source = "public func answer(): Int64 { 42 }"
        let result = ckbAbcdeExtractSingleCompletion(
            fcrTranscript("```json\n" + fcrPayload(source) + "\n```").toArray())
        @Expect(result.ok, true)
        @Expect(result.solutionCj == source, true)
        @Expect(result.answerHash, benchmarkGapSha256(source))
        @Expect(result.completionCount, 1)
    }

    @TestCase
    public func fn02UnlabelledFenceAndCrLfKeepSourceExact(): Unit {
        let source = "public func answer(): String { \"中文😀\\n\" }\r\n"
        for (opening in ["```", "```json"]) {
            let result = ckbAbcdeExtractSingleCompletion(
                fcrTranscript(opening + "\r\n" + fcrPayload(source) + "\r\n```").toArray())
            @Expect(result.ok, true)
            @Expect(result.solutionCj == source, true)
        }
    }

    @TestCase
    public func fn03AmbiguousOrMalformedPayloadsRemainRejected(): Unit {
        let payload = fcrPayload("public func answer(): Int64 { 42 }")
        for (text in ["Prose\n```json\n" + payload + "\n```",
            "```json\n" + payload, "```json\n{broken}\n```",
            "```json\n" + payload + "\n```\n```json\n" + payload + "\n```",
            "```json\n" + payload + payload + "\n```",
            "```python\n" + payload + "\n```",
            "```json\n{\"solution_cj\":\"a\",\"solution_cj\":\"b\"}\n```",
            "```json\n{\"solution_cj\":\"a\",\"extra\":1}\n```"]) {
            @Expect(ckbAbcdeExtractSingleCompletion(fcrTranscript(text).toArray()).ok, false)
        }
    }

    @TestCase
    public func fn03IdentityToolsAndSingleCompletionStayEnforced(): Unit {
        let transcript = fcrTranscript("```json\n" + fcrPayload("public func answer(): Int64 { 42 }") + "\n```")
        @Expect(ckbAbcdeExtractSingleCompletion(transcript.replace("GLM-5.2", "other-model").toArray()).ok, false)
        @Expect(ckbAbcdeExtractSingleCompletion(transcript.replace("glm-5.2", "other-model").toArray()).ok, false)
        let tool = "{\"type\":\"assistant\",\"message\":{\"model\":\"glm-5.2\",\"content\":[{\"type\":\"tool_use\",\"id\":\"forbidden\",\"name\":\"shell\",\"input\":{}}]}}\n"
        @Expect(ckbAbcdeExtractSingleCompletion((tool + transcript).toArray()).ok, false)
        @Expect(ckbAbcdeExtractSingleCompletion((transcript + "\n" + transcript).toArray()).ok, false)
    }

    @TestCase
    public func fn04UnicodeLongSourceAndInvalidEncodingAreSafe(): Unit {
        let builder = StringBuilder()
        for (_ in 0..3000) { builder.append("中文😀") }
        let source = "public func answer(): String { \"" + builder.toString() + "\" }"
        let result = ckbAbcdeExtractSingleCompletion(
            fcrTranscript("```json\n" + fcrPayload(source) + "\n```").toArray())
        @Expect(result.ok, true)
        @Expect(result.solutionCj == source, true)
        @Expect(result.answerHash, benchmarkGapSha256(source))
        let invalid = ckbAbcdeExtractSingleCompletion([UInt8(255), UInt8(254)])
        @Expect(invalid.ok, false)
        @Expect(invalid.diagnostic, "invalid_response_encoding")
    }
    @TestCase
    public func fr01SelectedOriginalSampleIsRecoveredWithoutWriting(): Unit {
        let root = fcrCaseFixture("fr01")
        try {
            let before = File.readFrom(root.join("claude-transcript.jsonl"))
            let recovered = ckbAbcdeReadRecoverableGenerationCase(root.toString())
            @Expect(recovered.ok, true)
            @Expect(recovered.needsFreeze, true)
            @Expect(recovered.completion.solutionCj == "package answer\n\npublic func answer(): String { \"中文😀\" }", true)
            @Expect(File.readFrom(root.join("claude-transcript.jsonl")) == before, true)
            @Expect(Directory.readFrom(root).size, 4)
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func fr02ExistingFrozenProgramRemainsUnchanged(): Unit {
        let root = fcrCaseFixture("fr02")
        try {
            let first = ckbAbcdeReadRecoverableGenerationCase(root.toString())
            @Expect(first.ok, true)
            fcrFreezeExisting(root, first.completion)
            let before = File.readFrom(root.join("frozen-completion/solution.cj"))
            let again = ckbAbcdeReadRecoverableGenerationCase(root.toString())
            @Expect(again.ok, true)
            @Expect(again.needsFreeze, false)
            @Expect(again.completion.solutionCj.toArray() == before, true)
            @Expect(File.readFrom(root.join("frozen-completion/solution.cj")) == before, true)
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func fr03AlteredFrozenAnswerIsRejected(): Unit {
        let root = fcrCaseFixture("fr03-frozen")
        try {
            let first = ckbAbcdeReadRecoverableGenerationCase(root.toString())
            fcrFreezeExisting(root, first.completion)
            File.writeTo(root.join("frozen-completion/solution.cj"), "tampered".toArray())
            let result = ckbAbcdeReadRecoverableGenerationCase(root.toString())
            @Expect(result.ok, false)
            @Expect(result.diagnostic, "generation_recovery_frozen_answer_mismatch")
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func fr03LineageEncodingAndSampleCountAreFailClosed(): Unit {
        let root = fcrCaseFixture("fr03-lineage")
        try {
            let transcript = File.readFrom(root.join("claude-transcript.jsonl"))
            File.writeTo(root.join("claude-transcript.jsonl"), [UInt8(255), UInt8(254)])
            @Expect(ckbAbcdeReadRecoverableGenerationCase(root.toString()).ok, false)
            File.writeTo(root.join("claude-transcript.jsonl"), transcript)
            let attempts = String.fromUtf8(File.readFrom(root.join("claude-attempts.jsonl")))
            File.writeTo(root.join("claude-attempts.jsonl"), (attempts + attempts).toArray())
            @Expect(ckbAbcdeReadRecoverableGenerationCase(root.toString()).ok, false)
            File.writeTo(root.join("claude-attempts.jsonl"), "{broken}".toArray())
            @Expect(ckbAbcdeReadRecoverableGenerationCase(root.toString()).ok, false)
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func fr04ExplicitRecoveryCannotFallBackToGeneration(): Unit {
        let invoker = CkbInProcessReproRunnerInvoker(
            recoverGenerationInputHash: benchmarkGapSha256("missing original tree"))
        let result = invoker.generate([], "/tmp/ckb-recovery-missing-input-fixture")
        @Expect(result[0], 1)
        @Expect(result[1], "")
    }

    @TestCase
    public func fr05RecoveryOptionsRejectWrongModeHashAndConflictingResume(): Unit {
        let hash = benchmarkGapSha256("original generation tree")
        let wrongMode = parseCkbReproVerifyOptions(["--mode", "release-verify",
            "--recover-generation-input-hash", hash])
        @Expect(wrongMode.ok, false)
        @Expect(wrongMode.diagnostic, "generation_recovery_options_invalid")
        let badHash = parseCkbReproVerifyOptions(["--mode", "run-certify",
            "--recover-generation-input-hash", "not-a-hash"])
        @Expect(badHash.diagnostic, "generation_recovery_options_invalid")
        let mixed = parseCkbReproVerifyOptions(["--mode", "run-certify",
            "--recover-generation-input-hash", hash, "--resume-generation-seal", hash])
        @Expect(mixed.diagnostic, "generation_recovery_options_invalid")
        let missingEvaluator = parseCkbReproVerifyOptions(["--mode", "run-certify",
            "--recover-generation-input-hash", hash])
        @Expect(missingEvaluator.diagnostic, "resume_evaluator_identity_required")
    }

    @TestCase
    public func fr06P8ArgumentsHydrateManifestBeforeProtocolChecks(): Unit {
        let root = fcrCaseFixture("fr06")
        try {
            let runtime = root.join("fake-runtime")
            File.writeTo(runtime, "fixture, never executed".toArray())
            let runtimePath = canonicalize(runtime).toString()
            let plain = benchmarkGapSha256("fixture").replace("sha256:", "")
            let hash = "sha256:" + plain
            let manifest = "{\"generationProtocol\":\"completion-only-v1\",\"samplesPerCase\":1," +
                "\"datasetVersion\":\"fixture\",\"knowledgeVersion\":\"fixture\",\"modelVersion\":\"GLM-5.2\",\"providerIdentityHash\":\"" + hash + "\"," +
                "\"skillBundleHash\":\"" + plain + "\",\"samplingCapabilityHash\":\"" + plain + "\",\"outputSchemaHash\":\"" + plain + "\"," +
                "\"studentContextRoot\":\"/missing-fake-context\",\"studentContextManifestHash\":\"" + hash + "\",\"studentContextCompositeHash\":\"" + hash + "\",\"combinationAuditHash\":\"" + hash + "\"," +
                "\"providerPromptCapabilityPath\":\"/missing-fake-capability\",\"providerPromptCapabilityHash\":\"" + hash + "\",\"effectivePromptByteBudget\":188416," +
                "\"studentContextCandidateRoot\":\"/missing-fake-candidate\",\"studentContextCandidateSetHash\":\"" + hash + "\",\"completionControlPath\":\"/missing-fake-control\",\"completionControlHash\":\"" + hash + "\"," +
                "\"providerIdentityPath\":\"/missing-fake-provider\",\"providerRuntimeExecutablePath\":\"" + ckbAbcdeJsonEscape(runtimePath) + "\"}"
            let manifestPath = root.join("run-manifest.json")
            File.writeTo(manifestPath, manifest.toArray())
            let args = ["--run-mode", "certification", "--generate-only", "--groups", "D",
                "--runs-root", root.parent.toString(), "--run-id", root.toString().replace(root.parent.toString() + "/", ""),
                "--case-start", "0", "--case-end", "163",
                "--claude-bin", runtimePath, "--certification-run-manifest", manifestPath.toString()]
            @Expect(parseCkbAbcdeRunnerOptions(args).generationProtocol, "")
            let result = ckbAbcdeRecoverCompletedGenerationFromP8(args, root.toString(), hash)
            @Expect(result[0], 1)
            @Expect(result[1], "student_validation_identity_invalid")
            @Expect(File.readFrom(runtime) == "fixture, never executed".toArray(), true)
        } finally { remove(root, recursive: true) }
    }

}

private func fcrPayload(source: String): String {
    "{\"solution_cj\":\"" + ckbAbcdeJsonEscape(source) + "\"}"
}

private func fcrTranscript(payload: String): String {
    let escaped = ckbAbcdeJsonEscape(payload)
    "{\"type\":\"system\",\"subtype\":\"init\",\"model\":\"GLM-5.2\"}\n" +
        "{\"type\":\"assistant\",\"message\":{\"role\":\"assistant\",\"model\":\"glm-5.2\",\"content\":[{\"type\":\"text\",\"text\":\"" + escaped + "\"}]}}\n" +
        "{\"type\":\"result\",\"subtype\":\"success\",\"is_error\":false,\"modelUsage\":{\"GLM-5.2\":{}},\"result\":\"" + escaped + "\"}"
}

private func fcrCaseFixture(name: String): Path {
    let root = Path("/tmp/ckb-fcr-" + name + "-" + ckbCoreNowMillis().toString())
    Directory.create(root.join("authoritative-workspace/src"), recursive: true)
    let source = "public func answer(): String { \"中文😀\" }"
    let transcript = fcrTranscript("```json\n" + fcrPayload(source) + "\n```")
    File.writeTo(root.join("claude-transcript.jsonl"), transcript.toArray())
    File.writeTo(root.join("authoritative-workspace/src/solution.cj"),
        "package answer\n\npublic func answer(): String { \"starter\" }\n".toArray())
    File.writeTo(root.join("attempt-evidence.json"),
        "{\"sampleAttemptCount\":1,\"selectedBusinessSample\":1,\"selectedTransportAttempt\":1,\"unresolvedTransport\":0}".toArray())
    File.writeTo(root.join("claude-attempts.jsonl"),
        ("{\"classification\":\"business_sample\",\"sampleAttempt\":1,\"transportAttempt\":1,\"exitCode\":0,\"completeResult\":true,\"identityMatched\":true,\"transcriptHash\":\"" + benchmarkGapSha256(transcript) + "\"}\n").toArray())
    root
}

private func fcrFreezeExisting(root: Path, completion: CkbAbcdeSingleCompletion): Unit {
    @Expect(ckbAbcdeFreezeCompletion(root.join("frozen-completion").toString(), completion), "ok")
    File.writeTo(root.join("generation-evidence.json"),
        ("{\"answerHash\":\"" + completion.answerHash + "\",\"completionCount\":1,\"toolCallCount\":0,\"executionFeedbackCount\":0}").toArray())
    File.writeTo(root.join("answer-freeze.json"),
        ("{\"answerHash\":\"" + completion.answerHash + "\",\"sequence\":2}").toArray())
}
