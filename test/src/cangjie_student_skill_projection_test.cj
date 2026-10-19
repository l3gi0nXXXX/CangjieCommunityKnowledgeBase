package cangjie_community_knowledge_base_test

import std.collection.ArrayList
import std.fs.{File, Path}
import std.unittest.*
import std.unittest.testmacro.*

private func spGolden(name: String): String {
    String.fromUtf8(File.readFrom(Path("fixtures/skill_projection/${name}")))
}

private func spContractPart(value: String): String { "${value.toArray().size}:${value}" }

private func spContractSkill(id: String, procedure: String): CkbStudentSkillCandidate {
    let skill=CkbStudentSkillCandidate()
    skill.verified=true;skill.diagnostic="ok";skill.id=id;skill.version="1.0.0"
    skill.title="Boundary skill";skill.procedure=procedure
    skill.sourceCategory="general_engineering";skill.lineage="independent"
    skill.applicability="Generic UTF-8 boundary audit."
    skill.testEvidenceHash=benchmarkGapSha256("fixed fixture evidence")
    let identity=spContractPart(skill.id)+spContractPart(skill.version)+spContractPart(skill.title)+
        spContractPart(skill.procedure)+spContractPart(skill.sourceCategory)+
        spContractPart(skill.applicability)+spContractPart(skill.lineage)+spContractPart(skill.testEvidenceHash)
    skill.candidateContentHash=benchmarkGapSha256(identity)
    skill.skillContent="---\nname: ${skill.id}\nversion: ${skill.version}\n"+
        "source: ${skill.sourceCategory}\nlineage: independent\n"+
        "content-hash: ${skill.candidateContentHash}\n---\n\n# ${skill.title}\n\n"+
        "Applicability: ${skill.applicability}\n\n${skill.procedure}\n"
    skill.skillContentHash=benchmarkGapSha256(skill.skillContent)
    skill
}

@Test
public class CkbStudentSkillProjectionTest {
    // SP01: frozen legacy bytes retain their independent golden hash.
    @TestCase
    public func sp01LegacyBundleRemainsByteIdentical(): Unit {
        let raw = spGolden("legacy-bundle.json")
        let parsed = parseStudentSkillBundle(raw.toArray())
        @Expect(parsed.ok, true)
        @Expect(parsed.json + "\n", raw)
        @Expect(parsed.canonicalHash,
            "sha256:3eed6a59828ca6f2d97da93fdeab9354e6cec946519c0f58785c3faf7af4a1b0")
    }

    // SP02: expected bytes and hash were fixed by an independent encoder.
    @TestCase
    public func sp02ProjectedBundleParsesIndependentUnicodeGolden(): Unit {
        let raw = spGolden("projected-bundle.json")
        let parsed = parseStudentSkillBundle(raw.toArray())
        @Expect(parsed.ok, true)
        @Expect(parsed.diagnostic, "ok")
        @Expect(parsed.json + "\n", raw)
        @Expect(parsed.contentBytes, 285)
        @Expect(parsed.canonicalHash,
            "sha256:65cdd784b41c84e143f48ac280abf6445503c72d5c6b31b014316d73ede1851f")
    }

    @TestCase
    public func sp02RendererAndActualSelectionUseExactlyFrozenPrompt(): Unit {
        let raw = spGolden("projected-bundle.json")
        let expected = spGolden("projected-prompt.md")
        @Expect(renderStudentVisibleSkillPrompt(raw), expected)
        let rule=parseStudentRuleCandidateDirectory(
            "fixtures/student_context_candidate_v2/candidate-set-v2/rules/prefer-rune-safe-text-boundaries")
        @Expect(rule.verified,true)
        let rules=compileStudentRulesBundle("projection-golden-rules",
            ArrayList<CkbStudentRuleCandidate>([rule]))
        let selected=selectStudentVisibleContextProjection(rules.json,raw,
            "Inspect generic map updates and Unicode text.","",ArrayList<String>())
        @Expect(selected.ok,true)
        @Expect(selected.skillsMarkdown,expected)
        @Expect(benchmarkGapSha256(expected),
            "sha256:ca4d18ccae0270761c3e154640fc0ed912fb7dc98b12a34357bb41586f15d9e8")
    }

