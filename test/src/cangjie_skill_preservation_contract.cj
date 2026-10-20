package cangjie_community_knowledge_base_test

import std.collection.*
import std.sort.*
import std.fs.*
import std.time.*
import stdx.encoding.json.*

// This contract records reviewer-owned coverage. Hashes and fixtures bind that
// review to one baseline; they do not infer equivalence of natural-language text.
public class CkbSkillPreservationObligation {
    public let obligationId: String
    public let kind: String
    public let requirement: String
    public let fixtureIds: Array<String>
    public init(obligationId: String, kind: String, requirement: String, fixtureIds: Array<String>) {
        this.obligationId = obligationId; this.kind = kind
        this.requirement = requirement; this.fixtureIds = fixtureIds
    }
}

public class CkbSkillPreservationContract {
    public let assetId: String
    public let baseCompositeHash: String
    public let expectedOldHash: String
    public let baselineProcedureHash: String
    public let coverageReviewer: String
    public let fullBaselineReviewed: Bool
    public let legacyObligationIds: Array<String>
    public let fixtureIds: Array<String>
    public let obligations: Array<CkbSkillPreservationObligation>
    public init(assetId: String, baseCompositeHash: String, expectedOldHash: String,
        baselineProcedureHash: String, coverageReviewer: String, fullBaselineReviewed: Bool,
        legacyObligationIds: Array<String>, fixtureIds: Array<String>,
        obligations: Array<CkbSkillPreservationObligation>) {
        this.assetId = assetId; this.baseCompositeHash = baseCompositeHash
        this.expectedOldHash = expectedOldHash; this.baselineProcedureHash = baselineProcedureHash
        this.coverageReviewer = coverageReviewer; this.fullBaselineReviewed = fullBaselineReviewed
        this.legacyObligationIds = legacyObligationIds; this.fixtureIds = fixtureIds
        this.obligations = obligations
    }
}

func ckbPreservationJson(value: String): String { JsonString(value).toJsonString() }
func ckbPreservationString(value: JsonObject, key: String): String {
    value.get(key).getOrThrow().asString().getValue()
}
func ckbPreservationStrings(value: JsonObject, key: String): Array<String> {
    let out = ArrayList<String>()
    for (item in value.get(key).getOrThrow().asArray().getItems()) { out.add(item.asString().getValue()) }
    out.toArray()
}
func ckbPreservationHash(value: String): Bool {
    let runes = value.toRuneArray()
    if (runes.size != 71 || !value.startsWith("sha256:")) { return false }
    for (rune in runes[7..]) {
        if (!((rune >= r'0' && rune <= r'9') || (rune >= r'a' && rune <= r'f'))) { return false }
    }
    true
}
func ckbPreservationText(value: String, maxBytes!: Int64 = 4096): Bool {
    if (value.trimAscii().isEmpty() || value.toArray().size > maxBytes) { return false }
    let lower = value.toAsciiLower()
    let compact = lower.replace(" ", "").replace("\t", "").replace("\r", "").replace("\n", "")
    for (marker in ["cj-humaneval-", "caseid", "case_id", "hidden_test", "hidden-test",
        "reference solution", "solution_cj", "expectedoutput", "/users/", "/home/", "/private/",
        "token=", "password=", "api_key", "secret="]) {
        if (lower.contains(marker)) { return false }
    }
    !compact.contains("authorization:") && !compact.contains("authorization=") &&
        !compact.contains("\"authorization\":") && !lower.contains("bearer ") && !lower.contains("bearer\t")
}
func ckbPreservationId(value: String): Bool {
    let runes = value.toRuneArray()
    if (runes.isEmpty() || runes.size > 128 || value == "." || value == "..") { return false }
    for (rune in runes) {
        if (!((rune >= r'a' && rune <= r'z') || (rune >= r'A' && rune <= r'Z') ||
            (rune >= r'0' && rune <= r'9') || rune == r'-' || rune == r'_')) { return false }
    }
    true
}
func ckbPreservationSortedIds(values: Array<String>): Array<String> {
    if (values.isEmpty() || values.size > 256) {
        throw IllegalArgumentException("skill_preservation_contract_invalid")
    }
    let ids = values.clone(); sort(ids)
    var previous = ""
    for (id in ids) {
        if (!ckbPreservationId(id) || id == previous) {
            throw IllegalArgumentException("skill_preservation_contract_invalid")
        }
        previous = id
    }
    ids
}
func ckbPreservationJsonIds(values: Array<String>): String {
    "[" + ckbPreservationJoin(values.map({item => ckbPreservationJson(item)}), ",") + "]"
}

