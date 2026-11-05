package cangjie_community_knowledge_base_test

import std.collection.*
import std.fs.*
import std.sort.*
import std.time.*
import stdx.encoding.json.*

// This contract records reviewer-owned coverage. Hashes and fixtures bind that
// review to one baseline; they do not infer equivalence of natural-language text.
public class CkbRulePreservationObligation {
    public let obligationId: String
    public let kind: String
    public let requirement: String
    public let fixtureIds: Array<String>
    public init(obligationId: String, kind: String, requirement: String, fixtureIds: Array<String>) {
        this.obligationId = obligationId; this.kind = kind
        this.requirement = requirement; this.fixtureIds = fixtureIds
    }
}

public class CkbRulePreservationContract {
    public let assetId: String
    public let baseCompositeHash: String
    public let expectedOldHash: String
    public let baselineBodyHash: String
    public let coverageReviewer: String
    public let fullBaselineReviewed: Bool
    public let legacyObligationIds: Array<String>
    public let fixtureIds: Array<String>
    public let obligations: Array<CkbRulePreservationObligation>
    public init(assetId: String, baseCompositeHash: String, expectedOldHash: String,
        baselineBodyHash: String, coverageReviewer: String, fullBaselineReviewed: Bool,
        legacyObligationIds: Array<String>, fixtureIds: Array<String>,
        obligations: Array<CkbRulePreservationObligation>) {
        this.assetId = assetId; this.baseCompositeHash = baseCompositeHash
        this.expectedOldHash = expectedOldHash; this.baselineBodyHash = baselineBodyHash
        this.coverageReviewer = coverageReviewer; this.fullBaselineReviewed = fullBaselineReviewed
        this.legacyObligationIds = legacyObligationIds; this.fixtureIds = fixtureIds
        this.obligations = obligations
    }
}

// Share the existing generic ID validator without changing Skill diagnostics.
private func ckbRulePreservationSortedIds(values: Array<String>): Array<String> {
    try { ckbPreservationSortedIds(values) }
    catch (_: IllegalArgumentException) {
        throw IllegalArgumentException("rule_preservation_contract_invalid")
    }
}

public func renderCkbRulePreservationContract(value: CkbRulePreservationContract): String {
    if (!ckbPreservationSafeComponent(value.assetId) ||
        !ckbPreservationHash(value.baseCompositeHash) ||
        !ckbPreservationHash(value.expectedOldHash) ||
        !ckbPreservationHash(value.baselineBodyHash) ||
        !ckbPreservationSafeComponent(value.coverageReviewer) || !value.fullBaselineReviewed ||
        value.obligations.isEmpty() || value.obligations.size > 64) {
        throw IllegalArgumentException("rule_preservation_contract_invalid")
    }
    let legacy = ckbRulePreservationSortedIds(value.legacyObligationIds)
    let fixtures = ckbRulePreservationSortedIds(value.fixtureIds)
    let ids = ckbRulePreservationSortedIds(value.obligations.map({row => row.obligationId}))
    let rows = ArrayList<String>(); let actualLegacy = ArrayList<String>()
    let usedFixtures = HashSet<String>()
    for (id in ids) { for (row in value.obligations) { if (row.obligationId == id) {
        if (!["legacy", "new"].contains(row.kind) || !ckbPreservationText(row.requirement)) {
            throw IllegalArgumentException("rule_preservation_contract_invalid")
        }
        let rowFixtures = ckbRulePreservationSortedIds(row.fixtureIds)
        for (fixture in rowFixtures) {
            if (!fixtures.contains(fixture)) { throw IllegalArgumentException("rule_preservation_fixture_mismatch") }
            usedFixtures.add(fixture)
        }
        if (row.kind == "legacy") { actualLegacy.add(id) }
        rows.add("{\"obligationId\":${ckbPreservationJson(id)},\"kind\":${ckbPreservationJson(row.kind)}," +
            "\"requirement\":${ckbPreservationJson(row.requirement)},\"fixtureIds\":${ckbPreservationJsonIds(rowFixtures)}}")
    } } }
    if (actualLegacy.toArray() != legacy || usedFixtures.size != fixtures.size) {
        throw IllegalArgumentException("rule_preservation_contract_invalid")
    }
    let canonical = "{\"schemaVersion\":\"teacher-rule-preservation-contract-v1\",\"assetId\":${ckbPreservationJson(value.assetId)}," +
        "\"baseCompositeHash\":${ckbPreservationJson(value.baseCompositeHash)}," +
        "\"expectedOldHash\":${ckbPreservationJson(value.expectedOldHash)}," +
        "\"baselineBodyHash\":${ckbPreservationJson(value.baselineBodyHash)}," +
        "\"coverageReviewer\":${ckbPreservationJson(value.coverageReviewer)},\"fullBaselineReviewed\":true," +
        "\"legacyObligationIds\":${ckbPreservationJsonIds(legacy)}," +
        "\"fixtureIds\":${ckbPreservationJsonIds(fixtures)},\"obligations\":[${ckbPreservationJoin(rows.toArray(), ",")}]}"
    if (canonical.toArray().size > 131072) { throw IllegalArgumentException("rule_preservation_payload_too_large") }
    canonical
}

