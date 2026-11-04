package cangjie_community_knowledge_base_test

import std.collection.*
import std.fs.{Directory, File, Path, remove}
import std.time.DateTime
import std.unittest.testmacro.*

private func oiFailure(observation: String): CkbCompletionFailure {
    let row = CkbCompletionFailure()
    row.runId = "owned-observation-run"
    row.caseId = "CJ-HUMANEVAL-007"
    row.datasetVersion = "owned-dataset"
    row.completionHash = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    row.baseStatus = "failed"; row.plusStatus = "passed"
    row.failureKind = "test_failure"; row.failureObservation = observation
    row.assetLineage = "humaneval_164_derived"
    row
}

@Test public class CkbCompletionObservationIdentityTest {
    @TestCase public func oi01NoncanonicalExceptionDropsFixtureIdentity(): Unit {
        let log = "An exception has occurred:\nException: CangjieEval failure: CJ-HUMANEVAL-777_private_suffix: int value carries non-canonical payload"
        let summary = ckbP5CompilerSummaryFromBytes(log.toArray(), "test_failure")
        @Expect(summary, "test_value:noncanonical_payload")
        @Expect(summary.contains("777"), false)
        @Expect(summary.contains("private_suffix"), false)
    }
    @TestCase public func oi02ProtectedExceptionDetailsUseStableCategories(): Unit {
        @Expect(ckbP5CompilerSummaryFromBytes(
            "OverflowException: mul CJ-HUMANEVAL-777_private_suffix".toArray(), "test_failure"),
            "test_exception:overflow")
        @Expect(ckbP5CompilerSummaryFromBytes(
            "Exception: CJ-HUMANEVAL-777_private_suffix opaque verifier text".toArray(), "unit_failure"),
            "unit_test_failed_without_assertion_detail")
    }
    @TestCase public func oi03RawObservationsRejectTeacherProtectedMarkers(): Unit {
        for (marker in ["CJ-HUMANEVAL-777", "hidden_test", "expectedoutput", "/private/owned",
            "password", "secret", "token", "assertion line"]) {
            @Expect(sealCkbCompletionFailure(oiFailure("Exception: ${marker}")), "protected_failure_observation")
        }
    }
    @TestCase public func oi04UnicodeAndMalformedBytesStayControlled(): Unit {
        let text = "Exception: 普通异常中文🙂"
        @Expect(ckbP5CompilerSummaryFromBytes(text.toArray(), "test_failure"), text)
        let builder = StringBuilder()
        for (_ in 0..3000) { builder.append("界🙂") }
        let longText = "Exception: 中文🙂 " + builder.toString()
        let summary = ckbP5CompilerSummaryFromBytes(longText.toArray(), "test_failure")
        @Expect(summary.contains("中文🙂"), true)
        @Expect(summary.toRuneArray().size <= 1024, true)
        @Expect(ckbP5CompilerSummaryFromBytes([0xffu8, 0xfeu8], "test_failure"), "invalid_response_encoding")
        @Expect(parseCkbCompletionFailure("{malformed中文🙂".toArray())[1], "malformed_json")
        @Expect(parseCkbCompletionFailure([0xffu8, 0u8])[1], "invalid_response_encoding")
    }
    @TestCase public func oi05CompilerAndAssertionCategoriesDoNotLeakLabels(): Unit {
        let compiler = "error: invalid identifier CJ-HUMANEVAL-777_private_suffix\n" +
            "==> /private/owned/src/solution.cj:4:3:\n1 error generated, 1 error printed.\n" +
            "Error: failed to compile package `owned`, return code is 1"
        @Expect(ckbP5CompilerSummaryFromBytes(compiler.toArray(), "compile_error"), "compile_error_without_diagnostic")
        let assertion = "Authorization: Bearer synthetic-value\nException: CJ-HUMANEVAL-777 String mismatch"
        @Expect(ckbP5CompilerSummaryFromBytes(assertion.toArray(), "test_failure"), "test_assertion:string_mismatch")
    }
    @TestCase public func oi06ProtocolIdentityRemainsBoundOutsideObservation(): Unit {
        let summary = ckbP5CompilerSummaryFromBytes(
            "Exception: CJ-HUMANEVAL-777 int value carries non-canonical payload".toArray(), "test_failure")
        let row = oiFailure(summary)
        @Expect(sealCkbCompletionFailure(row), "ok")
        let parsed = parseCkbCompletionFailure(renderCkbCompletionFailure(row).toArray())
        @Expect(parsed[1], "ok")
        @Expect(parsed[0].caseId, "CJ-HUMANEVAL-007")
        @Expect(parsed[0].baseStatus, "failed")
        @Expect(parsed[0].plusStatus, "passed")
        @Expect(parsed[0].failureObservation, "test_value:noncanonical_payload")
        @Expect(parsed[0].evidenceHash, row.evidenceHash)
    }
    @TestCase public func oi07SyntheticArtifactFactoryProducesSafeFailure(): Unit {
        let root = Path("target/owned-observation-identity-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        Directory.create(root, recursive: true)
        try {
            let caseId = "CJ-HUMANEVAL-007"; let runId = "owned-observation-run"
            let answer = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
            let result = "{\"runId\":\"${runId}\",\"caseId\":\"${caseId}\",\"datasetVersion\":\"owned-dataset\",\"failureType\":\"test_failure\"}"
            File.writeTo(root.join("result-evidence.json"), (result + "\n").toArray())
            File.writeTo(root.join("canonical-task-context.json"),
                ("{\"taskId\":\"${caseId}\",\"datasetVersion\":\"owned-dataset\",\"taskText\":\"Owned public contract 中文🙂\"}\n").toArray())
            File.writeTo(root.join("evaluation-outcome.json"),
                (renderCkbCompletionEvaluationOutcome(runId, caseId, "D-ckb-mcp-http", "owned-dataset",
                    answer, "failed", "passed", benchmarkGapSha256(result)) + "\n").toArray())
            for ((suite, sequence, passed) in [("base", 3, false), ("plus", 4, true)]) {
                let metadata = "{\"answerHash\":\"${answer}\",\"sequence\":${sequence},\"passed\":${passed}}\n"
                File.writeTo(root.join("${suite}-test-result.json"), metadata.toArray())
                let log = if (passed) { "tests passed" } else {
                    "Exception: CangjieEval failure: CJ-HUMANEVAL-777_private_suffix: int value carries non-canonical payload"
                }
                File.writeTo(root.join("${suite}-test.log"), log.toArray())
            }
            let built = buildCkbCompletionFailureFromArtifacts(root, caseId, runId)
            @Expect(built[1], "ok")
            @Expect(built[0].failureObservation.contains("test_value:noncanonical_payload"), true)
            @Expect(built[0].failureObservation.contains("CJ-HUMANEVAL-"), false)
            @Expect(built[0].failureObservation.contains("private_suffix"), false)
            @Expect(built[0].caseId, caseId)
            @Expect(parseCkbCompletionFailure(renderCkbCompletionFailure(built[0]).toArray())[1], "ok")
        } finally { remove(root, recursive: true) }
    }
    @TestCase public func oi08CaseInsensitiveMarkersNeverEscapeSummary(): Unit {
        for ((marker, expected) in [
            ("cJ-hUmAnEvAl-777_suffix", "unit_test_failed_without_assertion_detail"),
            ("hidden_test_owned", "test_assertion:assertion"),
            ("expectedoutput_owned", "test_assertion:expected_mismatch"),
            ("secret_owned", "unit_test_failed_without_assertion_detail")]) {
            let summary = ckbP5CompilerSummaryFromBytes(("Exception: ${marker} 中文🙂").toArray(), "test_failure")
            @Expect(summary, expected)
            @Expect(summary.toAsciiLower().contains(marker.toAsciiLower()), false)
            @Expect(summary.contains("owned"), false)
            @Expect(sealCkbCompletionFailure(oiFailure(summary)), "ok")
        }
    }
}