public func renderCkbSkillPreservationContract(value: CkbSkillPreservationContract): String {
    if (!ckbPreservationSafeComponent(value.assetId) ||
        !ckbPreservationHash(value.baseCompositeHash) ||
        !ckbPreservationHash(value.expectedOldHash) ||
        !ckbPreservationHash(value.baselineProcedureHash) ||
        !ckbPreservationSafeComponent(value.coverageReviewer) || !value.fullBaselineReviewed ||
        value.obligations.isEmpty() || value.obligations.size > 64) {
        throw IllegalArgumentException("skill_preservation_contract_invalid")
    }
    let legacy = ckbPreservationSortedIds(value.legacyObligationIds)
    let fixtures = ckbPreservationSortedIds(value.fixtureIds)
    let ids = ckbPreservationSortedIds(value.obligations.map({row => row.obligationId}))
    let rows = ArrayList<String>(); let actualLegacy = ArrayList<String>()
    let usedFixtures = HashSet<String>()
    for (id in ids) { for (row in value.obligations) { if (row.obligationId == id) {
        if (!["legacy", "new"].contains(row.kind) || !ckbPreservationText(row.requirement)) {
            throw IllegalArgumentException("skill_preservation_contract_invalid")
        }
        let rowFixtures = ckbPreservationSortedIds(row.fixtureIds)
        for (fixture in rowFixtures) {
            if (!fixtures.contains(fixture)) { throw IllegalArgumentException("skill_preservation_fixture_mismatch") }
            usedFixtures.add(fixture)
        }
        if (row.kind == "legacy") { actualLegacy.add(id) }
        rows.add("{\"obligationId\":${ckbPreservationJson(id)},\"kind\":${ckbPreservationJson(row.kind)}," +
            "\"requirement\":${ckbPreservationJson(row.requirement)},\"fixtureIds\":${ckbPreservationJsonIds(rowFixtures)}}")
    } } }
    if (actualLegacy.toArray() != legacy || usedFixtures.size != fixtures.size) {
        throw IllegalArgumentException("skill_preservation_contract_invalid")
    }
    let canonical = "{\"schemaVersion\":\"teacher-skill-preservation-contract-v1\",\"assetId\":${ckbPreservationJson(value.assetId)}," +
        "\"baseCompositeHash\":${ckbPreservationJson(value.baseCompositeHash)}," +
        "\"expectedOldHash\":${ckbPreservationJson(value.expectedOldHash)}," +
        "\"baselineProcedureHash\":${ckbPreservationJson(value.baselineProcedureHash)}," +
        "\"coverageReviewer\":${ckbPreservationJson(value.coverageReviewer)},\"fullBaselineReviewed\":true," +
        "\"legacyObligationIds\":${ckbPreservationJsonIds(legacy)}," +
        "\"fixtureIds\":${ckbPreservationJsonIds(fixtures)},\"obligations\":[${ckbPreservationJoin(rows.toArray(), ",")}]}"
    if (canonical.toArray().size > 131072) { throw IllegalArgumentException("skill_preservation_payload_too_large") }
    canonical
}

