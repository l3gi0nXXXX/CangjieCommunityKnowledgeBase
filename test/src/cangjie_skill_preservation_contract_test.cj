package cangjie_community_knowledge_base_test

import std.collection.*
import std.fs.*
import std.sort.*
import std.time.*
import std.unittest.testmacro.*
import stdx.encoding.json.*

private func csvRead(path: String): String {
    try { String.fromUtf8(File.readFrom(Path(path))) }
    catch (_: Exception) { throw IllegalArgumentException("invalid_response_encoding") }
}
private func csvCopy(source: Path, target: Path): Unit {
    Directory.create(target, recursive: true)
    for (entry in Directory.readFrom(source)) {
        if (entry.isDirectory()) { csvCopy(entry.path, target.join(entry.name)) }
        else { File.writeTo(target.join(entry.name), File.readFrom(entry.path)) }
    }
}
private func csvRoot(): String {
    let root = "/tmp/ckb-skill-preservation-${DateTime.now().toUnixTimeStamp().toNanoseconds()}"
    csvCopy(Path("fixtures/skill_preservation"), Path(root))
    // Git does not retain empty inherited lanes. Materialize them only in our clone.
    for (lane in ["rules", "skills", "knowledge", "audit"]) {
        let path = Path("${root}/candidate/${lane}")
        if (!exists(path)) { Directory.create(path, recursive: true) }
    }
    canonicalize(Path(root)).toString()
}
private func csvDiagnostic(action: () -> Unit): String {
    try { action(); "accepted" } catch (e: Exception) { e.message }
}
private func csvInventory(root: Path, prefix: String, rows: ArrayList<String>): Unit {
    for (entry in Directory.readFrom(root)) {
        let path = if (prefix.isEmpty()) { entry.name } else { "${prefix}/${entry.name}" }
        if (entry.isDirectory()) { csvInventory(entry.path, path, rows) }
        else { rows.add("${benchmarkGapSha256(csvRead(entry.path.toString())).replace("sha256:", "")}  ${path}\n") }
    }
}
private func csvSortedInventory(root: Path, prefix: String): String {
    let rows = ArrayList<String>(); csvInventory(root, prefix, rows)
    let paths = rows.toArray(); sort(paths, by: {a: String, b: String => a.split("  ")[1].compare(b.split("  ")[1])})
    var out = ""; for (row in paths) { out += row }; out
}
private func csvReseal(root: String): Unit {
    let manifestPath = "${root}/candidate/candidate-set-manifest.json"
    let original = csvRead(manifestPath).trimAscii(); let object = JsonValue.fromStr(original).asObject()
    let skillsTree = benchmarkGapSha256(csvSortedInventory(Path("${root}/candidate/skills"), ""))
    let all = ArrayList<String>()
    for (lane in ["rules", "skills", "knowledge", "audit"]) { csvInventory(Path("${root}/candidate/${lane}"), lane, all) }
    let rows = all.toArray(); sort(rows, by: {a: String, b: String => a.split("  ")[1].compare(b.split("  ")[1])})
    var inventory = ""; for (row in rows) { inventory += row }
    let evidence = original.split(",\"candidateSetHash\":")[0].replace(
        ckbPreservationString(object, "skillsTreeHash"), skillsTree).replace(
        ckbPreservationString(object, "assetInventoryHash"), benchmarkGapSha256(inventory)) + "}"
    let runes = evidence.toRuneArray()
    File.writeTo(Path(manifestPath), (String(runes[..runes.size - 1]) +
        ",\"candidateSetHash\":\"${benchmarkGapSha256(evidence)}\"}\n").toArray())
}

