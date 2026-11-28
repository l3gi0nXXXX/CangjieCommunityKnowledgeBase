package cangjie_community_knowledge_base_test

import std.fs.{Directory, File, Path, canonicalize, exists, remove}
import std.unittest.testmacro.*

private func etTranscript(message: String, success!: Bool = false): String {
    "{\"type\":\"system\",\"subtype\":\"init\",\"model\":\"GLM-5.2\"}\n" +
        (if(success){"{\"type\":\"assistant\",\"message\":{\"role\":\"assistant\",\"model\":\"glm-5.2\",\"content\":[{\"type\":\"text\",\"text\":\"${ckbAbcdeJsonEscape(message)}\"}]}}\n"}else{""}) +
        "{\"type\":\"result\",\"subtype\":\"success\",\"is_error\":${!success},\"modelUsage\":{\"GLM-5.2\":{}},\"result\":\"${ckbAbcdeJsonEscape(message)}\"}\n"
}

private func etOptions(): CkbAbcdeRunnerOptions {
    let options = CkbAbcdeRunnerOptions()
    options.expectedModelVersion = "GLM-5.2"; options.modelTimeoutSeconds = 3600; options.transportRetries = 2
    options.studentContextCompositeHash = benchmarkGapSha256("fixture-context")
    options.combinationAuditHash = benchmarkGapSha256("fixture-audit")
    options
}

private func etRow(root: Path, attempt: Int64, transcript: String, classification: String): String {
    let success = classification == "business_sample"
    "{\"attempt\":${attempt},\"transportAttempt\":${attempt},\"modelTimeoutSeconds\":3600,\"sampleAttempt\":${if(success){1}else{0}},\"exitCode\":${if(success){0}else{1}},\"classification\":\"${classification}\",\"completeResult\":${success},\"identityMatched\":${success},\"workspaceRestored\":${attempt>1},\"restoreEvidenceHash\":\"\",\"sessionIdHash\":\"${benchmarkGapSha256("fixture-session-${attempt}")}\",\"runtimeHomeId\":\"${benchmarkGapSha256(canonicalize(root.join("runtime-home/attempt-${attempt}")).toString())}\",\"sandboxProbeHash\":\"${benchmarkGapSha256("{\"ok\":true}")}\",\"transcriptHash\":\"${benchmarkGapSha256(transcript)}\",\"stderrHash\":\"${benchmarkGapSha256("")}\",\"diagnosticHash\":\"${benchmarkGapSha256("{\"legacy\":true}")}\",\"retryUsed\":false,\"fallbackUsed\":false}\n"
}

private func etFixture(name: String, message!: String = "API Error: Connection to the API was lost (ECONNRESET)"): Path {
    let root = Path("/tmp/ckb-et-" + name + "-" + ckbCoreNowMillis().toString())
    for (name in ["authoritative-workspace/src", "workspace/src", "case/starter/src", "runtime-home/attempt-1"]) {
        Directory.create(root.join(name), recursive: true)
    }
    let starter = "package answer\n\npublic func answer(): String { \"starter\" }\n"
    for (name in ["authoritative-workspace/src/solution.cj", "workspace/src/solution.cj", "case/starter/src/solution.cj"]) {
        File.writeTo(root.join(name), starter.toArray())
    }
    let transcript = etTranscript(message)
    let attempts = etRow(root, 1, transcript, "terminal_failure")
    for (pair in [("claude-transcript.attempt-1.jsonl", transcript), ("claude-transcript.jsonl", transcript),
        ("claude.attempt-1.stderr.log", ""), ("session-id.attempt-1.txt", "fixture-session-1"),
        ("sandbox-probe.attempt-1.json", "{\"ok\":true}"), ("model-transport-diagnostic.attempt-1.json", "{\"legacy\":true}"),
        ("workspace-restores.jsonl", ""), ("claude-attempts.jsonl", attempts),
        ("runtime-policy.json", "{\"model\":\"GLM-5.2\",\"modelTimeoutSeconds\":3600,\"sampleAttempts\":1,\"agentAttempts\":1,\"transportRetries\":2,\"providerRetries\":0,\"sdkRetries\":0,\"fallbackEnabled\":false}"),
        ("attempt-evidence.json", "{\"transportAttemptCount\":1,\"sampleAttemptCount\":0,\"selectedBusinessSample\":0,\"selectedTransportAttempt\":0,\"unresolvedTransport\":1,\"attemptLineageHash\":\"${ckbAbcdeAttemptLineageHash(attempts, "")}\",\"workspaceRestoreEvidenceHash\":\"${benchmarkGapSha256("")}\"}")]) {
        File.writeTo(root.join(pair[0]), pair[1].toArray())
    }
    let options = etOptions(); let assets = CkbS4FrozenContextAssets()
    assets.protocol = "One completion"; assets.rules = "Rules"; assets.skill = "Skill"
    assets.knowledge = "{}"; assets.providerCapability = "{}"; assets.publicTask = "Return 中文🙂"
    assets.compositeHash = options.studentContextCompositeHash; assets.combinationAuditHash = options.combinationAuditHash
    @Expect(ckbAbcdeFreezeS4CaseAssets(root.toString(), assets, true), "ok")
    File.writeTo(root.join("completion-context-evidence.json"), ckbAbcdeCompletionContextEvidence(assets).toArray())
    File.writeTo(root.join("prompt.final.md"), renderCkbS4CompletionPrompt(assets).toArray())
    root
}