public func parseCkbSkillPreservationContract(raw: String): CkbSkillPreservationContract {
    if (raw.toArray().size > 131072) { throw IllegalArgumentException("skill_preservation_payload_too_large") }
    try {
        let value = ckbSkillPreservationContractFromObject(JsonValue.fromStr(raw).asObject())
        if (raw != renderCkbSkillPreservationContract(value)) {
            throw IllegalArgumentException("skill_preservation_contract_invalid")
        }
        value
    } catch (e: IllegalArgumentException) {
        if (e.message.startsWith("skill_preservation_")) { throw e }
        throw IllegalArgumentException("malformed_json")
    }
    catch (_: Exception) { throw IllegalArgumentException("malformed_json") }
}

func ckbSkillPreservationContractFromObject(object: JsonObject): CkbSkillPreservationContract {
        if (object.getFields().size != 10 || ckbPreservationString(object, "schemaVersion") !=
            "teacher-skill-preservation-contract-v1") { throw IllegalArgumentException("skill_preservation_contract_invalid") }
        let rows = ArrayList<CkbSkillPreservationObligation>()
        for (item in object.get("obligations").getOrThrow().asArray().getItems()) {
            let row = item.asObject()
            if (row.getFields().size != 4) { throw IllegalArgumentException("skill_preservation_contract_invalid") }
            rows.add(CkbSkillPreservationObligation(ckbPreservationString(row, "obligationId"),
                ckbPreservationString(row, "kind"), ckbPreservationString(row, "requirement"),
                ckbPreservationStrings(row, "fixtureIds")))
        }
        return CkbSkillPreservationContract(ckbPreservationString(object, "assetId"),
            ckbPreservationString(object, "baseCompositeHash"), ckbPreservationString(object, "expectedOldHash"),
            ckbPreservationString(object, "baselineProcedureHash"), ckbPreservationString(object, "coverageReviewer"),
            object.get("fullBaselineReviewed").getOrThrow().asBool().getValue(),
            ckbPreservationStrings(object, "legacyObligationIds"), ckbPreservationStrings(object, "fixtureIds"), rows.toArray())
}

public func ckbSkillPreservationContractHash(value: CkbSkillPreservationContract): String {
    "sha256:${ckbPreservationStableHash(renderCkbSkillPreservationContract(value))}"
}

public func parseCkbSkillPreservationContractBytes(bytes: Array<UInt8>): CkbSkillPreservationContract {
    if (bytes.size > 131072) { throw IllegalArgumentException("skill_preservation_payload_too_large") }
    let raw = try { String.fromUtf8(bytes) } catch (_: Exception) {
        throw IllegalArgumentException("invalid_response_encoding")
    }
    parseCkbSkillPreservationContract(raw)
}

public class CkbSkillPreservationWitness {
    public let obligationId: String
    public let status: String
    public let runeStart: Int64
    public let runeCount: Int64
    public let evidenceQuote: String
    public init(obligationId: String, status: String, runeStart: Int64, runeCount: Int64, evidenceQuote: String) {
        this.obligationId = obligationId; this.status = status
        this.runeStart = runeStart; this.runeCount = runeCount; this.evidenceQuote = evidenceQuote
    }
}

public class CkbSkillPreservationReview {
    public let draftHash: String
    public let proposal: String
    public let proposalHash: String
    public let newContentHash: String
    public let procedureHash: String
    public let contractHash: String
    public let fixtureEvidenceHash: String
    public let executionEvidenceHash: String
    public let modelViewHash: String
    public let reviewer: String
    public let reviewedAtUtc: String
    public let obligations: Array<CkbSkillPreservationWitness>
    public init(draftHash: String, proposal: String, proposalHash: String, newContentHash: String,
        procedureHash: String, contractHash: String, fixtureEvidenceHash: String,
        executionEvidenceHash: String, modelViewHash: String, reviewer: String, reviewedAtUtc: String, obligations: Array<CkbSkillPreservationWitness>) {
        this.draftHash = draftHash; this.proposal = proposal; this.proposalHash = proposalHash
        this.newContentHash = newContentHash; this.procedureHash = procedureHash
        this.contractHash = contractHash; this.fixtureEvidenceHash = fixtureEvidenceHash
        this.executionEvidenceHash = executionEvidenceHash; this.modelViewHash = modelViewHash
        this.reviewer = reviewer; this.reviewedAtUtc = reviewedAtUtc; this.obligations = obligations
    }
}