@Test
public class CangjieSkillPreservationContractTest {
    @TestCase public func spv23LegacySkillCandidateStillParses(): Unit {
        let parsed = parseStudentSkillCandidateDirectory("fixtures/student_context_candidate_v2/candidate-set-v2/skills/rune-safe-review", true)
        @Expect(parsed.verified, true)
    }
    @TestCase public func spv24TeacherV2ProofAndApprovalHaveNativeParity(): Unit {
        let root = csvRoot()
        try {
            let skill = parseStudentSkillCandidateDirectory("${root}/candidate/skills/existing-skill", false)
            @Expect(skill.verified, true); @Expect(skill.diagnostic, "ok")
            let candidate = parseTeacherContextCandidateSetDirectoryV2(root, "${root}/candidate")
            @Expect(candidate.candidateSetHash, "sha256:8320fdab2d81d3fde727cb8a8342330e6c2334acdcce730ea30281d69d6bac00")
            @Expect(validateTeacherContextApprovalV2(csvRead("${root}/approval.json").trimAscii(), candidate), "approve")
            @Expect(candidate.skills.count, 1); @Expect(candidate.rules.eligible, false); @Expect(candidate.knowledge.eligible, false)
        } finally { remove(Path(root), recursive: true) }
    }
    @TestCase public func spv25MissingProofAndUnknownPolicyRejectAtExistingGate(): Unit {
        for (mode in ["missing-contract", "missing-review", "unknown-policy", "unknown-field"]) {
            let root = csvRoot()
            try {
                let path = "${root}/candidate/skills/existing-skill"
                if (mode == "missing-contract") { remove(Path("${path}/preservation-contract.json")) }
                else if (mode == "missing-review") { remove(Path("${path}/preservation-review.json")) }
                else if (mode == "unknown-policy") {
                    File.writeTo(Path("${path}/operation.json"), csvRead("${path}/operation.json").replace("reviewed-semantic-v1", "unknown").toArray())
                } else {
                    File.writeTo(Path("${path}/preservation-review.json"), csvRead("${path}/preservation-review.json").replace(
                        "\"reviewer\":", "\"unknown\":true,\"reviewer\":").toArray())
                }
                @Expect(parseStudentSkillCandidateDirectory(path, false).verified, false)
                @Expect(csvDiagnostic({=> _ = parseTeacherContextCandidateSetDirectoryV2(root, "${root}/candidate")}) != "accepted", true)
            } finally { remove(Path(root), recursive: true) }
        }
    }
    @TestCase public func spv25RehashedPartialProofStillFailsReviewBinding(): Unit {
        let root = csvRoot()
        try {
            let path = "${root}/candidate/skills/existing-skill"
            let contract = csvRead("${path}/preservation-contract.json").trimAscii().replace(
                "Preserve bounded Rune text rendering.", "Retain a different narrower requirement.")
            File.writeTo(Path("${path}/preservation-contract.json"), (contract + "\n").toArray())
            let opRaw = csvRead("${path}/operation.json")
            let op = JsonValue.fromStr(opRaw.trimAscii()).asObject()
            File.writeTo(Path("${path}/operation.json"), opRaw.replace(ckbPreservationString(op, "preservationContractHash"),
                benchmarkGapSha256(contract)).toArray())
            csvReseal(root)
            let parsed = parseStudentSkillCandidateDirectory(path, false)
            @Expect(parsed.verified, false); @Expect(parsed.diagnostic, "skill_preservation_review_mismatch")
            @Expect(csvDiagnostic({=> _ = parseTeacherContextCandidateSetDirectoryV2(root, "${root}/candidate")}),
                "skill_preservation_review_mismatch")
        } finally { remove(Path(root), recursive: true) }
    }
    @TestCase public func spv25NonRetainedUnicodeQuoteAndInvalidUtf8Reject(): Unit {
        for (mode in ["non-retained", "stale-quote", "encoding"]) {
            let root = csvRoot()
            try {
                let path = "${root}/candidate/skills/existing-skill/preservation-review.json"
                if (mode == "encoding") { File.writeTo(Path(path), [UInt8(0xff)]) }
                else { File.writeTo(Path(path), csvRead(path).replace(
                    if (mode == "non-retained") { "retained" } else { "中文🙂" },
                    if (mode == "non-retained") { "dropped" } else { "中文" }).toArray()) }
                @Expect(parseStudentSkillCandidateDirectory("${root}/candidate/skills/existing-skill", false).verified, false)
            } finally { remove(Path(root), recursive: true) }
        }
    }
    @TestCase public func spv09And10NativeCanonicalContractRetainsUnicodeAndRejectsBadBytes(): Unit {
        let raw = csvRead("fixtures/skill_preservation/candidate/skills/existing-skill/preservation-contract.json").trimAscii()
        let contract = parseCkbSkillPreservationContract(raw)
        @Expect(renderCkbSkillPreservationContract(contract), raw)
        let reviewRaw = csvRead("fixtures/skill_preservation/candidate/skills/existing-skill/preservation-review.json").trimAscii()
        @Expect(renderCkbSkillPreservationReview(parseCkbSkillPreservationReview(reviewRaw)), reviewRaw)
        @Expect(parseCkbSkillPreservationReview(reviewRaw).obligations[0].evidenceQuote.contains("中文🙂"), true)
        @Expect(csvDiagnostic({=> _ = parseCkbSkillPreservationContractBytes([UInt8(0xff)])}), "invalid_response_encoding")
        @Expect(csvDiagnostic({=> _ = parseCkbSkillPreservationContract("{")}), "malformed_json")
    }
}
