package cangjie_community_knowledge_base_test

import std.fs.{Directory, File, Path, canonicalize, exists}
import std.time.DateTime
import std.unittest.*
import std.unittest.testmacro.*
import stdx.encoding.json.JsonValue

@Test
public class CkbCertificationEvidenceWriterTest {
    @TestCase
    public func freezesCanonicalP6EvidenceWithoutProviderCalls(): Unit {
        let fixture = cewFixture("positive-中文-😀", 164)
        let result = runCkbCertificationEvidenceFreezeCli(cewArgs(fixture))
        @Expect(result.ok, true)
        @Expect(result.exitCode, 0)
        @Expect(result.output.contains("\"providerCalls\":0"), true)
        @Expect(exists(Path(fixture[3]).join("knowledge-gate.json")), true)
        @Expect(exists(Path(fixture[3]).join("release-gate.json")), true)
        @Expect(exists(Path(fixture[3]).join("filesystem-probe.json")), true)
        let probe = JsonValue.fromStr(String.fromUtf8(
            File.readFrom(Path(fixture[3]).join("filesystem-probe.json")))).asObject()
        @Expect(probe.get("workspaceCanonical").getOrThrow().asString().getValue(), fixture[1])
        @Expect(probe.get("runtimeHomeCanonical").getOrThrow().asString().getValue(), fixture[2])
    }

    @TestCase
    public func rejectsIncompleteClosureAndDoesNotPublish(): Unit {
        let fixture = cewFixture("negative", 163)
        let result = runCkbCertificationEvidenceFreezeCli(cewArgs(fixture))
        @Expect(result.ok, false)
        @Expect(result.diagnostic, "certification_evidence_development_closure_invalid")
        @Expect(exists(Path(fixture[3])), false)
    }

    @TestCase
    public func rejectsExistingOutputAndDuplicateArgument(): Unit {
        let fixture = cewFixture("boundary", 164)
        Directory.create(Path(fixture[3]), recursive: false)
        let existing = runCkbCertificationEvidenceFreezeCli(cewArgs(fixture))
        @Expect(existing.diagnostic, "certification_evidence_output_root_invalid")
        let duplicate = parseCkbCertificationEvidenceFreezeOptions(
            ["cangjie-certification-evidence-freeze", "--development-closure", fixture[0],
                "--workspace-root", fixture[1], "--runtime-home-root", fixture[2],
                "--knowledge-version", "first", "--knowledge-version", "second"])
        @Expect(duplicate.diagnostic, "duplicate_argument:--knowledge-version")
    }

    @TestCase
    public func emittedGatesRemainCompatibleWithP6Contract(): Unit {
        let fixture = cewFixture("history", 164)
        let result = runCkbCertificationEvidenceFreezeCli(cewArgs(fixture))
        @Expect(result.ok, true)
        for (name in ["knowledge-gate.json", "release-gate.json"]) {
            let gate = JsonValue.fromStr(String.fromUtf8(
                File.readFrom(Path(fixture[3]).join(name)))).asObject()
            let evidence = gate.get("evidence").getOrThrow().asString().getValue()
            @Expect(gate.get("ok").getOrThrow().asBool().getValue(), true)
            @Expect(gate.get("status").getOrThrow().asString().getValue(), "pass")
            @Expect(gate.get("evidenceHash").getOrThrow().asString().getValue(),
                benchmarkGapSha256(evidence))
        }
    }
}

private func cewFixture(name: String, count: Int64): Array<String> {
    let nonce = DateTime.now().toUnixTimeStamp().toMilliseconds()
    let base = Path("target/cew-${name}-${nonce}")
    Directory.create(base, recursive: true)
    let workspace = base.join("workspace"); let runtime = base.join("runtime-home")
    Directory.create(workspace, recursive: false); Directory.create(runtime, recursive: false)
    var rows = ""
    for (index in 0..count) {
        if (index > 0) { rows += "," }
        rows += "{\"caseId\":\"CJ-HUMANEVAL-${index}\",\"developmentPass\":true,\"valid\":true}"
    }
    let closure = "{\"developmentClosed\":true,\"developmentPassed\":${count}," +
        "\"developmentTotal\":${count},\"knowledgeCandidateCount\":0,\"invalidCaseCount\":0," +
        "\"cases\":[${rows}]}"
    let closurePath = base.join("development-closure.json")
    File.writeTo(closurePath, closure.toArray())
    [canonicalize(closurePath).toString(), canonicalize(workspace).toString(),
        canonicalize(runtime).toString(), canonicalize(base).join("evidence").toString()]
}

private func cewArgs(fixture: Array<String>): Array<String> {
    ["cangjie-certification-evidence-freeze", "--development-closure", fixture[0],
        "--workspace-root", fixture[1], "--runtime-home-root", fixture[2],
        "--knowledge-version", "cj125-arraylist-array-abi-r1",
        "--candidate-checksum", "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
        "--output-root", fixture[3], "--json"]
}