func ckbPreservationWitnessesFromObject(object: JsonObject): Array<CkbSkillPreservationWitness> {
    let out = ArrayList<CkbSkillPreservationWitness>()
    for (item in object.get("obligations").getOrThrow().asArray().getItems()) {
        let row = item.asObject()
        if (row.getFields().size != 5) { throw IllegalArgumentException("skill_preservation_review_invalid") }
        out.add(CkbSkillPreservationWitness(ckbPreservationString(row, "obligationId"),
            ckbPreservationString(row, "status"), row.get("runeStart").getOrThrow().asInt().getValue(),
            row.get("runeCount").getOrThrow().asInt().getValue(), ckbPreservationString(row, "quote")))
    }
    out.toArray()
}

func ckbPreservationRenderWitnesses(values: Array<CkbSkillPreservationWitness>): String {
    let ids = ckbPreservationSortedIds(values.map({row => row.obligationId}))
    if (ids.size > 64) { throw IllegalArgumentException("skill_preservation_review_invalid") }
    let rows = ArrayList<String>()
    for (id in ids) { for (row in values) { if (row.obligationId == id) {
        if (row.status != "retained" || row.runeStart < 0 || row.runeCount < 1 ||
            !ckbPreservationText(row.evidenceQuote, maxBytes: 24576)) {
            throw IllegalArgumentException("skill_preservation_review_invalid")
        }
        rows.add("{\"obligationId\":${ckbPreservationJson(id)},\"status\":\"retained\"," +
            "\"runeStart\":${row.runeStart},\"runeCount\":${row.runeCount},\"quote\":${ckbPreservationJson(row.evidenceQuote)}}")
    } } }
    "[${ckbPreservationJoin(rows.toArray(), ",")}]"
}

public func renderCkbSkillPreservationReview(value: CkbSkillPreservationReview): String {
    for (hash in [value.draftHash, value.proposalHash, value.newContentHash, value.procedureHash,
        value.contractHash, value.fixtureEvidenceHash, value.executionEvidenceHash, value.modelViewHash]) {
        if (!ckbPreservationHash(hash)) { throw IllegalArgumentException("skill_preservation_review_invalid") }
    }
    if (!ckbPreservationSafeComponent(value.reviewer) || value.reviewedAtUtc.toRuneArray().size != 20 ||
        !value.reviewedAtUtc.endsWith("Z") || value.proposal.toArray().size > 32768) {
        throw IllegalArgumentException("skill_preservation_review_invalid")
    }
    try { _ = DateTime.parse(value.reviewedAtUtc) }
    catch (_: Exception) { throw IllegalArgumentException("skill_preservation_review_invalid") }
    let raw = "{\"schemaVersion\":\"teacher-skill-preservation-review-v1\",\"draftHash\":${ckbPreservationJson(value.draftHash)}," +
        "\"proposal\":${ckbPreservationJson(value.proposal)},\"proposalHash\":${ckbPreservationJson(value.proposalHash)}," +
        "\"newContentHash\":${ckbPreservationJson(value.newContentHash)},\"procedureHash\":${ckbPreservationJson(value.procedureHash)}," +
        "\"contractHash\":${ckbPreservationJson(value.contractHash)},\"fixtureEvidenceHash\":${ckbPreservationJson(value.fixtureEvidenceHash)}," +
        "\"executionEvidenceHash\":${ckbPreservationJson(value.executionEvidenceHash)},\"modelViewHash\":${ckbPreservationJson(value.modelViewHash)}," +
        "\"reviewer\":${ckbPreservationJson(value.reviewer)},\"reviewedAtUtc\":${ckbPreservationJson(value.reviewedAtUtc)}," +
        "\"obligations\":${ckbPreservationRenderWitnesses(value.obligations)}}"
    if (raw.toArray().size > 131072) { throw IllegalArgumentException("skill_preservation_payload_too_large") }
    raw
}

