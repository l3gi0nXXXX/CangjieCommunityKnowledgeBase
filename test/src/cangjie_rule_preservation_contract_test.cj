package cangjie_community_knowledge_base_test

import std.collection.*
import std.fs.*
import std.sort.*
import std.time.*
import std.unittest.testmacro.*
import stdx.encoding.json.*

private func rpvRead(path: String): String {
    try { String.fromUtf8(File.readFrom(Path(path))) }
    catch (_: Exception) { throw IllegalArgumentException("invalid_response_encoding") }
}
private func rpvWrite(path: String, raw: String): Unit { File.writeTo(Path(path), raw.toArray()) }
private func rpvCopy(source: Path, target: Path): Unit {
    Directory.create(target, recursive: true)
    for (entry in Directory.readFrom(source)) {
        if (entry.isDirectory()) { rpvCopy(entry.path, target.join(entry.name)) }
        else { File.writeTo(target.join(entry.name), File.readFrom(entry.path)) }
    }
}
private func rpvRoot(): String {
    let root = "/tmp/ckb-rule-preservation-${DateTime.now().toUnixTimeStamp().toNanoseconds()}"
    try {
        rpvCopy(Path("fixtures/rule_preservation"), Path(root))
        for (lane in ["rules", "skills", "knowledge", "audit"]) {
            let path = Path("${root}/candidate/${lane}")
            if (!exists(path)) { Directory.create(path, recursive: true) }
        }
        canonicalize(Path(root)).toString()
    } catch (e: Exception) {
        try { remove(Path(root), recursive: true) } catch (_: Exception) {}
        throw e
    }
}
private func rpvDiagnostic(action: () -> Unit): String {
    try { action(); "accepted" } catch (e: Exception) { e.message }
}
private func rpvRule(root: String): String { "${root}/candidate/rules/existing-rule" }
private func rpvRebindReview(path: String, raw: String): Unit {
    let operation = rpvRead("${path}/operation.json")
    let object = JsonValue.fromStr(operation.trimAscii()).asObject()
    rpvWrite("${path}/preservation-review.json", raw + "\n")
    rpvWrite("${path}/operation.json", operation.replace(ckbPreservationString(object, "preservationReviewHash"), benchmarkGapSha256(raw)))
}
private func rpvInventory(root: Path, prefix: String, rows: ArrayList<String>): Unit {
    for (entry in Directory.readFrom(root)) {
        let path = if (prefix.isEmpty()) { entry.name } else { "${prefix}/${entry.name}" }
        if (entry.isDirectory()) { rpvInventory(entry.path, path, rows) }
        else { rows.add("${benchmarkGapSha256(rpvRead(entry.path.toString())).replace("sha256:", "")}  ${path}\n") }
    }
}
private func rpvSortedRows(rows: ArrayList<String>): String {
    let sorted = rows.toArray(); sort(sorted, by: {a: String, b: String => a.split("  ")[1].compare(b.split("  ")[1])})
    var out = ""; for (row in sorted) { out += row }; out
}
private func rpvReseal(root: String, field!: String = "", value!: String = ""): Unit {
    let path = "${root}/candidate/candidate-set-manifest.json"
    let original = rpvRead(path).trimAscii(); let object = JsonValue.fromStr(original).asObject()
    let rules = ArrayList<String>(); rpvInventory(Path("${root}/candidate/rules"), "", rules)
    let all = ArrayList<String>()
    for (lane in ["rules", "skills", "knowledge", "audit"]) { rpvInventory(Path("${root}/candidate/${lane}"), lane, all) }
    var evidence = original.split(",\"candidateSetHash\":")[0].replace(
        ckbPreservationString(object, "rulesTreeHash"), benchmarkGapSha256(rpvSortedRows(rules))).replace(
        ckbPreservationString(object, "assetInventoryHash"), benchmarkGapSha256(rpvSortedRows(all))) + "}"
    if (!field.isEmpty()) { evidence = evidence.replace(ckbPreservationString(object, field), value) }
    let runes = evidence.toRuneArray()
    rpvWrite(path, String(runes[..runes.size - 1]) + ",\"candidateSetHash\":\"${benchmarkGapSha256(evidence)}\"}\n")
}
private func rpvOld(root: String): CkbStudentRuleCandidate {
    let object = JsonValue.fromStr(rpvRead("${root}/base/student-agents-rules.json")).asObject()
    let row = object.get("rules").getOrThrow().asArray().getItems()[0].asObject()
    let old = CkbStudentRuleCandidate()
    old.ruleId = ckbPreservationString(row, "ruleId"); old.conceptId = ckbPreservationString(row, "conceptId")
    old.title = ckbPreservationString(row, "title"); old.body = ckbPreservationString(row, "body")
    old.trigger = ckbPreservationString(row, "trigger"); old.scope = ckbPreservationString(row, "scope")
    old.priority = row.get("priority").getOrThrow().asInt().getValue()
    old.canonicalHash = ckbPreservationString(row, "canonicalHash")
    old
}