    // SP04: all declared identity fields remain binding.
    @TestCase
    public func sp04TamperingPolicyBytesHashAndProcedureIsRejected(): Unit {
        let raw = spGolden("projected-bundle.json")
        for (modified in [raw.replace("id-title-applicability-procedure-v1", "unknown"),
            raw.replace("\"modelPromptBytes\":285", "\"modelPromptBytes\":284"),
            raw.replace("ca4d18cc", "da4d18cc"), raw.replace("285,", "286,"),
            raw.replace("Check insertion", "Check removal")]) {
            @Expect(parseStudentSkillBundle(modified.toArray()).ok, false)
        }
    }

    // SP05: decoding/JSON failures must be stable, never escape the interface.
    @TestCase
    public func sp05MalformedJsonAndInvalidUtf8ReturnDiagnostics(): Unit {
        @Expect(parseStudentSkillBundle("{中文🧪".toArray()).diagnostic, "malformed_json")
        @Expect(parseStudentSkillBundle([UInt8(0xff), UInt8(0x80)]).diagnostic,
            "invalid_response_encoding")
    }
    // SP03: the budget is measured on exactly what the Student receives.
    @TestCase
    public func sp03ExactUtf8BudgetAccepts24576AndRejects24577(): Unit {
        let seed=spContractSkill("boundary", "中文🧪")
        let fixed=renderStudentSkillModelProjection(ArrayList<CkbStudentSkillCandidate>([seed])).toArray().size
        var procedure=seed.procedure
        for (_ in 0..(24576-Int64(fixed))) { procedure+="x" }
        let exact=ArrayList<CkbStudentSkillCandidate>([spContractSkill("boundary",procedure)])
        let built=compileStudentSkillBundle("exact-boundary",exact,
            projectionPolicy:"id-title-applicability-procedure-v1")
        @Expect(built.ok,true);@Expect(built.contentBytes,24576)
        @Expect(built.artifactContentBytes>24576,true)
        @Expect(parseStudentSkillBundle((built.json+"\n").toArray()).ok,true)
        @Expect(compileStudentSkillBundle("legacy-boundary",exact).diagnostic,
            "student_skill_content_budget_exceeded")
        @Expect(compileStudentSkillBundle("over-boundary",
            ArrayList<CkbStudentSkillCandidate>([spContractSkill("boundary",procedure+"x")]),
            projectionPolicy:"id-title-applicability-procedure-v1").diagnostic,
            "student_skill_content_budget_exceeded")
    }

    @TestCase
    public func sp03CountAndUnknownPolicyRemainFailClosed(): Unit {
        let skills=ArrayList<CkbStudentSkillCandidate>()
        for (i in 0..16) { skills.add(spContractSkill("skill-${i}","Complete procedure ${i}.")) }
        @Expect(compileStudentSkillBundle("count-boundary",skills,
            projectionPolicy:"id-title-applicability-procedure-v1").skillCount,16)
        skills.add(spContractSkill("skill-16","Complete procedure 16."))
        @Expect(compileStudentSkillBundle("count-over",skills,
            projectionPolicy:"id-title-applicability-procedure-v1").diagnostic,
            "student_skill_count_exceeded")
        @Expect(compileStudentSkillBundle("unknown",skills,projectionPolicy:"unknown").diagnostic,
            "skill_projection_policy_invalid")
    }

    @TestCase
    public func sp04SchemaImpersonationExtraFieldsAndOrderAreRejected(): Unit {
        let raw=spGolden("projected-bundle.json")
        for (modified in [raw.replace("ckb-student-skill-bundle-v2","ckb-student-skill-bundle-v1"),
            raw.replace("{\"schemaVersion\"","{\"extra\":true,\"schemaVersion\""),
            raw.replace("\"skillCount\":2", "\"skillCount\":1"),
            raw.replace("\"artifactContentBytes\":611","\"artifactContentBytes\":610"),
            raw.replace("general_engineering","teacher_derived"),
            raw.replace("alpha-unicode","zeta-unicode")]) {
            @Expect(parseStudentSkillBundle(modified.toArray()).ok,false)
        }
        @Expect(renderStudentVisibleSkillPrompt(raw.replace("modelPromptBytes\":285",
            "modelPromptBytes\":284")),"")
    }

}