public func parseCkbSkillPreservationReview(raw: String): CkbSkillPreservationReview {
    if (raw.toArray().size > 131072) { throw IllegalArgumentException("skill_preservation_payload_too_large") }
    try {
        let object = JsonValue.fromStr(raw).asObject()
        if (object.getFields().size != 13 || ckbPreservationString(object, "schemaVersion") !=
            "teacher-skill-preservation-review-v1") { throw IllegalArgumentException("skill_preservation_review_invalid") }
        let value = CkbSkillPreservationReview(ckbPreservationString(object, "draftHash"),
            ckbPreservationString(object, "proposal"), ckbPreservationString(object, "proposalHash"),
            ckbPreservationString(object, "newContentHash"), ckbPreservationString(object, "procedureHash"),
            ckbPreservationString(object, "contractHash"), ckbPreservationString(object, "fixtureEvidenceHash"),
            ckbPreservationString(object, "executionEvidenceHash"), ckbPreservationString(object, "modelViewHash"),
            ckbPreservationString(object, "reviewer"), ckbPreservationString(object, "reviewedAtUtc"),
            ckbPreservationWitnessesFromObject(object))
        if (raw != renderCkbSkillPreservationReview(value)) { throw IllegalArgumentException("skill_preservation_review_invalid") }
        value
    } catch (e: IllegalArgumentException) {
        if (e.message.startsWith("skill_preservation_")) { throw e }
        throw IllegalArgumentException("malformed_json")
    } catch (_: Exception) { throw IllegalArgumentException("malformed_json") }
}

// Quote positions use Rune counts. Check subtraction before adding untrusted
// counts, so neither a byte split nor an Int64 overflow can escape this boundary.
public func validateCkbSkillPreservationReview(value: CkbSkillPreservationReview,
    contract: CkbSkillPreservationContract, procedure: String, newContentHash: String,
    fixtureEvidenceHash: String, executionEvidenceHash: String, modelViewHash: String, draftHash!: String = ""): Unit {
    _ = renderCkbSkillPreservationReview(value)
    if (value.contractHash != ckbSkillPreservationContractHash(contract) ||
        value.procedureHash != "sha256:${ckbPreservationStableHash(procedure)}" ||
        value.newContentHash != newContentHash || value.fixtureEvidenceHash != fixtureEvidenceHash ||
        value.executionEvidenceHash != executionEvidenceHash || value.modelViewHash != modelViewHash ||
        (!draftHash.isEmpty() && value.draftHash != draftHash)) {
        throw IllegalArgumentException("skill_preservation_review_mismatch")
    }
    let proposal = ckbPreservationParseProposal(value.proposal)
    if (proposal.lane != "skill" || proposal.content != procedure || proposal.proposalHash != value.proposalHash) {
        throw IllegalArgumentException("skill_preservation_review_mismatch")
    }
    let ids = ckbPreservationSortedIds(contract.obligations.map({row => row.obligationId}))
    if (ids != ckbPreservationSortedIds(value.obligations.map({row => row.obligationId}))) {
        throw IllegalArgumentException("skill_preservation_coverage_mismatch")
    }
    let runes = procedure.toRuneArray()
    for (row in value.obligations) {
        if (row.runeStart > runes.size || row.runeCount > runes.size - row.runeStart ||
            String(runes[row.runeStart..row.runeStart + row.runeCount]) != row.evidenceQuote) {
            throw IllegalArgumentException("skill_preservation_quote_mismatch")
        }
    }
}


