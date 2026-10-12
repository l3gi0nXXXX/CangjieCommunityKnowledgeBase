package cangjie_community_knowledge_base_test

import std.collection.ArrayList
import std.convert.*
import std.fs.{Directory, File, Path, canonicalize, exists, remove}
import std.time.DateTime
import std.process.launch
import std.unittest.*
import std.unittest.testmacro.*
import stdx.encoding.json.*

@Test
public class CangjieEvalAbcdeRunnerCompletionTest {
    @TestCase
    public func r7CompletedEvaluationPublishesEvidenceBelowScoreTarget(): Unit {
        let options = CkbAbcdeRunnerOptions()
        options.runMode = "certification"
        options.generationProtocol = "completion-only-v1"
        options.evaluateFrozen = true
        @Expect(ckbAbcdeCaseRunExitCode(options, 0, false), 0)
        @Expect(ckbAbcdeCaseRunExitCode(options, 0, true), 0)
        @Expect(ckbAbcdeCaseRunExitCode(options, 1, false), 1)
        @Expect(ckbAbcdeCaseRunExitCode(options, 1, true), 1)
        options.evaluateFrozen = false
        options.generateOnly = true
        @Expect(ckbAbcdeCaseRunExitCode(options, 0, false), 1)
        options.runMode = "development"
        options.generateOnly = false
        options.evaluateFrozen = true
        @Expect(ckbAbcdeCaseRunExitCode(options, 0, false), 1)
        @Expect(ckbAbcdeCaseRunExitCode(options, 0, true), 0)
    }