private class EtProvider <: CkbAbcdeCertificationProviderExecutor {
    public var calls: Int64 = 0
    public var start: Int64 = 0
    public var preflight = "ok"
    public var succeed = true
    public override func resumePreflight(options: CkbAbcdeRunnerOptions, groupRoot: String): String { preflight }
    public override func resume(options: CkbAbcdeRunnerOptions, group: String, groupRoot: String,
        workspace: String, runtimeHome: String, caseSrc: String, startAttempt: Int64): CkbAbcdeCommandResult {
        calls += 1; start = startAttempt
        let result = CkbAbcdeCommandResult(); result.exitCode = if(succeed){0}else{1}
        if (succeed) {
            let root = Path(groupRoot)
            Directory.create(root.join("runtime-home/attempt-2"), recursive: true)
            let transcript = etTranscript("{\"solution_cj\":\"public func answer(): String { \\\"中文🙂\\\" }\"}", success: true)
            let old = String.fromUtf8(File.readFrom(root.join("claude-attempts.jsonl")))
            File.writeTo(root.join("claude-attempts.jsonl"), (old + etRow(root, 2, transcript, "business_sample")).toArray())
            File.writeTo(root.join("claude-transcript.jsonl"), transcript.toArray())
        }
        result
    }
}

@Test
public class CkbEmptyTransportRecoveryTest {
    @TestCase
    public func tr01OnlyTypedZeroSampleConnectionFailureIsEligible(): Unit {
        let root = etFixture("tr01")
        try {
            @Expect(ckbAbcdeEmptyTransportResumeDiagnostic(etOptions(), root.toString(), root.join("case").toString()), "ok")
            @Expect(exists(root.join("empty-transport-resume.json")), false)
        } finally { remove(root, recursive: true) }
        for (message in ["API Error: 401 Unauthorized", "ECONNRESET", "Completed answer"]) {
            let bad = etFixture("tr01-bad", message: message)
            try {
                @Expect(ckbAbcdeEmptyTransportResumeDiagnostic(etOptions(), bad.toString(), bad.join("case").toString()), "empty_transport_resume_not_connection_failure")
            } finally { remove(bad, recursive: true) }
        }
    }