func ckbPreservationStableHash(value: String): String {
    String(benchmarkGapSha256(value).toRuneArray()[7..])
}
func ckbPreservationJoin(values: Array<String>, separator: String): String {
    var out = ""
    for (i in 0..values.size) { if (i > 0) { out += separator }; out += values[i] }
    out
}
func ckbPreservationSafeComponent(value: String): Bool {
    if (value.toRuneArray().size > 96 || value.contains("..")) { return false }
    if (!ckbPreservationId(value)) { return false }
    for (rune in value.runes()) { if (rune >= r'A' && rune <= r'Z') { return false } }
    true
}
private func ckbPreservationEscape(value: String): String {
    value.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t")
}
private class CkbPreservationProposal {
    let lane: String; let title: String; let content: String; let scope: String; let proposalHash: String
    init(lane: String, title: String, content: String, scope: String, proposalHash: String) {
        this.lane = lane; this.title = title; this.content = content; this.scope = scope; this.proposalHash = proposalHash
    }
}
private func ckbPreservationParseProposal(raw: String): CkbPreservationProposal {
    if (raw.toArray().size > 32768) { throw IllegalArgumentException("skill_preservation_review_invalid") }
    let object = JsonValue.fromStr(raw).asObject()
    let lane = ckbPreservationString(object, "lane"); let title = ckbPreservationString(object, "title")
    let content = ckbPreservationString(object, "content"); let trigger = ckbPreservationString(object, "trigger")
    let scope = ckbPreservationString(object, "scope"); let proposalHash = ckbPreservationString(object, "proposalHash")
    let priority = object.get("priority").getOrThrow().asInt().getValue()
    if (object.getFields().size != 8 || ckbPreservationString(object, "schemaVersion") !=
        "teacher-failure-asset-generation-response-v1" || lane != "skill" || priority < 0 || priority > 1000 ||
        !ckbPreservationText(title, maxBytes: 8192) || !ckbPreservationText(content, maxBytes: 24576) ||
        !ckbPreservationText(trigger, maxBytes: 8192) || !ckbPreservationText(scope, maxBytes: 8192)) {
        throw IllegalArgumentException("skill_preservation_review_invalid")
    }
    let evidence = "{\"schemaVersion\":\"teacher-failure-asset-generation-response-v1\",\"lane\":\"skill\"," +
        "\"title\":\"${ckbPreservationEscape(title)}\",\"content\":\"${ckbPreservationEscape(content)}\"," +
        "\"trigger\":\"${ckbPreservationEscape(trigger)}\",\"scope\":\"${ckbPreservationEscape(scope)}\",\"priority\":${priority}}"
    let canonical = String(evidence.toRuneArray()[..evidence.toRuneArray().size - 1]) + ",\"proposalHash\":\"${benchmarkGapSha256(evidence)}\"}"
    if (proposalHash != benchmarkGapSha256(evidence) || raw != canonical) {
        throw IllegalArgumentException("skill_preservation_review_mismatch")
    }
    CkbPreservationProposal(lane, title, content, scope, proposalHash)
}