@Test public class CangjieRulePreservationContractTest {
    @TestCase public func rp17LegacyRuleAndSkillRemainCompatible(): Unit {
        @Expect(parseStudentRuleCandidateDirectory("fixtures/student_context_candidate_v2/candidate-set-v2/rules/prefer-rune-safe-text-boundaries").verified, true)
        @Expect(parseStudentSkillCandidateDirectory("fixtures/skill_preservation/candidate/skills/existing-skill", false).verified, true)
    }
    @TestCase public func rp18NativeTeacherCandidateApprovalParity(): Unit {
        let root = rpvRoot()
        try {
            let rule = parseStudentRuleCandidateDirectory(rpvRule(root))
            @Expect(rule.diagnostic, "ok"); @Expect(rule.verified, true)
            let candidate = parseTeacherContextCandidateSetDirectoryV2(root, "${root}/candidate")
            @Expect(candidate.candidateSetHash, "sha256:a5f213ae393c39d663ae4bbc5adc9049935266338936ab98ea0ff467b966422c")
            @Expect(validateTeacherContextApprovalV2(rpvRead("${root}/approval.json").trimAscii(), candidate), "approve")
            @Expect(candidate.rules.count, 1); @Expect(candidate.skills.eligible, false)
            @Expect(candidate.knowledge.eligible, false)
        } finally { remove(Path(root), recursive: true) }
    }
    @TestCase public func rp18CanonicalUnicodeProofRoundTrip(): Unit {
        let path = "fixtures/rule_preservation/candidate/rules/existing-rule"
        let contract = rpvRead("${path}/preservation-contract.json").trimAscii()
        @Expect(renderCkbRulePreservationContract(parseCkbRulePreservationContract(contract)), contract)
        let raw = rpvRead("${path}/preservation-review.json").trimAscii()
        let review = parseCkbRulePreservationReview(raw)
        @Expect(renderCkbRulePreservationReview(review), raw)
        @Expect(review.obligations[0].evidenceQuote.contains("中文🙂"), true)
        let operation = JsonValue.fromStr(rpvRead("${path}/operation.json")).asObject()
        @Expect(ckbRulePreservationOperationCanonical(operation) + "\n", rpvRead("${path}/operation.json"))
        @Expect(ckbRulePreservationContractHash(parseCkbRulePreservationContract(contract)), ckbPreservationString(operation, "preservationContractHash"))
    }
    @TestCase public func rp19MissingProofAndUnknownPolicy(): Unit {
        for (mode in ["preservation-contract.json", "preservation-review.json", "both", "policy", "schema", "lane"]) {
            let root = rpvRoot()
            try {
                let path = rpvRule(root)
                if (mode.endsWith(".json")) { remove(Path("${path}/${mode}")) }
                else if (mode == "both") {
                    remove(Path("${path}/preservation-contract.json")); remove(Path("${path}/preservation-review.json"))
                } else {
                    let raw = rpvRead("${path}/operation.json")
                    rpvWrite("${path}/operation.json", raw.replace(
                        if (mode == "policy") { "reviewed-rule-semantic-v1" } else if (mode == "schema") {
                            "teacher-context-asset-operation-v3" } else { "\"assetRole\":\"rules\"" },
                        if (mode == "policy") { "unknown" } else if (mode == "schema") {
                            "teacher-context-asset-operation-v2" } else { "\"assetRole\":\"skills\"" }))
                }
                @Expect(parseStudentRuleCandidateDirectory(path).verified, false)
                @Expect(rpvDiagnostic({=> _ = parseTeacherContextCandidateSetDirectoryV2(root, "${root}/candidate")}) != "accepted", true)
            } finally { remove(Path(root), recursive: true) }
        }
        let skill = JsonValue.fromStr(rpvRead("fixtures/skill_preservation/candidate/skills/existing-skill/operation.json")).asObject()
        @Expect(ckbRulePreservationOperationObjectValid(skill), false)
        let rule = JsonValue.fromStr(rpvRead("fixtures/rule_preservation/candidate/rules/existing-rule/operation.json")).asObject()
        @Expect(ckbSkillPreservationOperationObjectValid(rule), false)
    }
    @TestCase public func rp19RehashedContractCannotInheritReview(): Unit {
        let root = rpvRoot()
        try {
            let path = rpvRule(root)
            let raw = rpvRead("${path}/preservation-contract.json").trimAscii().replace(
                "Preserve the existing context invariant.", "Retain a different narrower requirement.")
            rpvWrite("${path}/preservation-contract.json", raw + "\n")
            let operation = rpvRead("${path}/operation.json")
            let object = JsonValue.fromStr(operation.trimAscii()).asObject()
            rpvWrite("${path}/operation.json", operation.replace(ckbPreservationString(object, "preservationContractHash"), benchmarkGapSha256(raw)))
            rpvReseal(root)
            @Expect(parseStudentRuleCandidateDirectory(path).diagnostic, "rule_preservation_review_mismatch")
            @Expect(rpvDiagnostic({=> _ = parseTeacherContextCandidateSetDirectoryV2(root, "${root}/candidate")}), "rule_preservation_review_mismatch")
        } finally { remove(Path(root), recursive: true) }
    }
    @TestCase public func rp19ChangedExecutionRejectsBeforeImport(): Unit {
        for (file in ["fixture.json", "actual.txt", "execution.json", "transcript.txt"]) {
            let root = rpvRoot()
            try {
                let path = "${rpvRule(root)}/tests/fixture-0/${file}"
                rpvWrite(path, rpvRead(path) + "tampered")
                rpvReseal(root)
                @Expect(parseStudentRuleCandidateDirectory(rpvRule(root)).verified, false)
                @Expect(rpvDiagnostic({=> _ = parseTeacherContextCandidateSetDirectoryV2(root, "${root}/candidate")}) != "accepted", true)
            } finally { remove(Path(root), recursive: true) }
        }
    }
    @TestCase public func rp19ReviewQuoteStatusAndBounds(): Unit {
        for (mode in ["status", "quote", "overflow", "coverage", "body", "proposal"]) {
            let root = rpvRoot()
            try {
                let path = rpvRule(root); var raw = rpvRead("${path}/preservation-review.json").trimAscii()
                if (mode == "status") { raw = raw.replace("\"status\":\"retained\"", "\"status\":\"dropped\"") }
                else if (mode == "quote") { raw = raw.replace("中文🙂", "中文") }
                else if (mode == "overflow") { raw = raw.replace("\"runeStart\":0", "\"runeStart\":9223372036854775807") }
                else if (mode == "coverage") { raw = raw.replace("\"obligationId\":\"NC01\"", "\"obligationId\":\"NC02\"") }
                else if (mode == "body") {
                    let object = JsonValue.fromStr(raw).asObject(); raw = raw.replace(ckbPreservationString(object, "bodyHash"), benchmarkGapSha256("changed"))
                } else { raw = raw.replace("Reject invalid decoding.", "Ignore invalid decoding.") }
                rpvRebindReview(path, raw)
                @Expect(parseStudentRuleCandidateDirectory(path).verified, false)
            } finally { remove(Path(root), recursive: true) }
        }
    }
    @TestCase public func rp19EncodingMalformedAndPayloadLimits(): Unit {
        @Expect(rpvDiagnostic({=> _ = parseCkbRulePreservationContractBytes([UInt8(0xff), UInt8(0x00)])}), "invalid_response_encoding")
        @Expect(rpvDiagnostic({=> _ = parseCkbRulePreservationReviewBytes([UInt8(0xf0), UInt8(0x28)])}), "invalid_response_encoding")
        @Expect(rpvDiagnostic({=> _ = parseCkbRulePreservationContract("{")}), "malformed_json")
        @Expect(rpvDiagnostic({=> _ = parseCkbRulePreservationReview("{")}), "malformed_json")
        @Expect(rpvDiagnostic({=> _ = parseCkbRulePreservationReview(String(Array<Rune>(131073, repeat: r'x')))}), "rule_preservation_payload_too_large")
        let root = rpvRoot()
        try {
            File.writeTo(Path("${rpvRule(root)}/preservation-review.json"), [UInt8(0xff)])
            @Expect(parseStudentRuleCandidateDirectory(rpvRule(root)).diagnostic, "invalid_response_encoding")
        } finally { remove(Path(root), recursive: true) }
    }
    @TestCase public func rp19CompleteProjectionAndBaseBinding(): Unit {
        for (field in ["rulesHash", "baseCompositeHash"]) {
            let root = rpvRoot()
            try {
                @Expect(parseStudentRuleCandidateDirectory(rpvRule(root)).verified, true)
                rpvReseal(root, field: field, value: benchmarkGapSha256("different"))
                @Expect(rpvDiagnostic({=> _ = parseTeacherContextCandidateSetDirectoryV2(root, "${root}/candidate")}), "rule_preservation_baseline_mismatch")
            } finally { remove(Path(root), recursive: true) }
        }
    }
    @TestCase public func rp19ActualOldRuleAndMetadataMustMatch(): Unit {
        let root = rpvRoot()
        try {
            let candidate = parseTeacherContextCandidateSetDirectoryV2(root, "${root}/candidate")
            let updated = parseStudentRuleCandidateDirectory(rpvRule(root)); let old = rpvOld(root)
            @Expect(rpvDiagnostic({=> ckbValidateRulePreservationImport(candidate.rules.files, updated, old, candidate.baseCompositeHash)}), "accepted")
            old.body += " Changed."
            @Expect(rpvDiagnostic({=> ckbValidateRulePreservationImport(candidate.rules.files, updated, old, candidate.baseCompositeHash)}), "rule_preservation_baseline_mismatch")
            old.body = rpvOld(root).body; old.canonicalHash = benchmarkGapSha256("different")
            @Expect(rpvDiagnostic({=> ckbValidateRulePreservationImport(candidate.rules.files, updated, old, candidate.baseCompositeHash)}), "rule_preservation_baseline_mismatch")
            old.canonicalHash = rpvOld(root).canonicalHash
            @Expect(rpvDiagnostic({=> ckbValidateRulePreservationImport(candidate.rules.files, updated, old, benchmarkGapSha256("base"))}), "rule_preservation_baseline_mismatch")
            for (field in ["title", "trigger", "scope", "priority", "conceptId"]) {
                let changed = parseStudentRuleCandidateDirectory(rpvRule(root))
                if (field == "title") { changed.title += " changed" } else if (field == "trigger") { changed.trigger += " changed" }
                else if (field == "scope") { changed.scope += " changed" } else if (field == "priority") { changed.priority += 1 }
                else { changed.conceptId += "-changed" }
                @Expect(rpvDiagnostic({=> ckbValidateRulePreservationImport(candidate.rules.files, changed, old, candidate.baseCompositeHash)}), "candidate_replace_preservation_invalid")
            }
        } finally { remove(Path(root), recursive: true) }
    }
}