    @TestCase
    public func tr02DriftAndIdentityFailureBlockBeforeProviderAndWrites(): Unit {
        let root = etFixture("tr02"); let provider = EtProvider()
        try {
            provider.preflight = "student_validation_identity_mismatch"
            @Expect(ckbAbcdeResumeEmptyTransport(etOptions(), root.toString(), root.join("case").toString(), executor: provider), provider.preflight)
            @Expect(provider.calls, 0); @Expect(exists(root.join("empty-transport-resume.json")), false)
            File.writeTo(root.join("prompt.final.md"), "changed 中文🙂".toArray())
            @Expect(ckbAbcdeResumeEmptyTransport(etOptions(), root.toString(), root.join("case").toString(), executor: provider), "empty_transport_resume_prompt_mismatch")
            @Expect(provider.calls, 0)
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func tr03ResumeStartsAtTwoAndPreservesOriginalAttemptBytes(): Unit {
        let root = etFixture("tr03"); let provider = EtProvider()
        try {
            let original = File.readFrom(root.join("claude-attempts.jsonl"))
            let transcript = File.readFrom(root.join("claude-transcript.attempt-1.jsonl"))
            @Expect(ckbAbcdeResumeEmptyTransport(etOptions(), root.toString(), root.join("case").toString(), executor: provider), "ok")
            @Expect(provider.calls, 1); @Expect(provider.start, 2)
            @Expect(File.readFrom(root.join("claude-attempts.original.jsonl")) == original, true)
            @Expect(File.readFrom(root.join("claude-transcript.attempt-1.jsonl")) == transcript, true)
            @Expect(ckbAbcdeResumeEmptyTransport(etOptions(), root.toString(), root.join("case").toString(), executor: provider), "empty_transport_resume_already_sampled_or_started")
            @Expect(provider.calls, 1)
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func tr04NoSampleNeverFreezesOrResetsBudget(): Unit {
        let root = etFixture("tr04"); let provider = EtProvider()
        try {
            let exhausted = etOptions(); exhausted.transportRetries = 0
            @Expect(ckbAbcdeResumeEmptyTransport(exhausted, root.toString(), root.join("case").toString(), executor: provider), "empty_transport_resume_policy_mismatch")
            @Expect(provider.calls, 0)
            provider.succeed = false
            @Expect(ckbAbcdeResumeEmptyTransport(etOptions(), root.toString(), root.join("case").toString(), executor: provider), "empty_transport_resume_no_eligible_sample")
            @Expect(exists(root.join("answer-freeze.json")), false)
            @Expect(ckbAbcdeResumeEmptyTransport(etOptions(), root.toString(), root.join("case").toString(), executor: provider), "empty_transport_resume_already_sampled_or_started")
            @Expect(provider.calls, 1)
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func tr05OneBusinessSampleCanBeSelectedFromTransportTwo(): Unit {
        let root = etFixture("tr05")
        try {
            @Expect(ckbAbcdeResumeEmptyTransport(etOptions(), root.toString(), root.join("case").toString(), executor: EtProvider()), "ok")
            let summary = String.fromUtf8(File.readFrom(root.join("attempt-evidence.json")))
            @Expect(summary.contains("\"selectedBusinessSample\":2"), true)
            @Expect(summary.contains("\"selectedTransportAttempt\":2"), true)
            @Expect(summary.contains("\"sampleAttemptCount\":1"), true)
            let recovered = ckbAbcdeReadRecoverableGenerationCase(root.toString())
            @Expect(recovered.diagnostic, "ok")
            @Expect(recovered.ok, true)
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func tr06RecoveryDoesNotTouchOther163FrozenAnswers(): Unit {
        let root = etFixture("tr06")
        try {
            for (index in 0..163) {
                let path = root.join("other-${index}/frozen-completion")
                Directory.create(path, recursive: true)
                File.writeTo(path.join("solution.cj"), "frozen 中文🙂 ${index}".toArray())
            }
            @Expect(ckbAbcdeResumeEmptyTransport(etOptions(), root.toString(), root.join("case").toString(), executor: EtProvider()), "ok")
            for (index in 0..163) {
                @Expect(File.readFrom(root.join("other-${index}/frozen-completion/solution.cj")) == "frozen 中文🙂 ${index}".toArray(), true)
            }
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func tr07ExplicitOptInAndOriginalRecoveryDefaultsRemain(): Unit {
        @Expect(CkbReproVerifyOptions().resumeEmptyTransport, false)
        let invalid = parseCkbReproVerifyOptions(["--resume-empty-transport", "yes"])
        @Expect(invalid.ok, false); @Expect(invalid.diagnostic, "empty_transport_resume_option_invalid")
        let missing = parseCkbReproVerifyOptions(["--mode", "run-certify", "--resume-empty-transport", "true"])
        @Expect(missing.ok, false)
        @Expect(missing.diagnostic, "empty_transport_resume_requires_generation_recovery")
    }

    @TestCase
    public func tr08UnicodeLongSuffixAndMalformedBinaryFailClosed(): Unit {
        let root = etFixture("tr08", message: "API Error: Connection to the API was lost (ECONNRESET) 中文🙂" + String(Array<Rune>(4096, repeat: r'中')))
        try {
            @Expect(ckbAbcdeEmptyTransportResumeDiagnostic(etOptions(), root.toString(), root.join("case").toString()), "ok")
            File.writeTo(root.join("claude-transcript.attempt-1.jsonl"), "{坏🙂".toArray())
            @Expect(ckbAbcdeEmptyTransportResumeDiagnostic(etOptions(), root.toString(), root.join("case").toString()), "empty_transport_resume_not_connection_failure")
            let binary: Array<UInt8> = [0xff, 0x80]
            File.writeTo(root.join("claude-transcript.attempt-1.jsonl"), binary)
            @Expect(ckbAbcdeEmptyTransportResumeDiagnostic(etOptions(), root.toString(), root.join("case").toString()), "empty_transport_resume_artifact_invalid")
        } finally { remove(root, recursive: true) }
    }
}