// Used at all existing operation admission points. Legacy readers retain their
// existing six-field handling; v2 is a strict canonical Skill replacement only.
func ckbSkillPreservationOperationObjectValid(object: JsonObject): Bool {
    try {
        let schema = ckbPreservationString(object, "schemaVersion")
        if (schema == "teacher-context-asset-operation-v1") { return object.getFields().size == 6 }
        if (schema != "teacher-context-asset-operation-v2" || object.getFields().size != 9 ||
            ckbPreservationString(object, "assetRole") != "skills" ||
            ckbPreservationString(object, "operation") != "replace" ||
            !ckbPreservationSafeComponent(ckbPreservationString(object, "assetId")) ||
            ckbPreservationString(object, "preservationPolicy") != "reviewed-semantic-v1") { return false }
        for (key in ["expectedOldHash", "newHash", "preservationContractHash", "preservationReviewHash"]) {
            if (!ckbPreservationHash(ckbPreservationString(object, key))) { return false }
        }
        true
    } catch (_: Exception) { false }
}
func ckbSkillPreservationOperationCanonical(object: JsonObject): String {
    "{\"schemaVersion\":\"teacher-context-asset-operation-v2\",\"assetRole\":\"skills\"," +
        "\"assetId\":${ckbPreservationJson(ckbPreservationString(object, "assetId"))},\"operation\":\"replace\"," +
        "\"expectedOldHash\":${ckbPreservationJson(ckbPreservationString(object, "expectedOldHash"))}," +
        "\"newHash\":${ckbPreservationJson(ckbPreservationString(object, "newHash"))},\"preservationPolicy\":\"reviewed-semantic-v1\"," +
        "\"preservationContractHash\":${ckbPreservationJson(ckbPreservationString(object, "preservationContractHash"))}," +
        "\"preservationReviewHash\":${ckbPreservationJson(ckbPreservationString(object, "preservationReviewHash"))}}"
}
func ckbSkillPreservationOperationSemantic(object: JsonObject): Bool {
    ckbPreservationString(object, "schemaVersion") == "teacher-context-asset-operation-v2"
}
private func ckbPreservationRead(path: Path): String {
    if (!exists(path) || FileInfo(path).isSymbolicLink() || !FileInfo(path).isRegular()) {
        throw IllegalArgumentException("skill_preservation_artifact_invalid")
    }
    let bytes = File.readFrom(path)
    if (bytes.size > 131072) { throw IllegalArgumentException("skill_preservation_payload_too_large") }
    try { String.fromUtf8(bytes) } catch (_: Exception) { throw IllegalArgumentException("invalid_response_encoding") }
}
private func ckbPreservationFile(files: Array<TeacherArtifactFile>, path: String): String {
    var found: ?String = None<String>
    for (file in files) { if (file.path == path) {
        if (found.isSome()) { throw IllegalArgumentException("skill_preservation_artifact_invalid") }
        found = Some(file.content)
    } }
    match (found) { case Some(value) => value
        case None => throw IllegalArgumentException("skill_preservation_artifact_invalid") }
}
private func ckbPreservationCollect(root: Path, relative: String, files: ArrayList<TeacherArtifactFile>): Unit {
    for (entry in Directory.readFrom(root)) {
        if (entry.isSymbolicLink()) { throw IllegalArgumentException("skill_preservation_artifact_invalid") }
        let path = "${relative}/${entry.name}"
        if (entry.isDirectory()) { ckbPreservationCollect(entry.path, path, files) }
        else if (entry.isRegular()) {
            let bytes = File.readFrom(entry.path)
            if (bytes.size > 1048576 || files.size >= 4096) { throw IllegalArgumentException("skill_preservation_payload_too_large") }
            let content = try { String.fromUtf8(bytes) } catch (_: Exception) { throw IllegalArgumentException("invalid_response_encoding") }
            files.add(TeacherArtifactFile(path, content))
        } else { throw IllegalArgumentException("skill_preservation_artifact_invalid") }
    }
}
private func ckbPreservationTreeHash(files: Array<TeacherArtifactFile>): String {
    let paths = files.map({file => file.path}); sort(paths)
    var inventory = ""
    for (path in paths) { inventory += "${ckbPreservationStableHash(ckbPreservationFile(files, path))}  ${path}\n" }
    benchmarkGapSha256(inventory)
}