    // R5-KB-03/04: execute the production shell with a local transport fixture.
    @TestCase
    public func knowledgeShellPreservesCallOutcomeAndBlocksModelOnFailure(): Unit {
        let root = Path("target/r5-knowledge-shell-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        let caseId = "CJ-HUMANEVAL-000"
        Directory.create(root.join("dataset/${caseId}/starter"), recursive: true)
        File.writeTo(root.join("dataset/${caseId}/prompt.md"), "中文😀 task".toArray())
        let options = CkbAbcdeRunnerOptions()
        options.datasetRoot = root.join("dataset").toString()
        options.ckbConfig = root.join("fixture.conf").toString()
        options.ckbHttpBase = "http://fixture.invalid"
        options.runMode = "certification"
        options.generationProtocol = "completion-only-v1"
        let prefix = "curl() { case \"$*\" in *mcp-http-initialize-request.json*) printf 'HTTP/1.1 200 OK\\r\\nmcp-session-id: fixture\\r\\n\\r\\n{}'; return 0;; *mcp-http-initialized-request.json*) return 0;; *mcp-http-tool-call-request.json*) if [ \"$2\" -lt 36 ]; then return 28; fi; printf '{}'; return 0;; *) return 28;; esac; }; "
        try {
            for (total in [1000, 900000]) {
                File.writeTo(Path(options.ckbConfig), "embedding.totalTimeoutMillis=${total}\n".toArray())
                let runRoot = root.join("run-${total}").toString()
                let groupRoot = "${runRoot}/cases/${caseId}/${CkbAbcdeGroups.D}"
                Directory.create(Path(groupRoot), recursive: true)
                // A previous successful attempt must not conceal a later failure.
                File.writeTo(Path("${groupRoot}/mcp-http-tool-call.exit"), "0".toArray())
                let calls = ArrayList<String>()
                let result = ckbAbcdeKnowledgeCaseForTest(options, runRoot, caseId,
                    {script: String, _: String =>
                        calls.add(script)
                        @Expect(script.contains("curl --max-time ${ckbAbcdeKnowledgeRequestTimeoutSeconds(options)} -fsS"), true)
                        ckbAbcdeRunClaudeTimeoutShellForTest(prefix + script,
                            root.join("fixture.stderr").toString(), 10, "")
                    })
                @Expect(calls.size, 1)
                @Expect(result.contains("\"status\":\"failed\""), true)
                @Expect(result.contains("knowledge_request_timeout"), total == 1000)
                let recorded = String.fromUtf8(File.readFrom(Path("${groupRoot}/mcp-http-tool-call.exit")))
                let expectedExit = if (total == 1000) { "28" } else { "0" }
                @Expect("${total}:${recorded}", "${total}:${expectedExit}")
                // Successful transport with malformed JSON-RPC still fails before prompt/model.
                @Expect(exists(Path("${groupRoot}/claude-transcript.jsonl")), false)
                @Expect(exists(Path("${groupRoot}/prompt.md")), false)
            }
        } finally { remove(root, recursive: true) }
    }

    // R5-KB-01: service budget, millisecond rounding and bounded arithmetic.
    @TestCase
    public func knowledgeRequestBudgetMatchesEmbeddingDeadline(): Unit {
        @Expect(ckbAbcdeKnowledgeRequestBudgetSeconds(300000, 2, 0), 930)
        @Expect(ckbAbcdeKnowledgeRequestBudgetSeconds(300000, 2, 40000), 70)
        @Expect(ckbAbcdeKnowledgeRequestBudgetSeconds(1, 0, 0), 31)
        @Expect(ckbAbcdeKnowledgeRequestBudgetSeconds(0, 2, 0), 60)
        @Expect(ckbAbcdeKnowledgeRequestBudgetSeconds(-1, -1, -1), 40)
        @Expect(ckbAbcdeKnowledgeRequestBudgetSeconds(1, 0, 3570000), 3600)
        @Expect(ckbAbcdeKnowledgeRequestBudgetSeconds(1, 0, 3570001), -1)
        @Expect(ckbAbcdeKnowledgeRequestBudgetSeconds(9223372036854775807, 2, 0), -1)
        @Expect(ckbAbcdeKnowledgeRequestBudgetSeconds(10000, 9223372036854775807, 0), -1)
    }

    // R5-KB-02: only isolated config fixtures, including invalid external bytes.
    @TestCase
    public func knowledgeRequestConfigIsScopedAndEncodingSafe(): Unit {
        let root = Path("target/r5-knowledge-中文😀-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        Directory.create(root, recursive: true)
        let config = root.join("fixture.conf")
        let options = CkbAbcdeRunnerOptions()
        options.ckbConfig = config.toString()
        try {
            @Expect(ckbAbcdeKnowledgeRequestTimeoutSeconds(options), 30)
            options.runMode = "certification"
            options.generationProtocol = "completion-only-v1"
            @Expect(ckbAbcdeKnowledgeRequestTimeoutSeconds(options), -1)
            File.writeTo(config, "# 中文😀\nembedding.timeoutMillis=300000\nembedding.retryCount=2\n".toArray())
            @Expect(ckbAbcdeKnowledgeRequestTimeoutSeconds(options), 930)
            options.runMode = "development"
            @Expect(ckbAbcdeKnowledgeRequestTimeoutSeconds(options), 30)
            options.targetedStudent = true
            @Expect(ckbAbcdeKnowledgeRequestTimeoutSeconds(options), 930)
            File.writeTo(config, [UInt8(0xff), UInt8(0xfe)])
            @Expect(ckbAbcdeKnowledgeRequestTimeoutSeconds(options), -1)
        } finally { remove(root, recursive: true) }
    }

    // R5-KB-03: retain the actual tools/call outcome independently of SSE.
    @TestCase
    public func knowledgeTransportExitHasExplicitDiagnostic(): Unit {
        @Expect(ckbAbcdeKnowledgeRequestExitDiagnostic(0), "ok")
        @Expect(ckbAbcdeKnowledgeRequestExitDiagnostic(28), "knowledge_request_timeout")
        for (code in [-1, 4, 7, 22, 124]) {
            @Expect(ckbAbcdeKnowledgeRequestExitDiagnostic(code), "knowledge_transport_failure")
        }
    }

    @TestCase
    public func targetedStudentParsesExplicitFailureSetWithoutChangingCertification():Unit{
        let targeted=parseCkbAbcdeRunnerOptions(["cangjie-eval-abcde","--targeted-student","--run-mode","development","--case-list","CJ-HUMANEVAL-077,116,145,162","--groups","D"])
        @Expect(targeted.targetedStudent,true);@Expect(targeted.caseSelectionValid,true)
        @Expect(targeted.selectedCaseIndexes.size,4);@Expect(targeted.selectedCaseIndexes[0],77)
        @Expect(targeted.selectedCaseIndexes[3],162);@Expect(targeted.caseStart,77);@Expect(targeted.caseEnd,162)
        @Expect(ckbAbcdeSelectedCase(targeted,77),true);@Expect(ckbAbcdeSelectedCase(targeted,78),false)
        @Expect(ckbAbcdeSelectedCase(targeted,116),true);@Expect(ckbAbcdeSelectedCase(targeted,161),false)
        let certification=parseCkbAbcdeRunnerOptions(["cangjie-eval-abcde","--run-mode","certification"])
        @Expect(certification.targetedStudent,false);@Expect(certification.caseStart,0);@Expect(certification.caseEnd,163)
    }

    @TestCase
    public func targetedStudentRequiresExplicitNonScoringSingleCompletionContract():Unit{
        let args=["cangjie-eval-abcde","--targeted-student","--run-mode","development","--case-id","CJ-HUMANEVAL-077","--groups","D","--generation-protocol","completion-only-v1","--samples-per-case","1","--generate-only","--transport-retries","0","--dataset-version","dataset-v1","--candidate-version","candidate-v1","--knowledge-version","knowledge-v1","--model-fingerprint","model-v1","--claude-bin","/usr/bin/true","--config","/usr/bin/true","--certification-run-manifest","/tmp/run-manifest.json","--provider-identity-artifact","/tmp/provider.json"]
        let valid=parseCkbAbcdeRunnerOptions(args);@Expect(ckbAbcdeDevelopmentOptionsDiagnostic(valid),"")
        valid.targetedStudent=false;@Expect(ckbAbcdeDevelopmentOptionsDiagnostic(valid),"targeted_student_opt_in_required")
        valid.targetedStudent=true;valid.generateOnly=false;valid.evaluateFrozen=true;valid.testSuites="base,plus";@Expect(ckbAbcdeDevelopmentOptionsDiagnostic(valid),"")
        @Expect(ckbAbcdeCompletionMode(valid),true)
        let context=CkbAbcdeTaskContext();ckbAbcdeBindTaskContextDatasetVersion(context,"dataset-v1")
        @Expect(context.datasetVersion,"dataset-v1")
        ckbAbcdeBindTaskContextDatasetVersion(context,"dataset-drift")
        @Expect(context.datasetVersion,"dataset-v1")
        valid.testSuites="base";@Expect(ckbAbcdeDevelopmentOptionsDiagnostic(valid),"targeted_student_requires_generate_or_evaluate")
        valid.testSuites="";valid.evaluateFrozen=false;valid.generateOnly=true
        valid.groups.clear();valid.groups.add(CkbAbcdeGroups.C);@Expect(ckbAbcdeDevelopmentOptionsDiagnostic(valid),"targeted_student_requires_group_d")
    }

    @TestCase
    public func targetedStudentRejectsMalformedDuplicateAndUtf8CaseSelection():Unit{
        for(value in ["CJ-HUMANEVAL-中文😀","077,077","164","77,,116"]){
            let options=parseCkbAbcdeRunnerOptions(["cangjie-eval-abcde","--targeted-student","--run-mode","development","--case-list",value,"--groups","D","--generation-protocol","completion-only-v1","--samples-per-case","1","--generate-only","--transport-retries","0","--dataset-version","dataset","--candidate-version","candidate","--knowledge-version","knowledge","--model-fingerprint","model","--claude-bin","/usr/bin/true","--certification-run-manifest","/tmp/manifest","--provider-identity-artifact","/tmp/provider"])
            @Expect(options.caseSelectionValid,false);@Expect(ckbAbcdeDevelopmentOptionsDiagnostic(options),"targeted_student_requires_case_selection")
        }
    }

    @TestCase
    public func targetedStudentIdentityDriftBlocksBeforeProviderExecutor():Unit{
        let options=CkbAbcdeRunnerOptions();options.generationProtocol="completion-only-v1";options.claudeBin="/usr/bin/true";options.providerRuntimeExecutablePath="/usr/bin/false"
        let executor=P3NeverCalledProvider();let result=ckbAbcdeRunClaudeCertification(options,CkbAbcdeGroups.D,"target/missing-targeted-group","target/missing-workspace","target/missing-home","target/missing-case",executor:executor)
        @Expect(result.exitCode,126);@Expect(result.stderr,"student_validation_identity_mismatch");@Expect(executor.calls,0)
    }

    // P3-UT-01
    @TestCase
    public func completionOptionsManifestAndSingleAnswerAreBound(): Unit {
        let options=parseCkbAbcdeRunnerOptions(["cangjie-eval-abcde","--generation-protocol","completion-only-v1","--samples-per-case","1","--generate-only"])
        @Expect(ckbAbcdeCompletionOptionsDiagnostic(options),"ok")
        let h="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        let legacyManifest="{\"generationProtocol\":\"completion-only-v1\",\"samplesPerCase\":1,\"datasetVersion\":\"dataset-v1\",\"knowledgeVersion\":\"knowledge-v1\",\"modelVersion\":\"GLM-5.2\",\"providerIdentityHash\":\"${h}\",\"skillBundleHash\":\"${h}\",\"samplingCapabilityHash\":\"${h}\",\"outputSchemaHash\":\"${h}\"}"
        @Expect(applyCkbAbcdeFrozenRunManifest(options,legacyManifest.toArray()),
            "run_manifest_malformed_json")
        let fixture = ckbPreflightStoreRouteFixture()
        @Expect(fixture.ready, true)
        if (!fixture.ready) { return }
        @Expect(runCkbCertificationPreflightCli(["cangjie-certification-preflight",
            "--control-manifest", fixture.controlPath],
            store: FileKnowledgeStore(fixture.frozenStorePath)), 0)
        let manifestPath = Path(fixture.outputRoot).join("run-manifest.json")
        options.certificationRunManifestPath = manifestPath.toString()
        let manifest = String.fromUtf8(File.readFrom(manifestPath))
        options.claudeBin=JsonValue.fromStr(manifest).asObject().get("providerRuntimeExecutablePath").getOrThrow().asString().getValue()
        @Expect(applyCkbAbcdeFrozenRunManifest(options,manifest.toArray()),"ok")
        let completion=ckbAbcdeExtractSingleCompletion(p3Terminal("package solution\npublic func answer(): Int64 { 42 } // 中文😀").toArray())
        @Expect(completion.ok,true);@Expect(completion.completionCount,1);@Expect(completion.toolCallCount,0)
        @Expect(completion.answerHash.startsWith("sha256:"),true)
    }

    @TestCase
    public func completionTranscriptNeedsNoToolResultAndContextHashesAreBound(): Unit {
        let terminal=p3Terminal("package solution\npublic func answer(): Int64 { 42 } // 中文😀")
        @Expect(ckbAbcdeCompletionViolation(terminal,"none"),"none")
        @Expect(ckbAbcdeCompletionViolation("{\"type\":\"tool_use\"}","none"),"completion_tool_use_forbidden")
        @Expect(ckbAbcdeCompletionViolation(terminal,"model_reference_exposure"),"model_reference_exposure")
        let task="task 中文😀";let pack="knowledge-pack";let skill="student-skill"
        let evidence=ckbAbcdeCompletionContextEvidence(task,pack,skill)
        @Expect(evidence.contains(benchmarkGapSha256(task)),true)
        @Expect(evidence.contains(benchmarkGapSha256(pack)),true)
        @Expect(evidence.contains(benchmarkGapSha256(skill)),true)
        @Expect(evidence!=ckbAbcdeCompletionContextEvidence(task,pack,skill+"-drift"),true)
    }

    @TestCase
    public func functionCompletionPreservesEvaluatorOwnedScaffold(): Unit {
        let starter = "package cangjie_humaneval_077\n\nimport std.collection.*\n\n" +
            "// 中文😀 evaluator-owned comment\n" +
            "public func iscube(a: Int64): Bool {\n    return false\n}\n"
        let completion = "public func iscube(a: Int64): Bool {\n    return a == 0\n}\n"
        let bound = ckbAbcdeBindCompletionToScaffold(starter, completion)
        @Expect(bound.ok, true)
        @Expect(bound.diagnostic, "ok")
        @Expect(bound.solutionCj, "package cangjie_humaneval_077\n\nimport std.collection.*\n\n" +
            "// 中文😀 evaluator-owned comment\n" + completion)
        @Expect(bound.answerHash, benchmarkGapSha256(bound.solutionCj))
    }

    @TestCase
    public func completionScaffoldBoundariesFailClosed(): Unit {
        let completion = "public func answer(): Int64 { 42 }"
        @Expect(ckbAbcdeBindCompletionToScaffold("package p\n", completion).diagnostic,
            "completion_scaffold_function_missing")
        @Expect(ckbAbcdeBindCompletionToScaffold(
            "package p\npublic func one(): Int64 { 1 }\npublic func two(): Int64 { 2 }\n",
            completion).diagnostic, "completion_scaffold_function_ambiguous")
        @Expect(ckbAbcdeBindCompletionToScaffold(
            "package p\npublic func answer(): Int64 { 0 ", completion).diagnostic,
            "completion_scaffold_boundary_invalid")
        @Expect(ckbAbcdeBindCompletionToScaffold(
            "package p\npublic func answer(): Int64 { 0 }\n", "main() {}").diagnostic,
            "completion_boundary_invalid")
        @Expect(ckbAbcdeBindCompletionToScaffold(
            "package p\npublic func answer(): Int64 { 0 }\n",
            "import std.collection.*\npublic func answer(): Int64 { 42 }").diagnostic,
            "completion_boundary_invalid")
        let full = "package p\npublic func answer(): Int64 { 42 }\n"
        let legacy = ckbAbcdeBindCompletionToScaffold("ignored", full)
        @Expect(legacy.ok, true)
        @Expect(legacy.solutionCj, full)
    }

    @TestCase
    public func frozenEvaluationRebindsEveryExternalInputToSealedRun(): Unit {
        let options = CkbAbcdeRunnerOptions()
        options.runsRoot = "/sealed/runs"
        options.runId = "run-中文🙂"
        options.certificationPreflightPath = "/external/preflight.json"
        options.certificationRunManifestPath = "/external/run-manifest.json"
        options.providerIdentityArtifactPath = "/external/provider.json"
        options.frozenCandidateManifestPath = "/external/candidate.json"
        options.manifestPath = "/external/authority.jsonl"
        ckbAbcdeBindFrozenRunInputsForTest(options)
        let root = "/sealed/runs/run-中文🙂"
        @Expect(options.certificationPreflightPath,
            "${root}/preflight.json")
        @Expect(options.certificationRunManifestPath,
            "${root}/run-manifest.json")
        @Expect(options.providerIdentityArtifactPath,
            "${root}/provider-identity.json")
        @Expect(options.frozenCandidateManifestPath,
            "${root}/frozen-candidate-manifest.json")
        @Expect(options.manifestPath, "${root}/authority.jsonl")
    }

    @TestCase
    public func generationPhaseSealRejectsMutationAdditionAndSymlink(): Unit {
        let stamp = "${DateTime.now().toUnixTimeStamp().toMilliseconds()}"
        let root = Path("target/p4-generation-seal-${stamp}")
        Directory.create(root.join("cases/CJ-HUMANEVAL-000/D-ckb-mcp-http"),
            recursive: true)
        let artifact = root.join(
            "cases/CJ-HUMANEVAL-000/D-ckb-mcp-http/生成-🙂.json")
        File.writeTo(artifact, [UInt8(0xff), UInt8(0xfe), UInt8(0x00)])
        let canonicalRoot = canonicalize(root).toString()
        let seal = ckbAbcdeCreateGenerationSealForTest(canonicalRoot)
        @Expect(seal.startsWith("sha256:"), true)
        @Expect(ckbAbcdeVerifyGenerationSealForTest(canonicalRoot, seal), true)
        File.writeTo(artifact, "tampered 中文🙂".toArray())
        @Expect(ckbAbcdeVerifyGenerationSealForTest(canonicalRoot, seal), false)

        let addedRoot = Path("target/p4-generation-added-${stamp}")
        Directory.create(addedRoot, recursive: true)
        File.writeTo(addedRoot.join("one.json"), "{}".toArray())
        let canonicalAdded = canonicalize(addedRoot).toString()
        let addedSeal = ckbAbcdeCreateGenerationSealForTest(canonicalAdded)
        File.writeTo(addedRoot.join("two.json"), "{}".toArray())
        @Expect(ckbAbcdeVerifyGenerationSealForTest(
            canonicalAdded, addedSeal), false)

        let sealLinkRoot = Path("target/p4-generation-seal-link-${stamp}")
        Directory.create(sealLinkRoot, recursive: true)
        File.writeTo(sealLinkRoot.join("artifact.json"), "{}".toArray())
        let canonicalSealLink = canonicalize(sealLinkRoot).toString()
        let sealLinkHash = ckbAbcdeCreateGenerationSealForTest(
            canonicalSealLink)
        remove(sealLinkRoot.join("generation-phase-seal.json"))
        @Expect(launch("/bin/ln", ["-s", "artifact.json",
            sealLinkRoot.join("generation-phase-seal.json").toString()]).wait(), 0)
        @Expect(ckbAbcdeVerifyGenerationSealForTest(
            canonicalSealLink, sealLinkHash), false)

        let linkedRoot = Path("target/p4-generation-link-${stamp}")
        Directory.create(linkedRoot, recursive: true)
        File.writeTo(linkedRoot.join("real.json"), "{}".toArray())
        @Expect(launch("/bin/ln", ["-s", "real.json",
            linkedRoot.join("linked.json").toString()]).wait(), 0)
        @Expect(ckbAbcdeCreateGenerationSealForTest(
            canonicalize(linkedRoot).toString()), "")
        @Expect(runCangjieEvalAbcde(["cangjie-eval-abcde", "--run-mode",
            "certification"]), 1)
        @Expect(exists(root.join("generation-phase-seal.json")), true)
    }

    @TestCase
    public func recoveryFrozenInputsRejectDriftWithoutRequiringOriginalResults(): Unit {
        let stamp = "${DateTime.now().toUnixTimeStamp().toMilliseconds()}"
        let checkpoint = Path("target/r7-recovery-checkpoint-${stamp}")
        let evaluated = Path("target/r7-recovery-evaluated-${stamp}")
        let name = "answer-\u{4e2d}\u{1f642}.cj"
        let bytes = [UInt8(0xff), UInt8(0xfe), UInt8(0x00)]
        for (root in [checkpoint, evaluated]) {
            Directory.create(root, recursive: true)
            File.writeTo(root.join(name), bytes)
            File.writeTo(root.join("results.jsonl"), "frozen".toArray())
        }
        let originalRoot = canonicalize(checkpoint).toString()
        let runRoot = canonicalize(evaluated).toString()
        let seal = ckbAbcdeCreateGenerationSealForTest(originalRoot)
        let sealBytes = File.readFrom(checkpoint.join("generation-phase-seal.json"))
        File.writeTo(evaluated.join("generation-phase-seal.json"), sealBytes)
        @Expect(ckbAbcdeRecoveryFrozenInputsDiagnostic(runRoot, originalRoot, seal), "ok")
        File.writeTo(evaluated.join("results.jsonl"), "evaluated".toArray())
        @Expect(ckbAbcdeRecoveryFrozenInputsDiagnostic(runRoot, originalRoot, seal), "ok")
        File.writeTo(evaluated.join(name), "changed".toArray())
        @Expect(ckbAbcdeRecoveryFrozenInputsDiagnostic(runRoot, originalRoot, seal),
            "recovery_frozen_input_changed")
        remove(evaluated.join(name))
        @Expect(ckbAbcdeRecoveryFrozenInputsDiagnostic(runRoot, originalRoot, seal),
            "recovery_original_missing")
        File.writeTo(evaluated.join(name), bytes)
        @Expect(launch("/bin/ln", ["-s", name, evaluated.join("linked").toString()]).wait(), 0)
        @Expect(ckbAbcdeRecoveryFrozenInputsDiagnostic(runRoot, originalRoot, seal),
            "recovery_entry_invalid")
        remove(evaluated.join("linked"))
        File.writeTo(evaluated.join("generation-phase-seal.json"), "{".toArray())
        @Expect(ckbAbcdeRecoveryFrozenInputsDiagnostic(runRoot, originalRoot, seal),
            "recovery_seal_mismatch")
        File.writeTo(evaluated.join("generation-phase-seal.json"), sealBytes)
        File.writeTo(checkpoint.join(name), "changed".toArray())
        @Expect(ckbAbcdeRecoveryFrozenInputsDiagnostic(runRoot, originalRoot, seal),
            "recovery_checkpoint_invalid")
    }

    // P3-BND-01
    @TestCase
    public func completionBoundariesFailClosedWithoutTruncation(): Unit {
        @Expect(ckbAbcdeExtractSingleCompletion([UInt8(0xff),UInt8(0xfe)]).diagnostic,"invalid_response_encoding")
        @Expect(ckbAbcdeExtractSingleCompletion("{".toArray()).diagnostic,"malformed_json")
        @Expect(ckbAbcdeExtractSingleCompletion(p3TerminalFields("\"solution_cj\":\"ok\",\"extra\":1").toArray()).diagnostic,"completion_schema_invalid")
        @Expect(ckbAbcdeExtractSingleCompletion(p3Terminal("").toArray()).diagnostic,"completion_empty")
        let large=StringBuilder();for(_ in 0..262145){large.append("x")}
        let oversized=p3Terminal(large.toString()).toArray()
        @Expect(ckbAbcdeExtractSingleCompletion(oversized).diagnostic,"solution_too_large")
        let valid=StringBuilder();for(_ in 0..262144){valid.append("x")}
        @Expect(ckbAbcdeExtractSingleCompletion(p3Terminal(valid.toString()).toArray()).ok,true)
        @Expect(ckbAbcdeTranscriptTooLargeForTest(33554432),false)
        @Expect(ckbAbcdeTranscriptTooLargeForTest(33554433),true)
    }

    @TestCase
    public func completionEventArrayRequiresOneFinalTerminal(): Unit {
        let solution = "package solution\npublic func answer(): String { \"中文😀\" }"
        let terminal = p3Terminal(solution)
        let valid = "[{\"type\":\"system\"},{\"type\":\"assistant\"},${terminal}]"
        let completion = ckbAbcdeExtractSingleCompletion(valid.toArray())
        @Expect(completion.ok, true)
        @Expect(completion.solutionCj, solution)
        @Expect(ckbAbcdeExtractSingleCompletion("[${terminal},${terminal}]".toArray()).diagnostic,
            "malformed_json")
        @Expect(ckbAbcdeExtractSingleCompletion("[${terminal},{\"type\":\"system\"}]".toArray()).diagnostic,
            "malformed_json")
        @Expect(ckbAbcdeExtractSingleCompletion("[{\"type\":\"system\"}]".toArray()).diagnostic,
            "malformed_json")
        @Expect(ckbAbcdeExtractSingleCompletion("[1,${terminal}]".toArray()).diagnostic,
            "malformed_json")
    }

    @TestCase
    public func generationFailureWritesCanonicalImmutableTeacherCarrier(): Unit {
        let root=Path("target/p3-generation-failure-carrier-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        Directory.create(root,recursive:true)
        File.writeTo(root.join("claude-transcript.jsonl"),Array<UInt8>())
        File.writeTo(root.join("claude-attempts.jsonl"),
            "{\"attempt\":1,\"exitCode\":124}\n".toArray())
        File.writeTo(root.join("claude.attempt-1.stderr.log"),
            "claude_timeout_after_600s\n".toArray())
        let options=CkbAbcdeRunnerOptions();options.runId="generation-failure-run"
        options.datasetVersion="cangjie-humaneval-164-v1"
        options.generationProtocol="completion-only-v1";options.generateOnly=true
        @Expect(persistCkbGenerationFailureEvidence(root.toString(),options,
            "CJ-HUMANEVAL-124","malformed_json"),"ok")
        let raw=File.readFrom(root.join("completion-failure.json"))
        let parsed=parseCkbCompletionFailure(raw)
        @Expect(parsed[1],"ok");@Expect(parsed[0].failureKind,"timeout")
        @Expect(parsed[0].baseStatus,"infra_error");@Expect(parsed[0].plusStatus,"infra_error")
        @Expect(parsed[0].assetLineage,"humaneval_164_derived")
        @Expect(parsed[0].failureObservation.contains("CJ-HUMANEVAL"),false)
        @Expect(parsed[0].failureObservation.contains("/Users/"),false)
        @Expect(persistCkbGenerationFailureEvidence(root.toString(),options,
            "CJ-HUMANEVAL-124","malformed_json"),"ok")
        File.writeTo(root.join("claude-transcript.jsonl"),"drift 中文🙂".toArray())
        @Expect(persistCkbGenerationFailureEvidence(root.toString(),options,
            "CJ-HUMANEVAL-124","malformed_json"),
            "failure_evidence_frozen")
        @Expect(persistCkbGenerationFailureEvidence(root.toString(),options,
            "CJ-HUMANEVAL-124",""),"generation_failure_evidence_invalid")

        let invalidRoot=Path("${root.toString()}-invalid");Directory.create(invalidRoot,recursive:true)
        File.writeTo(invalidRoot.join("claude-transcript.jsonl"),[UInt8(0xff),UInt8(0xfe)])
        @Expect(persistCkbGenerationFailureEvidence(invalidRoot.toString(),options,
            "CJ-HUMANEVAL-145","invalid_response_encoding"),"ok")
        let invalid=parseCkbCompletionFailure(File.readFrom(
            invalidRoot.join("completion-failure.json")))
        @Expect(invalid[1],"ok");@Expect(invalid[0].failureKind,"protocol_violation")

        let missingRoot=Path("${root.toString()}-missing");Directory.create(missingRoot,recursive:true)
        @Expect(persistCkbGenerationFailureEvidence(missingRoot.toString(),options,
            "CJ-HUMANEVAL-162","completion_read_failed"),"ok")
        let missing=parseCkbCompletionFailure(File.readFrom(
            missingRoot.join("completion-failure.json")))
        @Expect(missing[1],"ok");@Expect(missing[0].failureKind,"infra_error")

        let boundaryRoot=Path("${root.toString()}-boundary")
        Directory.create(boundaryRoot,recursive:true)
        File.writeTo(boundaryRoot.join("claude-transcript.jsonl"),
            "{\"result\":\"import std.collection.*\\npublic func fixture(): Bool { true }\"}\n".toArray())
        @Expect(persistCkbGenerationFailureEvidence(boundaryRoot.toString(),options,
            "CJ-HUMANEVAL-000","completion_boundary_invalid"),"ok")
        let boundary=parseCkbCompletionFailure(File.readFrom(
            boundaryRoot.join("completion-failure.json")))
        @Expect(boundary[1],"ok");@Expect(boundary[0].failureKind,"protocol_violation")
        @Expect(boundary[0].baseStatus,"infra_error");@Expect(boundary[0].plusStatus,"infra_error")
        @Expect(boundary[0].failureObservation.contains("requested target declaration"),true)
        @Expect(boundary[0].failureObservation.contains("CJ-HUMANEVAL"),false)
    }

    // P3-POS-01
    @TestCase
    public func validCompletionFreezesBeforeIndependentEvaluation(): Unit {
        let root="target/p3-completion-${DateTime.now().toUnixTimeStamp().toMilliseconds()}"
        let completion=ckbAbcdeExtractSingleCompletion(p3Terminal("package p3_completion_fixture\nmain() { println(\"ok 中文😀\") }").toArray())
        @Expect(ckbAbcdeFreezeCompletion(root,completion),"ok")
        @Expect(String.fromUtf8(File.readFrom(Path(root).join("solution.cj"))),completion.solutionCj)
        let compileRoot=Path("${root}-compile");Directory.create(compileRoot.join("src"),recursive:true)
        File.writeTo(compileRoot.join("src/main.cj"),completion.solutionCj.toArray())
        File.writeTo(compileRoot.join("cjpm.toml"),"[package]\ncjc-version = \"1.0.0\"\nname = \"p3_completion_fixture\"\nversion = \"0.1.0\"\noutput-type = \"executable\"\n".toArray())
        @Expect(launch("cjpm",["build"],workingDirectory:Some<Path>(compileRoot)).wait(),0)
        @Expect(ckbAbcdeFreezeCompletion(root,completion),"completion_already_frozen")
        let blockedParent=Path("${root}-blocked-parent");File.writeTo(blockedParent,"not-a-directory".toArray())
        let blockedRoot=blockedParent.join("child")
        @Expect(ckbAbcdeFreezeCompletion(blockedRoot.toString(),completion),"completion_freeze_failed")
        @Expect(exists(blockedRoot),false)
    }

    @TestCase
    public func realRunnerEvaluationInterfaceWritesIndependentBasePlusEvidence():Unit{
        let root=Path("target/p3-runner-evaluator-${DateTime.now().toUnixTimeStamp().toMilliseconds()}");let groupRoot=root.join("case");let workspace=groupRoot.join("workspace");Directory.create(workspace.join("src"),recursive:true);let solution="package solution\npublic func answer(): Int64 { 42 } // 中文😀\n";File.writeTo(workspace.join("src/solution.cj"),solution.toArray());let completion=ckbAbcdeExtractSingleCompletion(p3Terminal(solution).toArray());@Expect(ckbAbcdeFreezeCompletion(groupRoot.join("frozen-completion").toString(),completion),"ok");File.writeTo(groupRoot.join("generation-evidence.json"),"{\"answerHash\":\"${completion.answerHash}\",\"completionCount\":1,\"toolCallCount\":0,\"executionFeedbackCount\":0,\"interrupted\":false,\"generatedTokenCount\":1,\"checkpointRecovered\":false}".toArray());File.writeTo(groupRoot.join("answer-freeze.json"),"{\"answerHash\":\"${completion.answerHash}\",\"sequence\":2}".toArray())
        let verifier=P3FakeCompletionVerifier();let evaluated=ckbAbcdeEvaluateFrozenCompletion(groupRoot.toString(),root.join("case-source").toString(),workspace.toString(),completion.answerHash,"base,plus",executor:verifier)
        @Expect(evaluated.basePassed,true);@Expect(evaluated.plusPassed,true);@Expect(verifier.baseCalls,1);@Expect(verifier.plusCalls,1);@Expect(verifier.workspaces.size,2);@Expect(verifier.workspaces[0]!=verifier.workspaces[1],true);@Expect(String.fromUtf8(File.readFrom(workspace.join("src/solution.cj"))),solution)
        for(name in ["frozen-completion/solution.cj","generation-evidence.json","answer-freeze.json","base-test-result.json","plus-test-result.json","base-test-execution.json","plus-test-execution.json"]){@Expect(exists(groupRoot.join(name)),true)}
        let baseResult=String.fromUtf8(File.readFrom(groupRoot.join("base-test-result.json")));let plusResult=String.fromUtf8(File.readFrom(groupRoot.join("plus-test-result.json")))
        @Expect(baseResult.contains("\"schemaVersion\":\"ckb-completion-suite-result-v1\""),true);@Expect(baseResult.contains("\"answerHash\":\"${completion.answerHash}\""),true)
        @Expect(plusResult.contains("\"schemaVersion\":\"ckb-completion-suite-result-v1\""),true);@Expect(plusResult.contains("\"answerHash\":\"${completion.answerHash}\""),true)
        let execution=String.fromUtf8(File.readFrom(groupRoot.join("base-test-execution.json")))
        @Expect(execution.contains("\"schemaVersion\":\"ckb-completion-suite-execution-v1\""),true)
        @Expect(execution.contains("\"timeoutSeconds\":180"),true);@Expect(execution.contains("\"timedOut\":false"),true)
    }

    // P4-POS-01: exercise the production suite executor against the protected
    // Base and Plus assets without invoking a model or a certification run.
    @TestCase
    public func realCase000BaseAndPlusAssetsPassThroughProductionExecutor(): Unit {
        let root = Path("target/p4-real-plus-smoke-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        let groupRoot = root.join("case")
        let workspace = groupRoot.join("workspace")
        let caseSrc = Path("cangjie_eval/cases/Cangjie-HumanEval/CJ-HUMANEVAL-000")
        Directory.create(workspace, recursive: true)
        @Expect(launch("/bin/cp", ["-R", "${caseSrc.join("starter")}/.", workspace.toString()]).wait(), 0)
        let completion = "public func has_close_elements(numbers: ArrayList<Float64>, threshold: Float64): Bool {\n" +
            "    for (i in 0..numbers.size) {\n" +
            "        for (j in (i + 1)..numbers.size) {\n" +
            "            let difference = numbers[i] - numbers[j]\n" +
            "            let distance = if (difference < 0.0) { -difference } else { difference }\n" +
            "            if (distance < threshold) { return true }\n" +
            "        }\n" +
            "    }\n" +
            "    return false\n" +
            "}\n"
        let starter = String.fromUtf8(File.readFrom(workspace.join("src/solution.cj")))
        let bound = ckbAbcdeBindCompletionToScaffold(starter, completion)
        @Expect(bound.ok, true)
        let solution = bound.solutionCj
        File.writeTo(workspace.join("src/solution.cj"), solution.toArray())
        let answerHash = benchmarkGapSha256(solution)
        let evaluated = ckbAbcdeEvaluateFrozenCompletion(groupRoot.toString(), caseSrc.toString(),
            workspace.toString(), answerHash, "base,plus")
        @Expect(evaluated.baseExecuted, true)
        @Expect(evaluated.plusExecuted, true)
        @Expect(evaluated.basePassed, true)
        @Expect(evaluated.plusPassed, true)
        @Expect(String.fromUtf8(File.readFrom(groupRoot.join("base-test-result.json"))).contains("\"passed\":true"), true)
        @Expect(String.fromUtf8(File.readFrom(groupRoot.join("plus-test-result.json"))).contains("\"passed\":true"), true)
    }

    @TestCase
    public func frozenSuiteRunnerTimesOutAndTerminatesItsChildProcess():Unit{
        let root=Path("target/p4-suite-timeout-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        Directory.create(root,recursive:true);let childPath=root.join("child.pid")
        let command="sleep 30 & child=$!; print -r -- $child > child.pid; wait $child"
        let result=ckbAbcdeRunTimedTestShellForTest(command,root.toString(),1,root.toString(),"plus")
        let childPid=Int64.parse(String.fromUtf8(File.readFrom(childPath)).trimAscii())
        @Expect(result.exitCode,124);@Expect(result.timedOut,true);@Expect(result.pidKilled,true)
        @Expect(result.workerPid>0,true);@Expect(result.diagnostic,"worker_cutoff_exceeded")
        @Expect(launch("/bin/kill",["-0","${childPid}"]).wait()!=0,true)
        @Expect(ckbAbcdeFailureTypeForTest(0,result.exitCode,false,"none",result.stderr,true),"timeout")
        let options=CkbAbcdeRunnerOptions();options.runMode="development";options.runId="timeout-run";options.datasetVersion="dataset-v1"
        let triage=ckbAbcdeTriageEvidenceForTest(options,"CJ-HUMANEVAL-027",1,"timeout",false,false,0,124,root.toString())
        @Expect(triage.contains("\"timedOut\":true"),true);@Expect(triage.contains("\"reasoningFailure\":false"),true)
    }

    @TestCase
    public func frozenSuiteRunnerKeepsUtf8AndClassifiesInvalidBytesAsOperational():Unit{
        let root=Path("target/p4-suite-encoding-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        Directory.create(root,recursive:true)
        let utf8=ckbAbcdeRunTimedTestShellForTest("print -r -- '中文😀'",root.toString(),5,root.toString(),"base")
        let invalid=ckbAbcdeRunTimedTestShellForTest("printf '\\xFF'",root.toString(),5,root.toString(),"plus")
        @Expect(utf8.exitCode,0);@Expect(utf8.stdout.trimAscii(),"中文😀");@Expect(utf8.encodingFailure,false)
        @Expect(invalid.exitCode,125);@Expect(invalid.encodingFailure,true)
        @Expect(invalid.diagnostic,"test_output_invalid_encoding")
        @Expect(invalid.stderr.contains("operational_encoding_failure"),true)
        @Expect(ckbAbcdeFailureTypeForTest(0,invalid.exitCode,false,"none",invalid.stderr,true),"runner_failure")
        let options=CkbAbcdeRunnerOptions();options.runMode="development";options.runId="encoding-run";options.datasetVersion="dataset-v1"
        let triage=ckbAbcdeTriageEvidenceForTest(options,"CJ-HUMANEVAL-027",1,"runner_failure",false,false,0,125,root.toString())
        @Expect(triage.contains("\"runnerFailure\":true"),true);@Expect(triage.contains("\"reasoningFailure\":false"),true)
    }

    // RO-UT-01: oversized stdout is bounded without replacing the process result.
    @TestCase
    public func roUt01OversizedStdoutPreservesSuccessfulExit():Unit{
        let root=Path("target/ro-stdout-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        Directory.create(root,recursive:true);let payload=root.join("payload.txt")
        let text=StringBuilder();text.append("Authorization: Bearer secret-value\n")
        for(_ in 0..1048600){text.append("x")};File.writeTo(payload,text.toString().toArray())
        let result=ckbAbcdeRunTimedTestShellForTest("cat payload.txt",root.toString(),5,root.toString(),"base")
        @Expect(result.exitCode,0);@Expect(result.outputTruncated,true)
        @Expect(result.diagnostic,"test_stdout_truncated");@Expect(result.stdout.size<=1048576,true)
        @Expect(result.stdout.contains("secret-value"),false)
        @Expect(ckbAbcdeTestRunnerFailureForTest(result),false)
    }

    // RO-UT-02: oversized stderr retains a business/test exit code and bounded evidence.
    @TestCase
    public func roUt02OversizedStderrPreservesFailureExit():Unit{
        let root=Path("target/ro-stderr-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        Directory.create(root,recursive:true);let text=StringBuilder()
        for(_ in 0..1048600){text.append("e")};File.writeTo(root.join("payload.txt"),text.toString().toArray())
        let result=ckbAbcdeRunTimedTestShellForTest("cat payload.txt >&2; exit 7",root.toString(),5,root.toString(),"plus")
        @Expect(result.exitCode,7);@Expect(result.outputTruncated,true)
        @Expect(result.diagnostic,"test_stderr_truncated");@Expect(result.stderr.size<=1048576,true)
        @Expect(ckbAbcdeTestRunnerFailureForTest(result),false)
    }

    // RO-POS-01: ordinary output keeps the historical byte-for-byte behavior.
    @TestCase
    public func roPos01ShortOutputBehaviorIsUnchanged():Unit{
        let root=Path("target/ro-short-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        Directory.create(root,recursive:true)
        let result=ckbAbcdeRunTimedTestShellForTest("print -r -- 'short-中文😀'; print -u2 -r -- 'stderr-ok'",root.toString(),5,root.toString(),"base")
        @Expect(result.exitCode,0);@Expect(result.stdout,"short-中文😀\n");@Expect(result.stderr,"stderr-ok\n")
        @Expect(result.outputTruncated,false);@Expect(result.outputFailureDetected,false)
        @Expect(result.diagnostic,"worker_completed")
    }

    // RO-NEG-01: output volume alone must never manufacture infra exit 125.
    @TestCase
    public func roNeg01OversizeDoesNotManufactureRunnerFailure():Unit{
        let root=Path("target/ro-no-infra-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        Directory.create(root,recursive:true);let text=StringBuilder()
        for(_ in 0..1048600){text.append("x")};File.writeTo(root.join("payload.txt"),text.toString().toArray())
        let result=ckbAbcdeRunTimedTestShellForTest("cat payload.txt; exit 23",root.toString(),5,root.toString(),"plus")
        @Expect(result.exitCode,23);@Expect(result.exitCode==125,false)
        @Expect(result.outputTruncated,true);@Expect(result.encodingFailure,false)
        @Expect(ckbAbcdeTestRunnerFailureForTest(result),false)
    }

    // RO-BND-01: 1 MiB is accepted exactly; Unicode and invalid bytes remain explicit.
    @TestCase
    public func roBnd01OutputBoundaryUtf8AndFailureScanAreExact():Unit{
        let root=Path("target/ro-boundary-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        Directory.create(root,recursive:true);let exact=StringBuilder()
        for(_ in 0..1048576){exact.append("x")};let exactPath=root.join("exact.txt")
        File.writeTo(exactPath,exact.toString().toArray());let accepted=ckbAbcdeReadBoundedTestOutputForTest(exactPath.toString(),1048576)
        @Expect(accepted.ok,true);@Expect(accepted.truncated,false);@Expect(accepted.text.size,1048576)

        let unicode=StringBuilder();for(_ in 0..150000){unicode.append("中文😀")};unicode.append("FAILED")
        let unicodePath=root.join("unicode.txt");File.writeTo(unicodePath,unicode.toString().toArray())
        let bounded=ckbAbcdeReadBoundedTestOutputForTest(unicodePath.toString(),1048576)
        @Expect(bounded.ok,true);@Expect(bounded.truncated,true);@Expect(bounded.text.size<=1048576,true)
        @Expect(bounded.text.contains("中文😀"),true);@Expect(bounded.failureDetected,true)
        let tiny=ckbAbcdeReadBoundedTestOutputForTest(unicodePath.toString(),8)
        @Expect(tiny.ok,true);@Expect(tiny.truncated,true);@Expect(tiny.text.size<=8,true)

        let invalidPath=root.join("invalid.bin");File.writeTo(invalidPath,[0xff,0xfe,0x80])
        let invalid=ckbAbcdeReadBoundedTestOutputForTest(invalidPath.toString(),1048576)
        @Expect(invalid.ok,false);@Expect(invalid.diagnostic,"invalid_response_encoding")
    }

    // P3-NEG-01
    @TestCase
    public func toolFallbackAndMultipleTerminalFormsAreRejected(): Unit {
        for(raw in ["{\"type\":\"assistant\",\"tool_use\":\"Bash\"}",p3Terminal("x")+"\n"+p3Terminal("y")]){
            @Expect(ckbAbcdeExtractSingleCompletion(raw.toArray()).ok,false)
        }
        let command=ckbAbcdeCertificationClaudeCommand("case","home","profile","claude","GLM-5.2","transcript","stderr")
        let probe=ckbAbcdeRunCompletionCapabilityProbe(command,glm52TextTerminal("public func answer(): Int64 { 42 }").toArray(),"provider_default_not_client_exposed")
        @Expect(probe.ok,true);@Expect(command.contains("--tools ''"),true);@Expect(command.contains("--max-turns 1"),true)
        @Expect(command.contains("--output-format stream-json"),true);@Expect(command.contains("--json-schema"),false)
        @Expect(command.contains("output-schema.json"),false)
        @Expect(command.contains("ANTHROPIC_AUTH_TOKEN=\"$GLM_API_KEY\""),true)
        @Expect(command.contains("ANTHROPIC_BASE_URL=\"$GLM_BASE_URL\""),true)
        @Expect(command.contains("ANTHROPIC_MODEL='GLM-5.2'"),true)
        // R5-FB-01: a partial stream must not silently start another answer.
        @Expect(command.contains("CLAUDE_CODE_DISABLE_NONSTREAMING_FALLBACK=1"),true)
        @Expect(command.contains("ANTHROPIC_MAX_RETRIES=0"),true)
        @Expect(command.contains("CLAUDE_CODE_MAX_RETRIES=0"),true)
        @Expect(command.contains("secret-token"),false)
        @Expect(ckbAbcdeExtractSingleCompletion(p3Terminal("// bash SKILL.md mcp__ are harmless source text\nmain() {}").toArray()).ok,true)
        @Expect(ckbAbcdeExtractSingleCompletion(p3Terminal("// ```cangjie is documentation text\nmain() {}").toArray()).ok,true)
        @Expect(ckbAbcdeExtractSingleCompletion(p3Terminal("// JSON key name: \"solution_cj\"\nmain() {}").toArray()).ok,true)
        let assessed=ckbAbcdeAssessSample(p3Terminal("main() {}"),"GLM-5.2")
        @Expect(assessed.completeResult,true);@Expect(assessed.identityMatched,true);@Expect(assessed.toolEventCount,0)
        @Expect(command.toAsciiLower().contains("authorization"),false)
    }

    // TC-TEXT-POS-01 / TC-TEXT-BND-01
    @TestCase
    public func terminalTextCompletionAcceptsOneCanonicalUnicodePayload(): Unit {
        let solution="public func answer(): String { \"中文😀\\n\" }"
        let transcript=glm52TextTerminal(solution)
        let completion=ckbAbcdeExtractSingleCompletion(transcript.toArray())
        @Expect(completion.ok,true);@Expect(completion.solutionCj,solution)
        @Expect(completion.completionCount,1);@Expect(completion.toolCallCount,0)
        @Expect(completion.answerHash,benchmarkGapSha256(solution))
        let assessment=ckbAbcdeAssessSample(transcript,"GLM-5.2")
        @Expect(assessment.completeResult,true);@Expect(assessment.identityMatched,true)
        @Expect(assessment.terminalResultCount,1);@Expect(assessment.toolEventCount,0)
        @Expect(ckbAbcdeExtractSingleCompletion(transcript.replace("{\\\"solution_cj\\\":\\\"", "{ \\\"solution_cj\\\":\\\"").toArray()).ok,true)
        @Expect(ckbAbcdeExtractSingleCompletion(transcript.replace("\\\"solution_cj\\\":\\\"", "\\\"solution_cj\\\": \\\"").toArray()).ok,true)
    }

    // R13-ID-01 through R13-ID-04: canonical spelling must not weaken identity gates.
    @TestCase
    public func canonicalAssistantModelPreservesCompletionIdentityBoundaries(): Unit {
        let solution="public func answer(): String { \"中文😀\" }"
        for (model in ["GLM-5.2", "glm-5.2", "openai/glm-5.2"]) {
            let completion=ckbAbcdeExtractSingleCompletion(
                glm52TextTerminalWithModel(solution,model).toArray())
            @Expect(completion.ok,true)
            @Expect(completion.solutionCj,solution)
            @Expect(completion.answerHash,benchmarkGapSha256(solution))
            @Expect(completion.completionCount,1)
            @Expect(completion.toolCallCount,0)
        }
        for (model in ["", "Glm-5.2", "GLM-5.2 ", " GLM-5.2",
            "GLM-5.2-preview", "anthropic/GLM-5.2", "OpenAI/GLM-5.2", "other-model"]) {
            @Expect(ckbAbcdeExtractSingleCompletion(
                glm52TextTerminalWithModel(solution,model).toArray()).diagnostic,
                "completion_observed_model_mismatch")
        }
        let canonical=glm52TextTerminalWithModel(solution,"GLM-5.2")
        // R5-FB-02: preserve rejection of a partial answer followed by a replacement.
        let partialPayload="{\"solution_cj\":\"截断😀"
        let partial="{\"type\":\"assistant\",\"message\":{\"model\":\"GLM-5.2\",\"content\":[{\"type\":\"text\",\"text\":\"${ckbAbcdeJsonEscape(partialPayload)}\"}]}}\n"
        @Expect(ckbAbcdeExtractSingleCompletion((partial+canonical).toArray()).ok,false)
        let thinking="{\"type\":\"assistant\",\"message\":{\"model\":\"GLM-5.2\",\"content\":[{\"type\":\"thinking\",\"thinking\":\"检查😀\"}]}}\n"
        @Expect(ckbAbcdeExtractSingleCompletion((thinking+canonical).toArray()).ok,true)
        let duplicate=canonical.split("\n")[1]+"\n"+canonical
        @Expect(ckbAbcdeExtractSingleCompletion(duplicate.toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(canonical.replace(
            "\"subtype\":\"init\",\"model\":\"GLM-5.2\"",
            "\"subtype\":\"init\",\"model\":\"other-model\"").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(canonical.replace(
            "\"modelUsage\":{\"GLM-5.2\":{}", "\"modelUsage\":{\"other-model\":{}").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(glm52TextTerminalPairWithModel(
            solution,solution+" // changed","GLM-5.2").toArray()).diagnostic,"completion_schema_invalid")
        @Expect(ckbAbcdeExtractSingleCompletion((canonical+"\n{broken").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion([UInt8(0xff)]).diagnostic,"invalid_response_encoding")
    }

    // TC-TEXT-NEG-01 / TC-TEXT-HIST-01
    @TestCase
    public func terminalTextCompletionRejectsSchemaDriftToolsModelsAndR41Failure(): Unit {
        let solution="public func answer(): Int64 { 42 }"
        let canonical=glm52TextTerminal(solution)
        @Expect(ckbAbcdeExtractSingleCompletion(canonical.replace("}\\\"}", ",\\\"extra\\\":1}\\\"}").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(canonical.replace("}\\\"}", ",\\\"solution_cj\\\":\\\"duplicate\\\"}\\\"}").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(glm52TextTerminalPair(solution,"public func answer(): Int64 { 43 }").toArray()).diagnostic,
            "completion_schema_invalid")
        @Expect(ckbAbcdeExtractSingleCompletion(canonical.replace("GLM-5.2","other-model").toArray()).diagnostic,
            "completion_observed_model_mismatch")
        @Expect(ckbAbcdeExtractSingleCompletion(canonical.replace("glm-5.2","other-model").toArray()).diagnostic,
            "completion_observed_model_mismatch")
        @Expect(ckbAbcdeExtractSingleCompletion(glm52TextTerminalWithModel(solution,"openai/glm-5.2").toArray()).ok,true)
        @Expect(ckbAbcdeExtractSingleCompletion(glm52TextTerminalWithModel(solution,"anthropic/glm-5.2").toArray()).diagnostic,
            "completion_observed_model_mismatch")
        @Expect(ckbAbcdeExtractSingleCompletion(glm52TextTerminalWithModel(solution,"openai/glm-5.2-preview").toArray()).diagnostic,
            "completion_observed_model_mismatch")
        @Expect(ckbAbcdeExtractSingleCompletion(glm52TextTerminalWithModel(solution,"OpenAI/GLM-5.2").toArray()).diagnostic,
            "completion_observed_model_mismatch")
        @Expect(ckbAbcdeExtractSingleCompletion(glm52TextTerminalWithModel(solution,"").toArray()).diagnostic,
            "completion_observed_model_mismatch")
        let tool=canonical.replace("\n{\"type\":\"result\"", "\n"+tcNativeToolUse(solution,"forbidden")+"\n{\"type\":\"result\"")
        @Expect(ckbAbcdeExtractSingleCompletion(tool.toArray()).diagnostic,"completion_tool_use_forbidden")
        @Expect(ckbAbcdeExtractSingleCompletion(glm52TextTerminal("").toArray()).diagnostic,"completion_empty")
        let r41="{\"type\":\"system\",\"subtype\":\"init\",\"model\":\"GLM-5.2\"}\n"+
            tcNativeToolUse("truncated","r41")+"\n{\"type\":\"result\",\"subtype\":\"error_during_execution\",\"is_error\":true,\"modelUsage\":{\"GLM-5.2\":{}}}"
        @Expect(ckbAbcdeExtractSingleCompletion(r41.toArray()).diagnostic,"completion_unsuccessful_result")
    }

    // TC-UT-01 / TC-BND-01
    @TestCase
    public func structuredCompletionAcceptsCanonicalTerminalAndAcknowledgedNativeCarrier(): Unit {
        let solution="public func answer(): String { \"中文😀\" }"
        let terminal=ckbAbcdeExtractSingleCompletion(p3Terminal(solution).toArray())
        @Expect(terminal.ok,true);@Expect(terminal.solutionCj,solution);@Expect(terminal.toolCallCount,0)
        let native=tcNativeStructuredCompletion(solution)
        let recovered=ckbAbcdeExtractSingleCompletion(native.toArray())
        @Expect(recovered.ok,true);@Expect(recovered.solutionCj,solution)
        @Expect(recovered.completionCount,1);@Expect(recovered.toolCallCount,0)
        let fullStream=ckbAbcdeExtractSingleCompletion((native+"\n"+p3Terminal(solution)).toArray())
        @Expect(fullStream.ok,true);@Expect(fullStream.solutionCj,solution)
        let wrapped=ckbAbcdeExtractSingleCompletion(tcWrappedNativeStructuredCompletion(solution).toArray())
        @Expect(wrapped.ok,true);@Expect(wrapped.solutionCj,solution)
        @Expect(wrapped.completionCount,1);@Expect(wrapped.toolCallCount,0)
        let assessment=ckbAbcdeAssessSample(native,"GLM-5.2")
        @Expect(assessment.completeResult,true);@Expect(assessment.identityMatched,true)
        @Expect(assessment.sampleAttempt,1);@Expect(assessment.terminalResultCount,1)
    }

    // TC-NEG-01
    @TestCase
    public func structuredCompletionFallbackRejectsForgeryMultiplicityModelSchemaAndEncoding(): Unit {
        let solution="public func answer(): Int64 { 42 }"
        let native=tcNativeStructuredCompletion(solution)
        @Expect(ckbAbcdeExtractSingleCompletion(native.replace("GLM-5.2","other-model").toArray()).diagnostic,
            "completion_observed_model_mismatch")
        @Expect(ckbAbcdeExtractSingleCompletion(native.replace("Structured output provided successfully","forged").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(native.replace("\"content\":\"Structured output provided successfully\"",
            "\"content\":\"Structured output provided successfully\",\"is_error\":true").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(native.replace("\"solution_cj\":", "\"extra\":1,\"solution_cj\":").toArray()).diagnostic,
            "completion_schema_invalid")
        let duplicate=native.replace("\n{\"type\":\"user\"", "\n"+tcNativeToolUse(solution,"native-2")+"\n{\"type\":\"user\"")
        @Expect(ckbAbcdeExtractSingleCompletion(duplicate.toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(native.replace("StructuredOutput","Bash").toArray()).diagnostic,
            "completion_tool_use_forbidden")
        @Expect(ckbAbcdeExtractSingleCompletion((native+"\n"+p3Terminal(solution+" // drift")).toArray()).diagnostic,
            "completion_schema_invalid")
        let wrapped=tcWrappedNativeStructuredCompletion(solution)
        @Expect(ckbAbcdeExtractSingleCompletion(wrapped.replace("\\\"arguments\\\":", "\\\"extra\\\":1,\\\"arguments\\\":").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(wrapped.replace("\\\"solution_cj\\\":", "\\\"extra\\\":1,\\\"solution_cj\\\":").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(wrapped.replace("\"input\":{}", "\"input\":{\"solution_cj\":\"forged\"}").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(wrapped.replace("No such tool available", "forged tool failure").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(wrapped.replace("\"is_error\":true", "\"is_error\":false").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(wrapped.replace("error_max_turns", "error_during_execution").toArray()).ok,false)
        @Expect(ckbAbcdeExtractSingleCompletion(wrapped.replace("\"GLM-5.2\":{}", "\"other-model\":{}").toArray()).diagnostic,
            "completion_observed_model_mismatch")
        @Expect(ckbAbcdeExtractSingleCompletion("{malformed".toArray()).diagnostic,"malformed_json")
        @Expect(ckbAbcdeExtractSingleCompletion([UInt8(0xff),UInt8(0xfe)]).diagnostic,"invalid_response_encoding")
    }

    // TC-POS-01 / TC-HIST-01
    @TestCase
    public func nativeStructuredFakeExecutorFreezesOnceAndPreservesSampleRetryContract(): Unit {
        let root=Path("target/tc-native-freeze-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        let solution="package tc_native\npublic func answer(): Int64 { 42 }\n"
        let provider=TcNativeStructuredProvider(tcNativeStructuredCompletion(solution))
        let generated=provider.execute(CkbAbcdeRunnerOptions(),CkbAbcdeGroups.D,root.toString(),"","","" )
        @Expect(generated.exitCode,0);@Expect(provider.calls,1)
        let completion=ckbAbcdeExtractSingleCompletion(generated.stdout.toArray())
        @Expect(completion.ok,true);@Expect(ckbAbcdeFreezeCompletion(root.toString(),completion),"ok")
        @Expect(String.fromUtf8(File.readFrom(root.join("solution.cj"))),solution)
        let assessment=ckbAbcdeAssessSample(generated.stdout,"GLM-5.2")
        @Expect(ckbAbcdeTransportClassification(0,assessment,""),"business_sample")
        @Expect(ckbAbcdeShouldRetryTransport(0,assessment),false)
        @Expect(assessment.sampleAttempt,1)
    }

    // R6-C1-NEG: identity/path drift is rejected before the provider executor.
    @TestCase
    public func studentValidationDriftMakesProviderCallCountZero(): Unit {
        let root=Path("../target/r6-provider-path-drift-${DateTime.now().toUnixTimeStamp().toMilliseconds()}");Directory.create(root,recursive:true);let runtimeA=root.join("runtime-a");let runtimeB=root.join("runtime-b");File.writeTo(runtimeA,"runtime-a".toArray());File.writeTo(runtimeB,"runtime-b".toArray())
        let options=CkbAbcdeRunnerOptions();options.runMode="certification";options.generationProtocol="completion-only-v1"
        options.claudeBin=canonicalize(runtimeA).toString();options.providerIdentityArtifactPath="/missing/provider.json";options.providerRuntimeExecutablePath=canonicalize(runtimeB).toString()
        options.completionControlPath="/missing/control.json";options.providerPromptCapabilityPath="/missing/capability.json"
        let executor=R6CountingProviderExecutor();let result=ckbAbcdeRunClaudeCertification(options,CkbAbcdeGroups.D,
            "/missing/group","/missing/workspace","/missing/home","/missing/case",executor:executor)
        @Expect(result.exitCode,126);@Expect(result.stderr,"student_validation_identity_mismatch");@Expect(executor.calls,0)
    }
}

private class P3NeverCalledProvider <: CkbAbcdeCertificationProviderExecutor {
    public var calls:Int64=0
    public override func execute(options:CkbAbcdeRunnerOptions,group:String,groupRoot:String,workspace:String,runtimeHome:String,caseSrc:String):CkbAbcdeCommandResult{calls+=1;CkbAbcdeCommandResult()}
}

private class R6CountingProviderExecutor <: CkbAbcdeCertificationProviderExecutor {
    public var calls:Int64=0
    public override func execute(options:CkbAbcdeRunnerOptions,group:String,groupRoot:String,workspace:String,
        runtimeHome:String,caseSrc:String):CkbAbcdeCommandResult{calls+=1;CkbAbcdeCommandResult()}
}

private class P3FakeCompletionVerifier <: CkbAbcdeCompletionSuiteExecutor {
    public var baseCalls:Int64=0
    public var plusCalls:Int64=0
    public var workspaces:ArrayList<String>=ArrayList<String>()
    public override func execute(suite:String,caseSrc:String,workspace:String):CkbAbcdeCommandResult{workspaces.add(workspace);if(suite=="base"){baseCalls+=1}else if(suite=="plus"){plusCalls+=1};let result=CkbAbcdeCommandResult();result.exitCode=0;result.stdout="PASS ${suite} 中文😀";result}
}

private class TcNativeStructuredProvider <: CkbAbcdeCertificationProviderExecutor {
    public var calls:Int64=0
    let transcript:String
    public init(transcript:String){this.transcript=transcript}
    public override func execute(options:CkbAbcdeRunnerOptions,group:String,groupRoot:String,workspace:String,
        runtimeHome:String,caseSrc:String):CkbAbcdeCommandResult{
        calls+=1;let result=CkbAbcdeCommandResult();result.exitCode=0;result.stdout=transcript;result
    }
}

private func p3Terminal(solution:String):String{p3TerminalFields("\"solution_cj\":\"${ckbAbcdeJsonEscape(solution)}\"")}
private func p3TerminalFields(fields:String):String{"{\"type\":\"result\",\"subtype\":\"success\",\"is_error\":false,\"modelUsage\":{\"GLM-5.2\":{}},\"structured_output\":{${fields}}}"}
private func glm52TextTerminal(solution:String):String{
    glm52TextTerminalWithModel(solution,"glm-5.2")
}
private func glm52TextTerminalWithModel(solution:String,assistantModel:String):String{
    glm52TextTerminalPairWithModel(solution,solution,assistantModel)
}
private func glm52TextTerminalPair(textSolution:String,resultSolution:String):String{
    glm52TextTerminalPairWithModel(textSolution,resultSolution,"glm-5.2")
}
private func glm52TextTerminalPairWithModel(textSolution:String,resultSolution:String,assistantModel:String):String{
    let textPayload="{\"solution_cj\":\"${ckbAbcdeJsonEscape(textSolution)}\"}"
    let resultPayload="{\"solution_cj\":\"${ckbAbcdeJsonEscape(resultSolution)}\"}"
    "{\"type\":\"system\",\"subtype\":\"init\",\"model\":\"GLM-5.2\"}\n"+
        "{\"type\":\"assistant\",\"message\":{\"role\":\"assistant\",\"model\":\"${ckbAbcdeJsonEscape(assistantModel)}\",\"content\":[{\"type\":\"text\",\"text\":\"${ckbAbcdeJsonEscape(textPayload)}\"}]}}\n"+
        "{\"type\":\"result\",\"subtype\":\"success\",\"is_error\":false,\"modelUsage\":{\"GLM-5.2\":{}},\"result\":\"${ckbAbcdeJsonEscape(resultPayload)}\"}"
}
private func tcNativeToolUse(solution:String,id:String):String{"{\"type\":\"assistant\",\"message\":{\"role\":\"assistant\",\"model\":\"glm-5.2\",\"content\":[{\"type\":\"tool_use\",\"name\":\"StructuredOutput\",\"id\":\"${id}\",\"input\":{\"solution_cj\":\"${ckbAbcdeJsonEscape(solution)}\"}}]}}"}
private func tcNativeStructuredCompletion(solution:String):String{"{\"type\":\"system\",\"subtype\":\"init\",\"model\":\"GLM-5.2\"}\n"+tcNativeToolUse(solution,"native-1")+"\n{\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":[{\"type\":\"tool_result\",\"tool_use_id\":\"native-1\",\"content\":\"Structured output provided successfully\"}]}}"}
private func tcWrappedNativeStructuredCompletion(solution:String):String{
    let rawName="{\"name\": \"StructuredOutput\", \"arguments\": {\"solution_cj\": \"${ckbAbcdeJsonEscape(solution)}\"}}"
    let failure="<tool_use_error>Error: No such tool available: ${rawName}</tool_use_error>"
    "{\"type\":\"system\",\"subtype\":\"init\",\"model\":\"GLM-5.2\"}\n"+
        "{\"type\":\"assistant\",\"message\":{\"role\":\"assistant\",\"model\":\"glm-5.2\",\"content\":[{\"type\":\"tool_use\",\"id\":\"wrapped-1\",\"name\":\"${ckbAbcdeJsonEscape(rawName)}\",\"input\":{}}]}}\n"+
        "{\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":[{\"type\":\"tool_result\",\"content\":\"${ckbAbcdeJsonEscape(failure)}\",\"is_error\":true,\"tool_use_id\":\"wrapped-1\"}]}}\n"+
        "{\"type\":\"result\",\"subtype\":\"error_max_turns\",\"is_error\":true,\"modelUsage\":{\"GLM-5.2\":{}}}"
}