public func parseCkbRulePreservationContract(raw: String): CkbRulePreservationContract {
    if (raw.toArray().size > 131072) { throw IllegalArgumentException("rule_preservation_payload_too_large") }
    try {
        let value = ckbRulePreservationContractFromObject(JsonValue.fromStr(raw).asObject())
        if (raw != renderCkbRulePreservationContract(value)) {
            throw IllegalArgumentException("rule_preservation_contract_invalid")
        }
        value
    } catch (e: IllegalArgumentException) {
        if (e.message.startsWith("rule_preservation_")) { throw e }
        throw IllegalArgumentException("malformed_json")
    }
    catch (_: Exception) { throw IllegalArgumentException("malformed_json") }
}

func ckbRulePreservationContractFromObject(object: JsonObject): CkbRulePreservationContract {
        if (object.getFields().size != 10 || ckbPreservationString(object, "schemaVersion") !=
            "teacher-rule-preservation-contract-v1") { throw IllegalArgumentException("rule_preservation_contract_invalid") }
        let rows = ArrayList<CkbRulePreservationObligation>()
        for (item in object.get("obligations").getOrThrow().asArray().getItems()) {
            let row = item.asObject()
            if (row.getFields().size != 4) { throw IllegalArgumentException("rule_preservation_contract_invalid") }
            rows.add(CkbRulePreservationObligation(ckbPreservationString(row, "obligationId"),
                ckbPreservationString(row, "kind"), ckbPreservationString(row, "requirement"),
                ckbPreservationStrings(row, "fixtureIds")))
        }
        return CkbRulePreservationContract(ckbPreservationString(object, "assetId"),
            ckbPreservationString(object, "baseCompositeHash"), ckbPreservationString(object, "expectedOldHash"),
            ckbPreservationString(object, "baselineBodyHash"), ckbPreservationString(object, "coverageReviewer"),
            object.get("fullBaselineReviewed").getOrThrow().asBool().getValue(),
            ckbPreservationStrings(object, "legacyObligationIds"), ckbPreservationStrings(object, "fixtureIds"), rows.toArray())
}

public func ckbRulePreservationContractHash(value: CkbRulePreservationContract): String {
    "sha256:${ckbPreservationStableHash(renderCkbRulePreservationContract(value))}"
}

public func parseCkbRulePreservationContractBytes(bytes: Array<UInt8>): CkbRulePreservationContract {
    if (bytes.size > 131072) { throw IllegalArgumentException("rule_preservation_payload_too_large") }
    let raw = try { String.fromUtf8(bytes) } catch (_: Exception) {
        throw IllegalArgumentException("invalid_response_encoding")
    }
    parseCkbRulePreservationContract(raw)
}

private func ckbRuleReviewSortedIds(values: Array<String>): Array<String> {
    try { ckbPreservationSortedIds(values) }
    catch (_: IllegalArgumentException) { throw IllegalArgumentException("rule_preservation_review_invalid") }
}

