package cangjie_community_knowledge_base_test

import std.unittest.*
import std.unittest.testmacro.*

private func publicExportSnapshot(version: String, records: Array<RawRecord>):
    ActiveSnapshot {
    let out = ActiveSnapshot(); out.valid = true
    out.activeVersion = version; out.candidateVersion = version
    for (record in records) { out.rawRecords.add(record) }; out
}

private func publicExportManifest(count: Int64): CkbReproBuildInputManifest {
    let out = CkbReproBuildInputManifest()
    out.schemaVersion = "ckb-repro-build-inputs-v1"
    out.candidateVersion = "baseline"; out.targetVersion = "1.0.0"
    out.expectedRawCount = count; out
}

@Test
public class CkbPublicBuildInputExportTest {
    @TestCase
    public func pbiePos01AcceptsExactBaseAuthority(): Unit {
        @Expect(validateCkbPublicBuildInputBaseAuthority(
            publicExportSnapshot("baseline", []), publicExportManifest(0)), "ok")
    }

    @TestCase
    public func pbieNeg01RejectsCandidateWithoutSupportedDelta(): Unit {
        @Expect(validateCkbPublicBuildInputBaseAuthority(
            publicExportSnapshot("wrong", []), publicExportManifest(0)),
            "public_build_input_base_authority_invalid")
    }

    @TestCase
    public func pbieBnd01RejectsDuplicateAndAcceptsUnicodeVersion(): Unit {
        @Expect(validateCkbPublicBuildInputBaseAuthority(
            publicExportSnapshot("仓颉🙂", [RawRecord(), RawRecord()]),
            publicExportManifest(1)), "public_build_input_base_authority_invalid")
        let manifest = publicExportManifest(1)
        manifest.candidateVersion = "仓颉🙂"
        @Expect(validateCkbPublicBuildInputBaseAuthority(
            publicExportSnapshot("仓颉🙂", [RawRecord()]), manifest), "ok")
    }

    @TestCase
    public func pbieUt01CliRequiresEveryDeclaredPath(): Unit {
        let parsed = parseCkbPublicBuildInputExportOptions([
            "ckb-c125-public-build-input-export", "--base-root", "/base",
            "--base-manifest", "/manifest", "--store-root", "/store",
            "--private-authority-root", "/authority",
            "--build-temporary-root", "/build-tmp",
            "--build-output-root", "/build-output",
            "--output-root", "/output", "--manifest-output", "/output.json",
            "--candidate-version", "仓颉🙂", "--json"])
        @Expect(parsed.diagnostic, "ok")
        @Expect(parsed.candidateVersion, "仓颉🙂")
        @Expect(parseCkbPublicBuildInputExportOptions([
            "ckb-c125-public-build-input-export", "--base-root", "/base"])
            .diagnostic, "required_argument_missing:--base-manifest")
    }

    @TestCase
    public func pbieHist01OriginalGeneratedAtomContractRemainsValid(): Unit {
        let source = CkbReproSourceLockEntry()
        source.sourceId = "generated/string-runes"
        source.sourceType = "generated"
        source.generatorId = "ckb-cangjie-guidance-v1"
        source.generatorVersion = "1"
        source.generatorSourceHash = benchmarkGapSha256(
            "ckb-cangjie-guidance-v1|1|atomic-string-guidance")
        source.inputHashes.add(benchmarkGapSha256(
            "ckb-guidance-seed-v1|string-runes"))
        source.outputPath = "knowledge-atom/KC-02/string-runes.json"
        source.license = "Apache-2.0"
        source.assemblyRole = "generated_guidance"
        source.outputKind = CangjieTypedRecordKinds.KNOWLEDGE_ATOM
        @Expect(ckbGenericKnowledgeAtomRecordForSource(source)[0], true)
    }
}