func ckbValidateSkillPreservationDirectory(root: Path, candidate: CkbStudentSkillCandidate,
    operation: JsonObject): Unit {
    if (!ckbSkillPreservationOperationObjectValid(operation)) { throw IllegalArgumentException("candidate_operation_invalid") }
    let operationRaw = ckbPreservationRead(root.join("operation.json"))
    if (operationRaw != ckbSkillPreservationOperationCanonical(operation) + "\n") {
        throw IllegalArgumentException("candidate_operation_invalid")
    }
    let contractDisk = ckbPreservationRead(root.join("preservation-contract.json"))
    let reviewDisk = ckbPreservationRead(root.join("preservation-review.json"))
    if (contractDisk != contractDisk.trimAscii() + "\n" || reviewDisk != reviewDisk.trimAscii() + "\n" ||
        benchmarkGapSha256(contractDisk.trimAscii()) != ckbPreservationString(operation, "preservationContractHash") ||
        benchmarkGapSha256(reviewDisk.trimAscii()) != ckbPreservationString(operation, "preservationReviewHash")) {
        throw IllegalArgumentException("skill_preservation_review_mismatch")
    }
    let contract = parseCkbSkillPreservationContract(contractDisk.trimAscii())
    let review = parseCkbSkillPreservationReview(reviewDisk.trimAscii())
    let executions = ArrayList<TeacherArtifactFile>()
    ckbPreservationCollect(root.join("executions"), "${candidate.id}/executions", executions)
    let fixtureIds = ArrayList<String>()
    for (file in executions) { if (file.path.endsWith("/fixture.json")) {
        fixtureIds.add(ckbPreservationString(JsonValue.fromStr(file.content.trimAscii()).asObject(), "fixtureId"))
    } }
    if (contract.assetId != candidate.id || contract.expectedOldHash != ckbPreservationString(operation, "expectedOldHash") ||
        ckbPreservationSortedIds(contract.fixtureIds) != ckbPreservationSortedIds(fixtureIds.toArray())) {
        throw IllegalArgumentException("skill_preservation_fixture_mismatch")
    }
    let proposal = ckbPreservationParseProposal(review.proposal)
    if (proposal.title != candidate.title || proposal.scope != candidate.applicability) {
        throw IllegalArgumentException("candidate_replace_preservation_invalid")
    }
    validateCkbSkillPreservationReview(review, contract, candidate.procedure, candidate.candidateContentHash,
        candidate.testEvidenceHash, ckbPreservationTreeHash(executions.toArray()), review.modelViewHash)
}

func ckbValidateSkillPreservationCandidate(candidate: TeacherContextCandidateSetV2): Unit {
    for (file in candidate.skills.files) { if (file.path.endsWith("/operation.json")) {
        let operation = JsonValue.fromStr(file.content.trimAscii()).asObject()
        if (!ckbSkillPreservationOperationObjectValid(operation)) { throw IllegalArgumentException("candidate_operation_invalid") }
        if (!ckbSkillPreservationOperationSemantic(operation)) { continue }
        let id = ckbPreservationString(operation, "assetId")
        let contract = parseCkbSkillPreservationContract(ckbPreservationFile(candidate.skills.files,
            "${id}/preservation-contract.json").trimAscii())
        let review = parseCkbSkillPreservationReview(ckbPreservationFile(candidate.skills.files,
            "${id}/preservation-review.json").trimAscii())
        if (candidate.baseCompositeHash == "none" || contract.baseCompositeHash != candidate.baseCompositeHash ||
            review.modelViewHash != candidate.skills.hash || candidate.skills.lineage != "humaneval_164_derived") {
            throw IllegalArgumentException("skill_preservation_baseline_mismatch")
        }
    } }
}

func ckbValidateSkillPreservationImport(files: Array<TeacherArtifactFile>, updated: CkbStudentSkillCandidate,
    old: CkbStudentSkillCandidate, baseCompositeHash: String): Unit {
    let raw = ckbPreservationFile(files, "${updated.id}/operation.json").trimAscii()
    let operation = JsonValue.fromStr(raw).asObject()
    if (!ckbSkillPreservationOperationSemantic(operation)) { return }
    let contract = parseCkbSkillPreservationContract(ckbPreservationFile(files,
        "${updated.id}/preservation-contract.json").trimAscii())
    if (contract.assetId != old.id || contract.expectedOldHash != old.candidateContentHash ||
        contract.baseCompositeHash != baseCompositeHash || contract.baselineProcedureHash != benchmarkGapSha256(old.procedure) ||
        updated.title != old.title || updated.applicability != old.applicability) {
        throw IllegalArgumentException("skill_preservation_baseline_mismatch")
    }
}