public class CkbRulePreservationWitness {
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

public class CkbRulePreservationReview {
    public let draftHash: String
    public let proposal: String
    public let proposalHash: String
    public let newContentHash: String
    public let bodyHash: String
    public let contractHash: String
    public let fixtureEvidenceHash: String
    public let executionEvidenceHash: String
    public let modelViewHash: String
    public let reviewer: String
    public let reviewedAtUtc: String
    public let obligations: Array<CkbRulePreservationWitness>
    public init(draftHash: String, proposal: String, proposalHash: String, newContentHash: String,
        bodyHash: String, contractHash: String, fixtureEvidenceHash: String,
        executionEvidenceHash: String, modelViewHash: String, reviewer: String, reviewedAtUtc: String, obligations: Array<CkbRulePreservationWitness>) {
        this.draftHash = draftHash; this.proposal = proposal; this.proposalHash = proposalHash
        this.newContentHash = newContentHash; this.bodyHash = bodyHash
        this.contractHash = contractHash; this.fixtureEvidenceHash = fixtureEvidenceHash
        this.executionEvidenceHash = executionEvidenceHash; this.modelViewHash = modelViewHash
        this.reviewer = reviewer; this.reviewedAtUtc = reviewedAtUtc; this.obligations = obligations
    }
}

func ckbRuleReviewWitnessesFromObject(object: JsonObject): Array<CkbRulePreservationWitness> {
    let out = ArrayList<CkbRulePreservationWitness>()
    for (item in object.get("obligations").getOrThrow().asArray().getItems()) {
        let row = item.asObject()
        if (row.getFields().size != 5) { throw IllegalArgumentException("rule_preservation_review_invalid") }
        out.add(CkbRulePreservationWitness(ckbPreservationString(row, "obligationId"),
            ckbPreservationString(row, "status"), row.get("runeStart").getOrThrow().asInt().getValue(),
            row.get("runeCount").getOrThrow().asInt().getValue(), ckbPreservationString(row, "quote")))
    }
    out.toArray()
}

func ckbRuleReviewRenderWitnesses(values: Array<CkbRulePreservationWitness>): String {
    let ids = ckbRuleReviewSortedIds(values.map({row => row.obligationId}))
    if (ids.size > 64) { throw IllegalArgumentException("rule_preservation_review_invalid") }
    let rows = ArrayList<String>()
    for (id in ids) { for (row in values) { if (row.obligationId == id) {
        if (row.status != "retained" || row.runeStart < 0 || row.runeCount < 1 ||
            !ckbPreservationText(row.evidenceQuote, maxBytes: 24576)) {
            throw IllegalArgumentException("rule_preservation_review_invalid")
        }
        rows.add("{\"obligationId\":${ckbPreservationJson(id)},\"status\":\"retained\"," +
            "\"runeStart\":${row.runeStart},\"runeCount\":${row.runeCount},\"quote\":${ckbPreservationJson(row.evidenceQuote)}}")
    } } }
    "[${ckbPreservationJoin(rows.toArray(), ",")}]"
}

public func renderCkbRulePreservationReview(value: CkbRulePreservationReview): String {
    for (hash in [value.draftHash, value.proposalHash, value.newContentHash, value.bodyHash,
        value.contractHash, value.fixtureEvidenceHash, value.executionEvidenceHash, value.modelViewHash]) {
        if (!ckbPreservationHash(hash)) { throw IllegalArgumentException("rule_preservation_review_invalid") }
    }
    if (!ckbPreservationSafeComponent(value.reviewer) || value.reviewedAtUtc.toRuneArray().size != 20 ||
        !value.reviewedAtUtc.endsWith("Z") || value.proposal.toArray().size > 32768) {
        throw IllegalArgumentException("rule_preservation_review_invalid")
    }
    try { _ = DateTime.parse(value.reviewedAtUtc) }
    catch (_: Exception) { throw IllegalArgumentException("rule_preservation_review_invalid") }
    let raw = "{\"schemaVersion\":\"teacher-rule-preservation-review-v1\",\"draftHash\":${ckbPreservationJson(value.draftHash)}," +
        "\"proposal\":${ckbPreservationJson(value.proposal)},\"proposalHash\":${ckbPreservationJson(value.proposalHash)}," +
        "\"newContentHash\":${ckbPreservationJson(value.newContentHash)},\"bodyHash\":${ckbPreservationJson(value.bodyHash)}," +
        "\"contractHash\":${ckbPreservationJson(value.contractHash)},\"fixtureEvidenceHash\":${ckbPreservationJson(value.fixtureEvidenceHash)}," +
        "\"executionEvidenceHash\":${ckbPreservationJson(value.executionEvidenceHash)},\"modelViewHash\":${ckbPreservationJson(value.modelViewHash)}," +
        "\"reviewer\":${ckbPreservationJson(value.reviewer)},\"reviewedAtUtc\":${ckbPreservationJson(value.reviewedAtUtc)}," +
        "\"obligations\":${ckbRuleReviewRenderWitnesses(value.obligations)}}"
    if (raw.toArray().size > 131072) { throw IllegalArgumentException("rule_preservation_payload_too_large") }
    raw
}

public func parseCkbRulePreservationReview(raw: String): CkbRulePreservationReview {
    if (raw.toArray().size > 131072) { throw IllegalArgumentException("rule_preservation_payload_too_large") }
    try {
        let object = JsonValue.fromStr(raw).asObject()
        if (object.getFields().size != 13 || ckbPreservationString(object, "schemaVersion") !=
            "teacher-rule-preservation-review-v1") { throw IllegalArgumentException("rule_preservation_review_invalid") }
        let value = CkbRulePreservationReview(ckbPreservationString(object, "draftHash"),
            ckbPreservationString(object, "proposal"), ckbPreservationString(object, "proposalHash"),
            ckbPreservationString(object, "newContentHash"), ckbPreservationString(object, "bodyHash"),
            ckbPreservationString(object, "contractHash"), ckbPreservationString(object, "fixtureEvidenceHash"),
            ckbPreservationString(object, "executionEvidenceHash"), ckbPreservationString(object, "modelViewHash"),
            ckbPreservationString(object, "reviewer"), ckbPreservationString(object, "reviewedAtUtc"),
            ckbRuleReviewWitnessesFromObject(object))
        if (raw != renderCkbRulePreservationReview(value)) { throw IllegalArgumentException("rule_preservation_review_invalid") }
        value
    } catch (e: IllegalArgumentException) {
        if (e.message.startsWith("rule_preservation_")) { throw e }
        throw IllegalArgumentException("malformed_json")
    } catch (_: Exception) { throw IllegalArgumentException("malformed_json") }
}

// Quote positions use Rune counts. Check subtraction before adding untrusted
// counts, so neither a byte split nor an Int64 overflow can escape this boundary.
public func validateCkbRulePreservationReview(value: CkbRulePreservationReview,
    contract: CkbRulePreservationContract, body: String, newContentHash: String,
    fixtureEvidenceHash: String, executionEvidenceHash: String, modelViewHash: String, draftHash!: String = ""): Unit {
    _ = renderCkbRulePreservationReview(value)
    if (value.contractHash != ckbRulePreservationContractHash(contract) ||
        value.bodyHash != "sha256:${ckbPreservationStableHash(body)}" ||
        value.newContentHash != newContentHash || value.fixtureEvidenceHash != fixtureEvidenceHash ||
        value.executionEvidenceHash != executionEvidenceHash || value.modelViewHash != modelViewHash ||
        (!draftHash.isEmpty() && value.draftHash != draftHash)) {
        throw IllegalArgumentException("rule_preservation_review_mismatch")
    }
    let proposal = ckbRulePreservationParseProposal(value.proposal)
    if (proposal.lane != "rules" || proposal.content != body || proposal.proposalHash != value.proposalHash) {
        throw IllegalArgumentException("rule_preservation_review_mismatch")
    }
    let ids = ckbRuleReviewSortedIds(contract.obligations.map({row => row.obligationId}))
    if (ids != ckbRuleReviewSortedIds(value.obligations.map({row => row.obligationId}))) {
        throw IllegalArgumentException("rule_preservation_coverage_mismatch")
    }
    let runes = body.toRuneArray()
    for (row in value.obligations) {
        if (row.runeStart > runes.size || row.runeCount > runes.size - row.runeStart ||
            String(runes[row.runeStart..row.runeStart + row.runeCount]) != row.evidenceQuote) {
            throw IllegalArgumentException("rule_preservation_quote_mismatch")
        }
    }
}

public func parseCkbRulePreservationReviewBytes(bytes: Array<UInt8>): CkbRulePreservationReview {
    if (bytes.size > 131072) { throw IllegalArgumentException("rule_preservation_payload_too_large") }
    let raw = try { String.fromUtf8(bytes) } catch (_: Exception) { throw IllegalArgumentException("invalid_response_encoding") }
    parseCkbRulePreservationReview(raw)
}

// Rule proposals retain the complete metadata; Skill proposal types are not
// admissible here, even when the content happens to be identical.
private class CkbRulePreservationProposal {
    let lane: String; let title: String; let content: String; let trigger: String
    let scope: String; let priority: Int64; let proposalHash: String
    init(title: String, content: String, trigger: String, scope: String, priority: Int64, proposalHash: String) {
        this.lane = "rules"; this.title = title; this.content = content; this.trigger = trigger
        this.scope = scope; this.priority = priority; this.proposalHash = proposalHash
    }
}
private func ckbRulePreservationParseProposal(raw: String): CkbRulePreservationProposal {
    if (raw.toArray().size > 32768) { throw IllegalArgumentException("rule_preservation_review_invalid") }
    let object = JsonValue.fromStr(raw).asObject()
    let title = ckbPreservationString(object, "title"); let content = ckbPreservationString(object, "content")
    let trigger = ckbPreservationString(object, "trigger"); let scope = ckbPreservationString(object, "scope")
    let priority = object.get("priority").getOrThrow().asInt().getValue()
    let proposalHash = ckbPreservationString(object, "proposalHash")
    if (object.getFields().size != 8 || ckbPreservationString(object, "schemaVersion") !=
        "teacher-failure-asset-generation-response-v1" || ckbPreservationString(object, "lane") != "rules" ||
        priority < 0 || priority > 1000 || !ckbPreservationText(title, maxBytes: 8192) ||
        !ckbPreservationText(content, maxBytes: 24576) || !ckbPreservationText(trigger, maxBytes: 8192) ||
        !ckbPreservationText(scope, maxBytes: 8192)) {
        throw IllegalArgumentException("rule_preservation_review_invalid")
    }
    let evidence = "{\"schemaVersion\":\"teacher-failure-asset-generation-response-v1\",\"lane\":\"rules\"," +
        "\"title\":${ckbPreservationJson(title)},\"content\":${ckbPreservationJson(content)}," +
        "\"trigger\":${ckbPreservationJson(trigger)},\"scope\":${ckbPreservationJson(scope)},\"priority\":${priority}}"
    let runes = evidence.toRuneArray()
    let canonical = String(runes[..runes.size - 1]) + ",\"proposalHash\":${ckbPreservationJson(benchmarkGapSha256(evidence))}}"
    if (proposalHash != benchmarkGapSha256(evidence) || raw != canonical) {
        throw IllegalArgumentException("rule_preservation_review_mismatch")
    }
    CkbRulePreservationProposal(title, content, trigger, scope, priority, proposalHash)
}

func ckbRulePreservationOperationSemantic(object: JsonObject): Bool {
    ckbPreservationString(object, "schemaVersion") == "teacher-context-asset-operation-v3"
}
func ckbRulePreservationOperationObjectValid(object: JsonObject): Bool {
    try {
        let schema = ckbPreservationString(object, "schemaVersion")
        if (schema == "teacher-context-asset-operation-v1") { return object.getFields().size == 6 }
        if (schema != "teacher-context-asset-operation-v3" || object.getFields().size != 9 ||
            ckbPreservationString(object, "assetRole") != "rules" ||
            ckbPreservationString(object, "operation") != "replace" ||
            !ckbPreservationSafeComponent(ckbPreservationString(object, "assetId")) ||
            ckbPreservationString(object, "preservationPolicy") != "reviewed-rule-semantic-v1") { return false }
        for (key in ["expectedOldHash", "newHash", "preservationContractHash", "preservationReviewHash"]) {
            if (!ckbPreservationHash(ckbPreservationString(object, key))) { return false }
        }
        true
    } catch (_: Exception) { false }
}
func ckbRulePreservationOperationCanonical(object: JsonObject): String {
    "{\"schemaVersion\":\"teacher-context-asset-operation-v3\",\"assetRole\":\"rules\"," +
        "\"assetId\":${ckbPreservationJson(ckbPreservationString(object, "assetId"))},\"operation\":\"replace\"," +
        "\"expectedOldHash\":${ckbPreservationJson(ckbPreservationString(object, "expectedOldHash"))}," +
        "\"newHash\":${ckbPreservationJson(ckbPreservationString(object, "newHash"))},\"preservationPolicy\":\"reviewed-rule-semantic-v1\"," +
        "\"preservationContractHash\":${ckbPreservationJson(ckbPreservationString(object, "preservationContractHash"))}," +
        "\"preservationReviewHash\":${ckbPreservationJson(ckbPreservationString(object, "preservationReviewHash"))}}"
}
func ckbContextPreservationOperationObjectValid(object: JsonObject, role: String): Bool {
    if (role == "rules") { return ckbRulePreservationOperationObjectValid(object) }
    if (role == "skills") { return ckbSkillPreservationOperationObjectValid(object) }
    false
}
private func ckbRulePreservationRead(path: Path): String {
    if (!exists(path) || FileInfo(path).isSymbolicLink() || !FileInfo(path).isRegular()) {
        throw IllegalArgumentException("rule_preservation_artifact_invalid")
    }
    let bytes = File.readFrom(path)
    if (bytes.size > 131072) { throw IllegalArgumentException("rule_preservation_payload_too_large") }
    try { String.fromUtf8(bytes) } catch (_: Exception) { throw IllegalArgumentException("invalid_response_encoding") }
}
func ckbRulePreservationReadOperation(root: Path): String {
    ckbRulePreservationRead(root.join("operation.json")).trimAscii()
}
private func ckbRulePreservationFile(files: Array<TeacherArtifactFile>, path: String): String {
    var found: ?String = None<String>
    for (file in files) { if (file.path == path) {
        if (found.isSome()) { throw IllegalArgumentException("rule_preservation_artifact_invalid") }
        found = Some(file.content)
    } }
    match (found) { case Some(value) => value
        case None => throw IllegalArgumentException("rule_preservation_artifact_invalid") }
}
private func ckbRulePreservationCollect(root: Path, relative: String, files: ArrayList<TeacherArtifactFile>): Unit {
    if (!exists(root) || FileInfo(root).isSymbolicLink() || !FileInfo(root).isDirectory()) {
        throw IllegalArgumentException("rule_preservation_artifact_invalid")
    }
    for (entry in Directory.readFrom(root)) {
        if (entry.isSymbolicLink()) { throw IllegalArgumentException("rule_preservation_artifact_invalid") }
        let path = "${relative}/${entry.name}"
        if (entry.isDirectory()) { ckbRulePreservationCollect(entry.path, path, files) }
        else if (entry.isRegular()) {
            let bytes = File.readFrom(entry.path)
            if (bytes.size > 1048576 || files.size >= 4096) { throw IllegalArgumentException("rule_preservation_payload_too_large") }
            let content = try { String.fromUtf8(bytes) } catch (_: Exception) { throw IllegalArgumentException("invalid_response_encoding") }
            files.add(TeacherArtifactFile(path, content))
        } else { throw IllegalArgumentException("rule_preservation_artifact_invalid") }
    }
}
private func ckbRulePreservationTreeHash(files: Array<TeacherArtifactFile>): String {
    let paths = files.map({file => file.path}); sort(paths)
    var inventory = ""
    for (path in paths) { inventory += "${ckbPreservationStableHash(ckbRulePreservationFile(files, path))}  ${path}\n" }
    benchmarkGapSha256(inventory)
}

func ckbValidateRulePreservationDirectory(root: Path, candidate: CkbStudentRuleCandidate,
    operation: JsonObject): Unit {
    if (!ckbRulePreservationOperationObjectValid(operation) ||
        ckbRulePreservationRead(root.join("operation.json")) != ckbRulePreservationOperationCanonical(operation) + "\n") {
        throw IllegalArgumentException("candidate_operation_invalid")
    }
    let contractDisk = ckbRulePreservationRead(root.join("preservation-contract.json"))
    let reviewDisk = ckbRulePreservationRead(root.join("preservation-review.json"))
    if (contractDisk != contractDisk.trimAscii() + "\n" || reviewDisk != reviewDisk.trimAscii() + "\n" ||
        benchmarkGapSha256(contractDisk.trimAscii()) != ckbPreservationString(operation, "preservationContractHash") ||
        benchmarkGapSha256(reviewDisk.trimAscii()) != ckbPreservationString(operation, "preservationReviewHash")) {
        throw IllegalArgumentException("rule_preservation_review_mismatch")
    }
    let contract = parseCkbRulePreservationContract(contractDisk.trimAscii())
    let review = parseCkbRulePreservationReview(reviewDisk.trimAscii())
    let executions = ArrayList<TeacherArtifactFile>()
    ckbRulePreservationCollect(root.join("tests"), "${candidate.ruleId}/tests", executions)
    let fixtures = ArrayList<TeacherArtifactFile>(); let ids = ArrayList<String>()
    for (file in executions) { if (file.path.endsWith("/fixture.json")) {
        fixtures.add(file)
        ids.add(ckbPreservationString(JsonValue.fromStr(file.content.trimAscii()).asObject(), "fixtureId"))
    } }
    if (contract.assetId != candidate.ruleId || contract.expectedOldHash != ckbPreservationString(operation, "expectedOldHash") ||
        ckbRulePreservationSortedIds(contract.fixtureIds) != ckbRulePreservationSortedIds(ids.toArray())) {
        throw IllegalArgumentException("rule_preservation_fixture_mismatch")
    }
    let proposal = ckbRulePreservationParseProposal(review.proposal)
    if (proposal.title != candidate.title || proposal.trigger != candidate.trigger ||
        proposal.scope != candidate.scope || proposal.priority != candidate.priority) {
        throw IllegalArgumentException("candidate_replace_preservation_invalid")
    }
    validateCkbRulePreservationReview(review, contract, candidate.body, candidate.canonicalHash,
        ckbRulePreservationTreeHash(fixtures.toArray()), ckbRulePreservationTreeHash(executions.toArray()), review.modelViewHash)
}

func ckbValidateRulePreservationCandidate(candidate: TeacherContextCandidateSetV2): Unit {
    for (file in candidate.rules.files) { if (file.path.endsWith("/operation.json")) {
        let operation = JsonValue.fromStr(file.content.trimAscii()).asObject()
        if (!ckbRulePreservationOperationObjectValid(operation)) { throw IllegalArgumentException("candidate_operation_invalid") }
        if (!ckbRulePreservationOperationSemantic(operation)) { continue }
        let id = ckbPreservationString(operation, "assetId")
        let contract = parseCkbRulePreservationContract(ckbRulePreservationFile(candidate.rules.files,
            "${id}/preservation-contract.json").trimAscii())
        let review = parseCkbRulePreservationReview(ckbRulePreservationFile(candidate.rules.files,
            "${id}/preservation-review.json").trimAscii())
        if (candidate.baseCompositeHash == "none" || contract.baseCompositeHash != candidate.baseCompositeHash ||
            review.modelViewHash != candidate.rules.hash || candidate.rules.lineage != "humaneval_164_derived") {
            throw IllegalArgumentException("rule_preservation_baseline_mismatch")
        }
    } }
}

func ckbValidateRulePreservationImport(files: Array<TeacherArtifactFile>, updated: CkbStudentRuleCandidate,
    old: CkbStudentRuleCandidate, baseCompositeHash: String): Unit {
    let operation = JsonValue.fromStr(ckbRulePreservationFile(files, "${updated.ruleId}/operation.json").trimAscii()).asObject()
    if (!ckbRulePreservationOperationSemantic(operation)) { return }
    let contract = parseCkbRulePreservationContract(ckbRulePreservationFile(files,
        "${updated.ruleId}/preservation-contract.json").trimAscii())
    if (contract.assetId != old.ruleId || contract.expectedOldHash != old.canonicalHash ||
        contract.baseCompositeHash != baseCompositeHash || contract.baselineBodyHash != benchmarkGapSha256(old.body)) {
        throw IllegalArgumentException("rule_preservation_baseline_mismatch")
    }
    if (updated.title != old.title || updated.trigger != old.trigger || updated.scope != old.scope ||
        updated.priority != old.priority || updated.conceptId != old.conceptId) {
        throw IllegalArgumentException("candidate_replace_preservation_invalid")
    }
}
