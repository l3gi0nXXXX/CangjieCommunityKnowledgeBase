public package cangjie_community_knowledge_base_test

import std.collection.{ArrayList, HashMap, HashSet}
import std.convert.Parsable
import std.fs.{Directory, File, FileInfo, Path, canonicalize, exists, remove}
import std.process.launch
import std.sort.*
import stdx.crypto.digest.SHA256
import stdx.encoding.json.*

public class CangjieEvalFailureTriageResult {
    public var ok: Bool = false
    public var category: String = "invalid_input"
    public var route: String = "protocol"
    public var diagnostic: String = "malformed_json"
    public var evidenceHash: String = ""
    public init() {}
}

public class CangjieEvalKnowledgeGapConfirmation {
    public var confirmed: Bool = false
    public var diagnostic: String = "knowledge_gap_not_confirmed"
    public var category: String = ""
    public var route: String = ""
    public var firstCategory: String = ""
    public var secondCategory: String = ""
    public var nonKnowledgeRouteConsensus: Bool = false
    public var evidenceHash: String = ""
    public init() {}
}

public class CangjieEvalDevelopmentCaseClosure {
    public var caseId: String = ""
    public var developmentPass: Bool = false
    public var category: String = "invalid_input"
    public var route: String = "protocol"
    public var knowledgeGapConfirmed: Bool = false
    public var confirmationEvidenceHash: String = ""
    public var classifierFirstCategory: String = ""
    public var classifierSecondCategory: String = ""
    public var nonKnowledgeRouteConfirmed: Bool = false
    public var routeEvidenceHash: String = ""
    public init() {}
}

public class CangjieEvalDevelopmentClosureInput {
    public var caseResultJson: String = ""
    public var resultEvidenceJson: String = ""
    public var firstClassifierJson: String = ""
    public var secondClassifierJson: String = ""
    public var taskText: String = ""
    public var failureSummary: String = ""
    public var gapCode: String = "G-STRING"
    public var interfaceId: String = "KI-02"
    public var contentFamily: String = "KC-02"
    public var targetVersion: String = "1.0.0"
    public init() {}
}

public class CangjieEvalDevelopmentClosureResult {
    public var ok: Bool = true
    public var developmentClosureJson: String = ""
    public var authoritativeGapJsonl: String = ""
    public var knowledgeGapCount: Int64 = 0
    public var pendingClassifierCount: Int64 = 0
    public var diagnostics: ArrayList<String> = ArrayList<String>()
    public init() {}
}

public class CkbDevelopmentProjectionAggregateResult {
    public var ok: Bool = false
    public var diagnostic: String = "not_run"
    public var developmentClosurePath: String = ""
    public var sourceEvidencePath: String = ""
    public var sourceManifestHash: String = ""
    public var datasetVersion: String = ""
    public var caseCount: Int64 = 0
    public init() {}
}

private class CkbDpaSourceCase {
    var caseId: String = ""
    var runId: String = ""
    var sourceDatasetVersion: String = ""
    var answerHash: String = ""
    var solution: String = ""
    var evidenceHash: String = ""
    init() {}
}

private class CkbDpaCandidate {
    var caseId: String = ""
    var caseRoot: String = ""
    var row: String = ""
    init() {}
}

private let CKB_DPA_SCHEMA = "ckb-development-projection-source-v1"
private let CKB_DPA_GROUP = "D-ckb-mcp-http"

private func ckbDpaArtifactNames(): Array<String> {
    ["case-result.json", "answer-freeze.json", "frozen-completion/solution.cj",
        "generation-evidence.json", "attempt-evidence.json",
        "claude-attempts.jsonl", "protocol-audit.json",
        "base-test-result.json", "plus-test-result.json"]
}

private func ckbDpaNibble(value: UInt8): String {
    if (value < UInt8(10)) { return "${value}" }
    if (value == UInt8(10)) { return "a" }; if (value == UInt8(11)) { return "b" }
    if (value == UInt8(12)) { return "c" }; if (value == UInt8(13)) { return "d" }
    if (value == UInt8(14)) { return "e" }; "f"
}

private func ckbDpaHash(bytes: Array<UInt8>): String {
    let digest = SHA256(); digest.write(bytes); let out = StringBuilder()
    for (byte in digest.finish()) {
        out.append(ckbDpaNibble(byte / UInt8(16))); out.append(ckbDpaNibble(byte % UInt8(16)))
    }
    "sha256:${out.toString()}"
}

private func ckbDpaHashValid(value: String): Bool {
    if (!value.startsWith("sha256:") || value.toRuneArray().size != 71) { return false }
    for (rune in value.toRuneArray()[7..71]) {
        if (!((rune >= r'0' && rune <= r'9') || (rune >= r'a' && rune <= r'f'))) { return false }
    }
    true
}

private func ckbDpaCanonicalFile(path: String): Bool {
    if (!path.startsWith("/") || !exists(Path(path))) { return false }
    try {
        let info = FileInfo(Path(path))
        !info.isSymbolicLink() && info.isRegular() && canonicalize(Path(path)).toString() == path
    } catch (_: Exception) { false }
}

private func ckbDpaCanonicalDirectory(path: String): Bool {
    if (!path.startsWith("/") || !exists(Path(path))) { return false }
    try {
        let info = FileInfo(Path(path))
        !info.isSymbolicLink() && info.isDirectory() && canonicalize(Path(path)).toString() == path
    } catch (_: Exception) { false }
}

private func ckbDpaSafeSourceRoot(path: String): Bool {
    if (!ckbDpaCanonicalDirectory(path)) { return false }
    let lower = path.toAsciiLower()
    !lower.contains("/hidden/") && !lower.endsWith("/hidden") &&
        !lower.contains("/expected/") && !lower.endsWith("/expected") &&
        !lower.contains("/tests-plus/") && !lower.endsWith("/tests-plus") &&
        !lower.contains("/teacher-solutions/")
}

private func ckbDpaRead(path: String, limit: Int64): (String, String, String) {
    let read = ckbReproReadSingleFileNoFollow(path, limit)
    if (!read[0]) { return ("artifact_read_failed", "", "") }
    let text = try { String.fromUtf8(read[1]) }
        catch (_: Exception) { return ("invalid_response_encoding", "", "") }
    ("ok", text, ckbDpaHash(read[1]))
}

private func ckbDpaReadAllowEmpty(path: String, limit: Int64): (String, String, String) {
    if (!ckbDpaCanonicalFile(path)) { return ("artifact_read_failed", "", "") }
    try {
        let bytes = File.readFrom(Path(path))
        if (bytes.size > limit) { return ("artifact_read_failed", "", "") }
        let text = try { String.fromUtf8(bytes) }
            catch (_: Exception) { return ("invalid_response_encoding", "", "") }
        ("ok", text, ckbDpaHash(bytes))
    } catch (_: Exception) { ("artifact_read_failed", "", "") }
}

private func ckbDpaString(object: JsonObject, key: String): String {
    match (object.get(key)) { case Some(value) => value.asString().getValue(); case None => throw Exception("missing") }
}
private func ckbDpaInt(object: JsonObject, key: String): Int64 {
    match (object.get(key)) { case Some(value) => value.asInt().getValue(); case None => throw Exception("missing") }
}
private func ckbDpaBool(object: JsonObject, key: String): Bool {
    match (object.get(key)) { case Some(value) => value.asBool().getValue(); case None => throw Exception("missing") }
}

private func ckbDpaCaseId(index: Int64): String {
    if (index < 10) { "CJ-HUMANEVAL-00${index}" }
    else if (index < 100) { "CJ-HUMANEVAL-0${index}" }
    else { "CJ-HUMANEVAL-${index}" }
}

private func ckbDpaJoin(values: ArrayList<String>, separator: String): String {
    var out = ""; var first = true
    for (value in values) { if (!first) { out += separator }; first = false; out += value }
    out
}

private func ckbDpaJsonArtifact(texts: HashMap<String, String>, name: String): JsonObject {
    JsonValue.fromStr(texts.get(name).getOrThrow()).asObject()
}

private func ckbDpaExactJsonFields(raw: String, object: JsonObject, fields: Array<String>): Bool {
    if (object.getFields().size != fields.size) { return false }
    for (field in fields) { if (raw.split("\"${field}\"").size != 2) { return false } }
    true
}

public func validateCkbDevelopmentProjectionHistoricalSuiteResult(raw: String, answerHash: String,
    expectedSequence: Int64): String {
    try {
        let suite = JsonValue.fromStr(raw).asObject()
        let minimalFields = ["answerHash", "sequence", "passed"]
        let fullFields = ["answerHash", "sequence", "passed", "exitCode", "timedOut", "runnerFailure", "encodingFailure"]
        let currentFields = ["schemaVersion", "answerHash", "sequence", "passed", "exitCode", "timedOut", "runnerFailure", "encodingFailure"]
        let minimal = ckbDpaExactJsonFields(raw, suite, minimalFields)
        let transitional = ckbDpaExactJsonFields(raw, suite, fullFields)
        let current = ckbDpaExactJsonFields(raw, suite, currentFields) &&
            ckbDpaString(suite, "schemaVersion") == "ckb-completion-suite-result-v1"
        if (!minimal && !transitional && !current) { return "historical_suite_contract_invalid" }
        if (ckbDpaString(suite, "answerHash") != answerHash ||
            ckbDpaInt(suite, "sequence") != expectedSequence || !ckbDpaBool(suite, "passed")) {
            return "historical_suite_contract_invalid"
        }
        if (!minimal && (ckbDpaInt(suite, "exitCode") != 0 || ckbDpaBool(suite, "timedOut") ||
            ckbDpaBool(suite, "runnerFailure") || ckbDpaBool(suite, "encodingFailure"))) {
            return "historical_suite_contract_invalid"
        }
        "ok"
    } catch (_: Exception) { "historical_suite_contract_invalid" }
}

private func ckbDpaValidateGenerationArtifacts(caseId: String, runId: String,
    sourceDatasetVersion: String, texts: HashMap<String, String>): (String, String) {
    try {
        let result = ckbDpaJsonArtifact(texts, "case-result.json")
        if (ckbDpaString(result, "caseId") != caseId || ckbDpaString(result, "runId") != runId ||
            ckbDpaString(result, "datasetVersion") != sourceDatasetVersion ||
            ckbDpaString(result, "runMode") != "development" || ckbDpaString(result, "group") != CKB_DPA_GROUP ||
            ckbDpaInt(result, "sampleAttemptCount") != 1 || ckbDpaInt(result, "claudeAttemptCount") != 1 ||
            ckbDpaInt(result, "transportAttemptCount") != 1 || ckbDpaBool(result, "protocolViolation") ||
            ckbDpaInt(result, "toolCallCount") != 0 || ckbDpaString(result, "modelRunStatus") != "ok") {
            return ("case_result_contract_invalid", "")
        }
        let certificationUnset = match (result.get("certificationPassAt1")) {
            case Some(value) => value.toString() == "null"; case None => false
        }
        if (!certificationUnset) { return ("case_result_contract_invalid", "") }
        let freeze = ckbDpaJsonArtifact(texts, "answer-freeze.json")
        let generation = ckbDpaJsonArtifact(texts, "generation-evidence.json")
        let answerHash = ckbDpaString(freeze, "answerHash")
        if (!ckbDpaHashValid(answerHash) || ckbDpaInt(freeze, "sequence") <= 0 ||
            ckbDpaString(generation, "answerHash") != answerHash ||
            ckbDpaInt(generation, "completionCount") != 1 || ckbDpaInt(generation, "toolCallCount") != 0 ||
            ckbDpaInt(generation, "executionFeedbackCount") != 0 || ckbDpaBool(generation, "interrupted") ||
            ckbDpaBool(generation, "checkpointRecovered") ||
            ckbDpaHash(texts.get("frozen-completion/solution.cj").getOrThrow().toArray()) != answerHash) {
            return ("generation_contract_invalid", "")
        }
        let attempt = ckbDpaJsonArtifact(texts, "attempt-evidence.json")
        if (ckbDpaInt(attempt, "transportAttemptCount") != 1 || ckbDpaInt(attempt, "sampleAttemptCount") != 1 ||
            ckbDpaInt(attempt, "lastAuditedTransportAttempt") != 1 ||
            ckbDpaInt(attempt, "selectedBusinessSample") != 1 || ckbDpaInt(attempt, "selectedTransportAttempt") != 1 ||
            ckbDpaInt(attempt, "retryCount") != 0 || ckbDpaInt(attempt, "unresolvedTransport") != 0 ||
            !ckbDpaHashValid(ckbDpaString(attempt, "attemptLineageHash"))) { return ("attempt_contract_invalid", "") }
        var attemptRow = ""; var attemptCount: Int64 = 0
        for (line in texts.get("claude-attempts.jsonl").getOrThrow().split("\n")) {
            if (line.trimAscii() != "") { attemptRow = line; attemptCount += 1 }
        }
        if (attemptCount != 1) { return ("claude_attempt_count_invalid", "") }
        let claude = JsonValue.fromStr(attemptRow).asObject()
        if (ckbDpaInt(claude, "attempt") != 1 || ckbDpaInt(claude, "transportAttempt") != 1 ||
            ckbDpaInt(claude, "sampleAttempt") != 1 || ckbDpaInt(claude, "exitCode") != 0 ||
            ckbDpaString(claude, "classification") != "business_sample" || !ckbDpaBool(claude, "completeResult") ||
            !ckbDpaBool(claude, "identityMatched") || ckbDpaBool(claude, "retryUsed") ||
            ckbDpaBool(claude, "fallbackUsed")) { return ("claude_attempt_contract_invalid", "") }
        let audit = ckbDpaJsonArtifact(texts, "protocol-audit.json")
        if (ckbDpaBool(audit, "protocolViolation") ||
            ckbDpaString(audit, "protocolViolationReason") != "none") {
            return ("generation_protocol_invalid", "")
        }
        if (validateCkbDevelopmentProjectionHistoricalSuiteResult(texts.get("base-test-result.json").getOrThrow(), answerHash, 3) != "ok" ||
            validateCkbDevelopmentProjectionHistoricalSuiteResult(texts.get("plus-test-result.json").getOrThrow(), answerHash, 4) != "ok") {
            return ("historical_suite_contract_invalid", "")
        }
        ("ok", answerHash)
    } catch (_: Exception) { ("artifact_malformed_json", "") }
}

private func ckbDpaValidateSourceRow(raw: String): (String, CkbDpaSourceCase) {
    let source = CkbDpaSourceCase()
    try {
        let row = JsonValue.fromStr(raw).asObject()
        if (row.getFields().size != 8 || ckbDpaString(row, "schemaVersion") != CKB_DPA_SCHEMA ||
            ckbDpaString(row, "selectionRule") != "caseId+canonicalCaseRoot_lexicographic_first") {
            return ("source_row_schema_invalid", source)
        }
        let caseId = ckbDpaString(row, "caseId"); let runId = ckbDpaString(row, "runId")
        let datasetVersion = ckbDpaString(row, "datasetVersion")
        let runRoot = ckbDpaString(row, "sourceRunRoot"); let caseRoot = ckbDpaString(row, "caseRoot")
        if (caseId == "" || runId == "" || datasetVersion == "" || !ckbDpaSafeSourceRoot(runRoot) ||
            caseRoot != Path(runRoot).join("cases").join(caseId).join(CKB_DPA_GROUP).toString() ||
            !ckbDpaSafeSourceRoot(caseRoot)) { return ("source_identity_invalid", source) }
        let expectedNames = ckbDpaArtifactNames(); let seen = HashSet<String>()
        let texts = HashMap<String, String>(); var sourceSeed = "${caseId}|${runId}|${datasetVersion}|${runRoot}|"
        let artifacts = row.get("artifacts").getOrThrow().asArray().getItems()
        if (artifacts.size != expectedNames.size) { return ("source_artifact_set_invalid", source) }
        for (value in artifacts) {
            let artifact = value.asObject()
            if (artifact.getFields().size != 3) { return ("source_artifact_schema_invalid", source) }
            let name = ckbDpaString(artifact, "name"); let path = ckbDpaString(artifact, "path")
            let expectedHash = ckbDpaString(artifact, "sha256")
            if (!expectedNames.contains(name) || seen.contains(name) || path != Path(caseRoot).join(name).toString() ||
                !ckbDpaCanonicalFile(path) || !ckbDpaHashValid(expectedHash)) {
                return ("source_artifact_path_invalid", source)
            }
            let read = ckbDpaRead(path, if (name == "frozen-completion/solution.cj") { 4 * 1024 * 1024 } else { 1024 * 1024 })
            if (read[0] != "ok") { return (read[0], source) }
            if (read[2] != expectedHash) { return ("source_artifact_hash_mismatch", source) }
            seen.add(name); texts[name] = read[1]; sourceSeed += "${name}|${path}|${expectedHash}|"
        }
        let generation = ckbDpaValidateGenerationArtifacts(caseId, runId, datasetVersion, texts)
        if (generation[0] != "ok") { return (generation[0], source) }
        source.caseId = caseId; source.runId = runId; source.sourceDatasetVersion = datasetVersion
        source.answerHash = generation[1]; source.solution = texts.get("frozen-completion/solution.cj").getOrThrow()
        source.evidenceHash = benchmarkGapSha256(sourceSeed)
        ("ok", source)
    } catch (_: Exception) { ("source_row_malformed_json", source) }
}

private func ckbDpaDiscoverGroupRoots(root: Path, output: ArrayList<String>): Bool {
    try {
        let rootInfo = FileInfo(root)
        if (rootInfo.isSymbolicLink() || !rootInfo.isDirectory()) { return false }
        for (entry in Directory.readFrom(root)) {
            if (entry.isSymbolicLink()) { continue }
            if (!entry.isDirectory()) { continue }
            if (entry.name == CKB_DPA_GROUP && entry.path.parent.parent.fileName == "cases" &&
                entry.path.parent.fileName.startsWith("CJ-HUMANEVAL-")) {
                output.add(canonicalize(entry.path).toString())
            } else if (!ckbDpaDiscoverGroupRoots(entry.path, output)) { return false }
        }
        true
    } catch (_: Exception) { false }
}

private func ckbDpaCandidateRow(caseRoot: String): (String, CkbDpaCandidate) {
    let candidate = CkbDpaCandidate()
    try {
        if (!ckbDpaSafeSourceRoot(caseRoot)) { return ("candidate_root_invalid", candidate) }
        let caseId = Path(caseRoot).parent.fileName
        let runRoot = Path(caseRoot).parent.parent.parent.toString()
        let resultRead = ckbDpaRead(Path(caseRoot).join("case-result.json").toString(), 1024 * 1024)
        if (resultRead[0] != "ok") { return (resultRead[0], candidate) }
        let result = JsonValue.fromStr(resultRead[1]).asObject()
        let runId = ckbDpaString(result, "runId"); let datasetVersion = ckbDpaString(result, "datasetVersion")
        var artifacts = ""; var first = true
        for (name in ckbDpaArtifactNames()) {
            let path = Path(caseRoot).join(name).toString()
            if (!ckbDpaCanonicalFile(path)) { return ("candidate_artifact_missing", candidate) }
            let read = ckbDpaRead(path, if (name == "frozen-completion/solution.cj") { 4 * 1024 * 1024 } else { 1024 * 1024 })
            if (read[0] != "ok") { return (read[0], candidate) }
            if (!first) { artifacts += "," }; first = false
            artifacts += "{\"name\":\"${name}\",\"path\":\"${triageJsonEscape(path)}\",\"sha256\":\"${read[2]}\"}"
        }
        let row = "{\"schemaVersion\":\"${CKB_DPA_SCHEMA}\",\"selectionRule\":\"caseId+canonicalCaseRoot_lexicographic_first\",\"caseId\":\"${caseId}\",\"runId\":\"${triageJsonEscape(runId)}\",\"datasetVersion\":\"${triageJsonEscape(datasetVersion)}\",\"sourceRunRoot\":\"${triageJsonEscape(runRoot)}\",\"caseRoot\":\"${triageJsonEscape(caseRoot)}\",\"artifacts\":[${artifacts}]}"
        let checked = ckbDpaValidateSourceRow(row)
        if (checked[0] != "ok") { return (checked[0], candidate) }
        candidate.caseId = caseId; candidate.caseRoot = caseRoot; candidate.row = row
        ("ok", candidate)
    } catch (_: Exception) { ("candidate_artifact_invalid", candidate) }
}

public func selectCkbDevelopmentProjectionSources(sourceRoot: String,
    outputManifestPath: String): CkbDevelopmentProjectionAggregateResult {
    let out = CkbDevelopmentProjectionAggregateResult()
    if (!ckbDpaSafeSourceRoot(sourceRoot) || !outputManifestPath.startsWith("/") || exists(Path(outputManifestPath)) ||
        !ckbDpaCanonicalDirectory(Path(outputManifestPath).parent.toString())) {
        out.diagnostic = "selection_path_invalid"; return out
    }
    let roots = ArrayList<String>()
    if (!ckbDpaDiscoverGroupRoots(Path(sourceRoot), roots)) { out.diagnostic = "selection_source_scan_failed"; return out }
    let rootArray = roots.toArray(); sort(rootArray)
    let candidates = ArrayList<CkbDpaCandidate>()
    for (caseRoot in rootArray) {
        let built = ckbDpaCandidateRow(caseRoot)
        if (built[0] == "ok") { candidates.add(built[1]) }
    }
    let candidateArray = candidates.toArray()
    sort(candidateArray, by: {left: CkbDpaCandidate, right: CkbDpaCandidate =>
        let byCase = left.caseId.compare(right.caseId)
        if (byCase == Ordering.EQ) { left.caseRoot.compare(right.caseRoot) } else { byCase }
    })
    let selected = ArrayList<String>(); var cursor: Int64 = 0
    for (index in 0..164) {
        let expected = ckbDpaCaseId(index)
        while (cursor < candidateArray.size && candidateArray[cursor].caseId.compare(expected) == Ordering.LT) { cursor += 1 }
        if (cursor >= candidateArray.size || candidateArray[cursor].caseId != expected) {
            out.diagnostic = "selection_case_missing:${expected}"; return out
        }
        selected.add(candidateArray[cursor].row)
        while (cursor < candidateArray.size && candidateArray[cursor].caseId == expected) { cursor += 1 }
    }
    let rendered = ckbDpaJoin(selected, "\n") + "\n"
    let stage = outputManifestPath + ".tmp-" + benchmarkGapSha256(rendered).replace("sha256:", "")
    if (exists(Path(stage))) { out.diagnostic = "selection_staging_conflict"; return out }
    try {
        File.writeTo(Path(stage), rendered.toArray())
        let verified = ckbDpaRead(stage, 16 * 1024 * 1024)
        if (verified[0] != "ok" || verified[1] != rendered || launch("/bin/mv", [stage, outputManifestPath]).wait() != 0) {
            throw Exception("selection_publish_failed")
        }
        out.ok = true; out.diagnostic = "ok"; out.caseCount = 164
        out.sourceManifestHash = verified[2]; out.sourceEvidencePath = outputManifestPath
    } catch (_: Exception) {
        if (exists(Path(stage))) { try { remove(Path(stage)) } catch (_: Exception) {} }
        out.diagnostic = "selection_atomic_publish_failed"
    }
    out
}

private class CkbDpaResumePlan {
    var ok: Bool = true
    var diagnostic: String = "ok"
    var nextIndex: Int64 = 0
    var reuseBaseAtNext: Bool = false
    var rows: ArrayList<String> = ArrayList<String>()
    init() {}
    func fail(value: String): Unit { ok = false; diagnostic = value }
}

private func ckbDpaCurrentSuiteState(raw: String, answerHash: String,
    expectedSequence: Int64): (Bool, Bool, Int64, Bool, Bool, Bool) {
    try {
        let value = JsonValue.fromStr(raw).asObject()
        if (value.getFields().size != 8 || ckbDpaString(value, "schemaVersion") != "ckb-completion-suite-result-v1" ||
            ckbDpaString(value, "answerHash") != answerHash || ckbDpaInt(value, "sequence") != expectedSequence) {
            return (false, false, -1, false, false, false)
        }
        let passed = ckbDpaBool(value, "passed"); let exit = ckbDpaInt(value, "exitCode")
        let timedOut = ckbDpaBool(value, "timedOut"); let runner = ckbDpaBool(value, "runnerFailure")
        let encoding = ckbDpaBool(value, "encodingFailure")
        if (passed && (exit != 0 || timedOut || runner || encoding)) { return (false, false, exit, timedOut, runner, encoding) }
        if (!passed && exit == 0 && !timedOut && !runner && !encoding) {
            return (false, false, exit, timedOut, runner, encoding)
        }
        (true, passed, exit, timedOut, runner, encoding)
    } catch (_: Exception) { (false, false, -1, false, false, false) }
}

private func ckbDpaCurrentExecutionState(raw: String, suite: String,
    state: (Bool, Bool, Int64, Bool, Bool, Bool)): (Bool, Int64) {
    try {
        let value = JsonValue.fromStr(raw).asObject()
        let timeout = ckbDpaInt(value, "timeoutSeconds")
        if (value.getFields().size != 11 || ckbDpaString(value, "schemaVersion") != "ckb-completion-suite-execution-v1" ||
            ckbDpaString(value, "suite") != suite || timeout < 1 || timeout > 3600) { return (false, -1) }
        let exit = ckbDpaInt(value, "exitCode"); let timedOut = ckbDpaBool(value, "timedOut")
        let runner = ckbDpaBool(value, "runnerFailure"); let encoding = ckbDpaBool(value, "encodingFailure")
        let attempted = ckbDpaBool(value, "terminationAttempted"); let terminated = ckbDpaBool(value, "terminated")
        _ = ckbDpaInt(value, "workerPid"); _ = ckbDpaString(value, "diagnostic")
        (exit == state[2] && timedOut == state[3] && runner == state[4] && encoding == state[5] &&
            attempted == timedOut && (!timedOut || terminated), timeout)
    } catch (_: Exception) { (false, -1) }
}

private func ckbDpaResumeRootEntries(root: Path): (Bool, Array<String>) {
    let names = ArrayList<String>()
    try {
        for (entry in Directory.readFrom(root)) {
            if (entry.isSymbolicLink() || !entry.isDirectory() || !entry.name.startsWith("CJ-HUMANEVAL-")) {
                return (false, Array<String>())
            }
            names.add(entry.name)
        }
        let out = names.toArray(); sort(out); (true, out)
    } catch (_: Exception) { (false, Array<String>()) }
}

private func ckbDpaResumeCaseTreeExact(root: Path): Bool {
    let expected = ["base-test-execution.json", "base-test-result.json", "base-test.log",
        "frozen-completion", "plus-test-execution.json", "plus-test-result.json", "plus-test.log"]
    let names = ArrayList<String>()
    try {
        for (entry in Directory.readFrom(root)) {
            if (entry.isSymbolicLink()) { return false }
            if (entry.name == "frozen-completion") {
                if (!entry.isDirectory()) { return false }
                var count: Int64 = 0
                for (frozen in Directory.readFrom(entry.path)) {
                    if (frozen.isSymbolicLink() || !frozen.isRegular() || frozen.name != "solution.cj") { return false }
                    count += 1
                }
                if (count != 1) { return false }
            } else if (!entry.isRegular()) { return false }
            names.add(entry.name)
        }
        let actual = names.toArray(); sort(actual); actual == expected
    } catch (_: Exception) { false }
}

private func ckbDpaResumePlan(resumeRoot: String, sources: Array<CkbDpaSourceCase>,
    authority: CangjieHumanEvalManifestResult): CkbDpaResumePlan {
    let plan = CkbDpaResumePlan()
    if (resumeRoot == "") { return plan }
    if (!ckbDpaSafeSourceRoot(resumeRoot)) { plan.fail("resume_root_invalid"); return plan }
    let report = ckbDpaRead(Path(resumeRoot).join("failure-report.json").toString(), 32 * 1024 * 1024)
    if (report[0] != "ok") { plan.fail("resume_failure_report_invalid"); return plan }
    try {
        let reportObject = JsonValue.fromStr(report[1]).asObject()
        if (ckbDpaString(reportObject, "schemaVersion") != "ckb-development-projection-failure-v1" ||
            ckbDpaBool(reportObject, "providerCalled") || ckbDpaString(reportObject, "diagnostic").trimAscii() == "") {
            plan.fail("resume_failure_report_invalid"); return plan
        }
        let evidenceRoot = Path(resumeRoot).join("current-suite-evidence")
        if (!ckbDpaCanonicalDirectory(evidenceRoot.toString())) { plan.fail("resume_evidence_root_invalid"); return plan }
        let entries = ckbDpaResumeRootEntries(evidenceRoot)
        if (!entries[0] || entries[1].size < 1 || entries[1].size > 164) {
            plan.fail("resume_case_count_invalid"); return plan
        }
        for (i in 0..entries[1].size) {
            let expectedId = ckbDpaCaseId(i)
            if (entries[1][i] != expectedId) { plan.fail("resume_non_contiguous_or_unsafe:${expectedId}"); return plan }
            let source = sources[i]; let authorityRow = authority.rows[i]; let caseRoot = evidenceRoot.join(expectedId)
            if (!ckbDpaResumeCaseTreeExact(caseRoot)) { plan.fail("resume_artifact_set_invalid:${expectedId}"); return plan }
            let names = ["frozen-completion/solution.cj", "base-test-result.json",
                "base-test-execution.json", "base-test.log", "plus-test-result.json",
                "plus-test-execution.json", "plus-test.log"]
            let texts = HashMap<String, String>(); var artifactRows = ""; var first = true
            for (name in names) {
                let absolute = caseRoot.join(name).toString()
                let read = if (name.endsWith(".log")) { ckbDpaReadAllowEmpty(absolute, 64 * 1024 * 1024) }
                    else { ckbDpaRead(absolute, 64 * 1024 * 1024) }
                if (read[0] != "ok") { plan.fail("resume_artifact_invalid:${expectedId}"); return plan }
                texts[name] = read[1]
                if (!first) { artifactRows += "," }; first = false
                artifactRows += "{\"path\":\"current-suite-evidence/${expectedId}/${name}\",\"sha256\":\"${read[2]}\"}"
            }
            if (ckbDpaHash(texts.get("frozen-completion/solution.cj").getOrThrow().toArray()) != source.answerHash) {
                plan.fail("resume_frozen_answer_mismatch:${expectedId}"); return plan
            }
            let base = ckbDpaCurrentSuiteState(texts.get("base-test-result.json").getOrThrow(), source.answerHash, 3)
            let plus = ckbDpaCurrentSuiteState(texts.get("plus-test-result.json").getOrThrow(), source.answerHash, 4)
            let baseExecution = ckbDpaCurrentExecutionState(
                texts.get("base-test-execution.json").getOrThrow(), "base", base)
            let plusExecution = ckbDpaCurrentExecutionState(
                texts.get("plus-test-execution.json").getOrThrow(), "plus", plus)
            if (!base[0] || !plus[0] || !baseExecution[0] || !plusExecution[0]) {
                plan.fail("resume_suite_evidence_invalid:${expectedId}"); return plan
            }
            let row = "{\"caseId\":\"${expectedId}\",\"sourceRunId\":\"${triageJsonEscape(source.runId)}\",\"sourceDatasetVersion\":\"${triageJsonEscape(source.sourceDatasetVersion)}\",\"sourceEvidenceHash\":\"${source.evidenceHash}\",\"answerHash\":\"${source.answerHash}\",\"authorityCaseHash\":\"${authorityRow.caseHash}\",\"authorityTestsHash\":\"${authorityRow.testsHash}\",\"authorityPlusTestsHash\":\"${authorityRow.plusTestsHash}\",\"basePassed\":${base[1]},\"plusPassed\":${plus[1]},\"baseTestTimeoutSeconds\":${baseExecution[1]},\"plusTestTimeoutSeconds\":${plusExecution[1]},\"artifacts\":[${artifactRows}]}"
            if (base[1] && plus[1]) { plan.rows.add(row); plan.nextIndex = i + 1 }
            else if (base[1] && !plus[1] && i + 1 == entries[1].size) {
                plan.reuseBaseAtNext = true; plan.nextIndex = i
            } else { plan.fail("resume_non_contiguous_or_unsafe:${expectedId}"); return plan }
        }
        if (plan.nextIndex == 164 && !plan.reuseBaseAtNext) {
            plan.fail("resume_already_complete")
        }
    } catch (_: Exception) { plan.fail("resume_failure_report_invalid") }
    plan
}

public func aggregateCkbDevelopmentProjection(sourceManifestPath: String, authorityManifestPath: String,
    datasetRoot: String, outputRoot: String, expectedSelectionHash!: String = "", testTimeoutSeconds!: Int64 = 180,
    resumeRoot!: String = "",
    executor!: CkbAbcdeCompletionSuiteExecutor = CkbAbcdeCompletionSuiteExecutor()): CkbDevelopmentProjectionAggregateResult {
    let out = CkbDevelopmentProjectionAggregateResult()
    if (!ckbDpaCanonicalFile(sourceManifestPath) || !ckbDpaCanonicalFile(authorityManifestPath) ||
        !ckbDpaCanonicalDirectory(datasetRoot) || !outputRoot.startsWith("/") || exists(Path(outputRoot)) ||
        testTimeoutSeconds < 1 || testTimeoutSeconds > 3600 || resumeRoot == outputRoot) {
        out.diagnostic = "projection_path_or_identity_invalid"; return out
    }
    let parent = Path(outputRoot).parent
    if (!ckbDpaCanonicalDirectory(parent.toString()) ||
        Path(parent.toString()).join(Path(outputRoot).fileName).toString() != outputRoot) {
        out.diagnostic = "projection_output_root_invalid"; return out
    }
    let sourceManifest = ckbDpaRead(sourceManifestPath, 16 * 1024 * 1024)
    if (sourceManifest[0] != "ok") { out.diagnostic = sourceManifest[0]; return out }
    if (!ckbDpaHashValid(expectedSelectionHash) || sourceManifest[2] != expectedSelectionHash) {
        out.diagnostic = "selection_manifest_hash_mismatch"; return out
    }
    out.sourceManifestHash = sourceManifest[2]
    let authorityRead = ckbDpaRead(authorityManifestPath, 32 * 1024 * 1024)
    if (authorityRead[0] != "ok") { out.diagnostic = authorityRead[0]; return out }
    let authority = parseCangjieHumanEvalAuthorityManifest(authorityRead[1])
    let actual = buildCangjieHumanEvalManifest(datasetRoot, "")
    if (!authority.ok || !actual.ok || authority.rows.size != 164 || actual.rows.size != 164 ||
        authority.datasetVersion != actual.datasetVersion ||
        cangjieHumanEvalRenderAuthorityManifest(authority) != cangjieHumanEvalRenderAuthorityManifest(actual)) {
        out.diagnostic = "current_authority_dataset_mismatch"; return out
    }
    out.datasetVersion = authority.datasetVersion
    let seen = HashSet<String>(); let sources = ArrayList<CkbDpaSourceCase>()
    for (line in sourceManifest[1].split("\n")) {
        let raw = line.trimAscii(); if (raw == "") { continue }
        let checked = ckbDpaValidateSourceRow(raw)
        if (checked[0] != "ok") { out.diagnostic = checked[0]; return out }
        if (seen.contains(checked[1].caseId)) { out.diagnostic = "projection_case_duplicate"; return out }
        seen.add(checked[1].caseId); sources.add(checked[1])
    }
    if (seen.size != 164) { out.diagnostic = "projection_case_count_invalid"; return out }
    for (i in 0..164) { if (!seen.contains(ckbDpaCaseId(i))) { out.diagnostic = "projection_case_missing"; return out } }
    let sourceArray = sources.toArray()
    sort(sourceArray, by: {left: CkbDpaSourceCase, right: CkbDpaSourceCase => left.caseId.compare(right.caseId) })
    let resume = ckbDpaResumePlan(resumeRoot, sourceArray, authority)
    if (!resume.ok) { out.diagnostic = resume.diagnostic; return out }
    let reusedCompleteCaseCount = resume.nextIndex
    let reusedSuiteCount = if (resume.reuseBaseAtNext) { resume.nextIndex * 2 + 1 } else { resume.nextIndex * 2 }
    let stage = outputRoot + ".tmp-" + sourceManifest[2].replace("sha256:", "")
    try {
        if (exists(Path(stage))) { out.diagnostic = "projection_staging_conflict"; return out }
        Directory.create(Path(stage), recursive: false)
        let closures = ArrayList<CangjieEvalDevelopmentCaseClosure>(); let evidenceRows = ArrayList<String>()
        var authorityIndex: Int64 = 0
        for (sourceCase in sourceArray) {
            let caseIndex = authorityIndex; let authorityRow = authority.rows[authorityIndex]; authorityIndex += 1
            if (authorityRow.caseId != sourceCase.caseId) { throw Exception("current_authority_case_mismatch:${sourceCase.caseId}") }
            let caseSrc = Path(datasetRoot).join(sourceCase.caseId).toString()
            if (!ckbDpaCanonicalDirectory(caseSrc)) { throw Exception("current_case_root_invalid:${sourceCase.caseId}") }
            let relativeRoot = "current-suite-evidence/${sourceCase.caseId}"
            let evidenceRoot = Path(stage).join(relativeRoot).toString()
            if (caseIndex < resume.nextIndex) {
                if (launch("/bin/mkdir", ["-p", Path(evidenceRoot).parent.toString()]).wait() != 0 ||
                    launch("/bin/cp", ["-R", Path(resumeRoot).join(relativeRoot).toString(), evidenceRoot]).wait() != 0) {
                    throw Exception("resume_artifact_copy_failed:${sourceCase.caseId}")
                }
                evidenceRows.add(resume.rows[caseIndex])
                let reused = CangjieEvalDevelopmentCaseClosure(); reused.caseId = sourceCase.caseId
                reused.developmentPass = true; reused.category = "none"; reused.route = "none"; closures.add(reused)
                continue
            }
            let reuseBase = caseIndex == resume.nextIndex && resume.reuseBaseAtNext
            if (reuseBase) {
                if (launch("/bin/mkdir", ["-p", Path(evidenceRoot).parent.toString()]).wait() != 0 ||
                    launch("/bin/cp", ["-R", Path(resumeRoot).join(relativeRoot).toString(), evidenceRoot]).wait() != 0) {
                    throw Exception("resume_artifact_copy_failed:${sourceCase.caseId}")
                }
            }
            let workspace = Path(stage).join(".work").join(sourceCase.caseId).toString()
            if (launch("/bin/mkdir", ["-p", evidenceRoot, Path(workspace).parent.toString()]).wait() != 0 ||
                launch("/bin/cp", ["-R", Path(caseSrc).join("starter").toString(), workspace]).wait() != 0) {
                throw Exception("current_workspace_copy_failed:${sourceCase.caseId}")
            }
            File.writeTo(Path(workspace).join("src").join("solution.cj"), sourceCase.solution.toArray())
            if (ckbDpaHash(File.readFrom(Path(workspace).join("src").join("solution.cj"))) != sourceCase.answerHash) {
                throw Exception("frozen_answer_mount_failed:${sourceCase.caseId}")
            }
            let frozenPath = Path(evidenceRoot).join("frozen-completion").join("solution.cj")
            if (!exists(frozenPath.parent)) { Directory.create(frozenPath.parent, recursive: true) }
            File.writeTo(frozenPath, sourceCase.solution.toArray())
            let evaluated = ckbAbcdeEvaluateFrozenCompletion(evidenceRoot, caseSrc, workspace,
                sourceCase.answerHash, if (reuseBase) { "plus" } else { "base,plus" },
                testTimeoutSeconds: testTimeoutSeconds, executor: executor)
            if (exists(Path(evidenceRoot).join("suite-workspaces"))) {
                remove(Path(evidenceRoot).join("suite-workspaces"), recursive: true)
            }
            if (exists(Path(workspace))) { remove(Path(workspace), recursive: true) }
            let artifactNames = ["frozen-completion/solution.cj", "base-test-result.json",
                "base-test-execution.json", "base-test.log", "plus-test-result.json",
                "plus-test-execution.json", "plus-test.log"]
            let artifactTexts = HashMap<String, String>(); var artifactRows = ""; var firstArtifact = true
            for (name in artifactNames) {
                let artifact = if (name.endsWith(".log")) {
                    ckbDpaReadAllowEmpty(Path(evidenceRoot).join(name).toString(), 64 * 1024 * 1024)
                } else { ckbDpaRead(Path(evidenceRoot).join(name).toString(), 64 * 1024 * 1024) }
                if (artifact[0] != "ok") { throw Exception("current_suite_evidence_failed:${sourceCase.caseId}") }
                artifactTexts[name] = artifact[1]
                if (!firstArtifact) { artifactRows += "," }; firstArtifact = false
                artifactRows += "{\"path\":\"${relativeRoot}/${name}\",\"sha256\":\"${artifact[2]}\"}"
            }
            let basePassed = if (reuseBase) { true } else { evaluated.baseExecuted && evaluated.basePassed }
            let plusPassed = evaluated.plusExecuted && evaluated.plusPassed
            let baseState = ckbDpaCurrentSuiteState(
                artifactTexts.get("base-test-result.json").getOrThrow(), sourceCase.answerHash, 3)
            let plusState = ckbDpaCurrentSuiteState(
                artifactTexts.get("plus-test-result.json").getOrThrow(), sourceCase.answerHash, 4)
            let baseExecution = ckbDpaCurrentExecutionState(
                artifactTexts.get("base-test-execution.json").getOrThrow(), "base", baseState)
            let plusExecution = ckbDpaCurrentExecutionState(
                artifactTexts.get("plus-test-execution.json").getOrThrow(), "plus", plusState)
            if (!baseState[0] || !plusState[0] || !baseExecution[0] || !plusExecution[0] ||
                baseState[1] != basePassed || plusState[1] != plusPassed) {
                throw Exception("current_suite_evidence_failed:${sourceCase.caseId}")
            }
            let passed = basePassed && plusPassed
            let evidenceRow = "{\"caseId\":\"${sourceCase.caseId}\",\"sourceRunId\":\"${triageJsonEscape(sourceCase.runId)}\",\"sourceDatasetVersion\":\"${triageJsonEscape(sourceCase.sourceDatasetVersion)}\",\"sourceEvidenceHash\":\"${sourceCase.evidenceHash}\",\"answerHash\":\"${sourceCase.answerHash}\",\"authorityCaseHash\":\"${authorityRow.caseHash}\",\"authorityTestsHash\":\"${authorityRow.testsHash}\",\"authorityPlusTestsHash\":\"${authorityRow.plusTestsHash}\",\"basePassed\":${basePassed},\"plusPassed\":${plusPassed},\"baseTestTimeoutSeconds\":${baseExecution[1]},\"plusTestTimeoutSeconds\":${plusExecution[1]},\"artifacts\":[${artifactRows}]}"
            evidenceRows.add(evidenceRow)
            if (!passed) {
                out.diagnostic = "current_suite_evaluation_failed:${sourceCase.caseId}"
                let failure = "{\"schemaVersion\":\"ckb-development-projection-failure-v1\",\"diagnostic\":\"${out.diagnostic}\",\"providerCalled\":false,\"requestedTestTimeoutSeconds\":${testTimeoutSeconds},\"resumedFromRoot\":\"${triageJsonEscape(resumeRoot)}\",\"reusedCompleteCaseCount\":${reusedCompleteCaseCount},\"reusedSuiteCount\":${reusedSuiteCount},\"selectionManifestHash\":\"${sourceManifest[2]}\",\"authorityManifestHash\":\"${authorityRead[2]}\",\"datasetVersion\":\"${authority.datasetVersion}\",\"failedCase\":${evidenceRow},\"evaluatedCases\":[${ckbDpaJoin(evidenceRows, ",")}]}\n"
                File.writeTo(Path(stage).join("failure-report.json"), failure.toArray())
                let workRoot = Path(stage).join(".work"); if (exists(workRoot)) { remove(workRoot, recursive: true) }
                if (launch("/bin/mv", [stage, outputRoot]).wait() != 0) { throw Exception("projection_failure_publish_failed") }
                out.sourceEvidencePath = Path(outputRoot).join("failure-report.json").toString(); return out
            }
            let closure = CangjieEvalDevelopmentCaseClosure(); closure.caseId = sourceCase.caseId
            closure.developmentPass = true; closure.category = "none"; closure.route = "none"; closures.add(closure)
        }
        let workRoot = Path(stage).join(".work"); if (exists(workRoot)) { remove(workRoot, recursive: true) }
        let closureText = renderDevelopmentClosure(closures) + "\n"
        let evidenceText = "{\"schemaVersion\":\"ckb-development-projection-evidence-v1\",\"datasetVersion\":\"${triageJsonEscape(authority.datasetVersion)}\",\"authorityManifestPath\":\"${triageJsonEscape(authorityManifestPath)}\",\"authorityManifestHash\":\"${authorityRead[2]}\",\"datasetRoot\":\"${triageJsonEscape(datasetRoot)}\",\"sourceManifestPath\":\"${triageJsonEscape(sourceManifestPath)}\",\"sourceManifestHash\":\"${sourceManifest[2]}\",\"requestedTestTimeoutSeconds\":${testTimeoutSeconds},\"resumedFromRoot\":\"${triageJsonEscape(resumeRoot)}\",\"reusedCompleteCaseCount\":${reusedCompleteCaseCount},\"reusedSuiteCount\":${reusedSuiteCount},\"providerCalled\":false,\"caseCount\":164,\"cases\":[${ckbDpaJoin(evidenceRows, ",")}]}\n"
        File.writeTo(Path(stage).join("development-closure.json"), closureText.toArray())
        File.writeTo(Path(stage).join("development-projection-evidence.json"), evidenceText.toArray())
        if (launch("/bin/mv", [stage, outputRoot]).wait() != 0) { throw Exception("projection_publish_failed") }
    } catch (error: Exception) {
        out.diagnostic = if (error.message.startsWith("current_") || error.message.startsWith("frozen_") ||
            error.message.startsWith("resume_")) {
            error.message
        } else { "projection_atomic_publish_failed" }
        if (exists(Path(stage)) && !exists(Path(outputRoot))) {
            try {
                let workRoot = Path(stage).join(".work"); if (exists(workRoot)) { remove(workRoot, recursive: true) }
                File.writeTo(Path(stage).join("failure-report.json"),
                    "{\"schemaVersion\":\"ckb-development-projection-failure-v1\",\"diagnostic\":\"${triageJsonEscape(out.diagnostic)}\",\"requestedTestTimeoutSeconds\":${testTimeoutSeconds},\"resumedFromRoot\":\"${triageJsonEscape(resumeRoot)}\",\"reusedCompleteCaseCount\":${reusedCompleteCaseCount},\"reusedSuiteCount\":${reusedSuiteCount},\"providerCalled\":false}\n".toArray())
                if (launch("/bin/mv", [stage, outputRoot]).wait() == 0) {
                    out.sourceEvidencePath = Path(outputRoot).join("failure-report.json").toString()
                }
            } catch (_: Exception) {}
        }
        return out
    }
    out.ok = true; out.diagnostic = "ok"; out.caseCount = 164
    out.developmentClosurePath = Path(outputRoot).join("development-closure.json").toString()
    out.sourceEvidencePath = Path(outputRoot).join("development-projection-evidence.json").toString()
    out
}

public func runCkbDevelopmentProjectionAggregateCli(args: Array<String>): Int64 {
    var mode = ""; var sourceRoot = ""; var selection = ""; var selectionHash = ""; var authority = ""
    var datasetRoot = ""; var output = ""; var resumeRoot = ""; var timeoutRaw = ""; var json = false; var command = false
    let seen = HashSet<String>(); var index: Int64 = 0
    while (index < args.size) {
        let arg = args[index]
        if (arg == "cangjie-development-projection-aggregate" && !command) { command = true; index += 1; continue }
        if ((arg == "select" || arg == "evaluate") && mode == "") { mode = arg; index += 1; continue }
        if (arg == "--json") {
            if (seen.contains(arg)) { println("usage error: duplicate_argument:--json"); return 2 }
            seen.add(arg); json = true; index += 1; continue
        }
        if (!["--source-root", "--selection-manifest", "--selection-hash", "--authority-manifest", "--dataset-root",
            "--output", "--output-root", "--resume-root", "--test-timeout-seconds"].contains(arg) || seen.contains(arg) || index + 1 >= args.size ||
            args[index + 1].startsWith("--")) {
            println("usage error: invalid development projection argument"); return 2
        }
        seen.add(arg); let value = args[index + 1]
        if (arg == "--source-root") { sourceRoot = value }
        else if (arg == "--selection-manifest") { selection = value }
        else if (arg == "--selection-hash") { selectionHash = value }
        else if (arg == "--authority-manifest") { authority = value }
        else if (arg == "--dataset-root") { datasetRoot = value }
        else if (arg == "--resume-root") { resumeRoot = value }
        else if (arg == "--test-timeout-seconds") { timeoutRaw = value }
        else { output = value }
        index += 2
    }
    if (!command || (mode != "select" && mode != "evaluate")) {
        println("usage error: development projection requires select or evaluate"); return 2
    }
    let result = if (mode == "select") {
        if (sourceRoot == "" || output == "" || selection != "" || selectionHash != "" || authority != "" || datasetRoot != "" ||
            resumeRoot != "" || timeoutRaw != "" ||
            seen.contains("--output-root")) {
            println("usage error: select requires only --source-root and --output"); return 2
        }
        selectCkbDevelopmentProjectionSources(sourceRoot, output)
    } else {
        if (selection == "" || selectionHash == "" || authority == "" || datasetRoot == "" || output == "" || sourceRoot != "" || timeoutRaw == "" ||
            seen.contains("--output")) {
            println("usage error: evaluate requires --selection-manifest --selection-hash --authority-manifest --dataset-root --output-root --test-timeout-seconds")
            return 2
        }
        let timeout = try { Int64.parse(timeoutRaw) } catch (_: Exception) {
            println("usage error: --test-timeout-seconds must be 1..3600"); return 2
        }
        if (timeout < 1 || timeout > 3600) { println("usage error: --test-timeout-seconds must be 1..3600"); return 2 }
        aggregateCkbDevelopmentProjection(selection, authority, datasetRoot, output,
            expectedSelectionHash: selectionHash, testTimeoutSeconds: timeout, resumeRoot: resumeRoot)
    }
    if (json) {
        println("{\"ok\":${result.ok},\"diagnostic\":\"${triageJsonEscape(result.diagnostic)}\",\"datasetVersion\":\"${triageJsonEscape(result.datasetVersion)}\",\"caseCount\":${result.caseCount},\"sourceManifestHash\":\"${result.sourceManifestHash}\",\"developmentClosurePath\":\"${triageJsonEscape(result.developmentClosurePath)}\",\"sourceEvidencePath\":\"${triageJsonEscape(result.sourceEvidencePath)}\"}")
    } else if (result.ok && mode == "select") {
        println("development projection selection sealed total=164 hash=${result.sourceManifestHash} output=${result.sourceEvidencePath}")
    } else if (result.ok) { println("development projection written total=164 output=${result.developmentClosurePath}") }
    else { println("development projection blocked: ${result.diagnostic}") }
    if (result.ok) { 0 } else { 1 }
}

public func ckbAbcdeProviderIdentityJson(observedModel: String, claudeCodeVersion: String): String {
    if (observedModel != "GLM-5.2" || claudeCodeVersion.trimAscii() == "") { return "" }
    "{\"schemaVersion\":\"ckb-provider-identity-v1\",\"provider\":\"claude-code-runtime\",\"model\":\"${triageJsonEscape(observedModel)}\",\"claudeCodeVersion\":\"${triageJsonEscape(claudeCodeVersion)}\"}\n"
}

public func aggregateDevelopmentRun(options: CkbAbcdeRunnerOptions, runRoot: String): CangjieEvalDevelopmentClosureResult {
    let blocked = CangjieEvalDevelopmentClosureResult()
    if (options.groups.size != 1 || (options.groups[0] != CkbAbcdeGroups.C && options.groups[0] != CkbAbcdeGroups.D)) {
        blocked.ok = false; blocked.diagnostics.add("single_treatment_transport_required"); return blocked
    }
    let inputs = ArrayList<CangjieEvalDevelopmentClosureInput>()
    let group = options.groups[0]
    for (i in 0..164) {
        let id = triageCaseId(i)
        let root = Path(runRoot).join("cases").join(id).join(group)
        let input = CangjieEvalDevelopmentClosureInput()
        input.caseResultJson = triageReadText(root.join("case-result.json"))
        input.resultEvidenceJson = triageReadText(root.join("result-evidence.json"))
        input.firstClassifierJson = triageReadText(root.join("classifier-1.json"))
        input.secondClassifierJson = triageReadText(root.join("classifier-2.json"))
        input.taskText = "authority-bound:${id}"
        let evidenceObject=try{JsonValue.fromStr(input.resultEvidenceJson.trimAscii()).asObject()}catch(_:Exception){JsonObject()}
        input.failureSummary=ckbP5CompilerSummary(triageReadText(root.join("test.log")),triageJsonString(evidenceObject,"failureType"))
        inputs.add(input)
    }
    let out = orchestrateDevelopmentClosure(inputs, options.runId)
    if (inputs.size != 164) { out.ok = false; out.diagnostics.add("development_case_count_mismatch") }
    let closurePath = Path(runRoot).join("development-closure.json")
    let gapPath = Path(runRoot).join("authority-gap.jsonl")
    File.writeTo(closurePath, out.developmentClosureJson.toArray())
    File.writeTo(gapPath, out.authoritativeGapJsonl.toArray())
    out
}

public func runCangjieEvalDevelopmentClose(args: Array<String>): Int64 {
    var runRoot = ""; var runId = ""; var transport = ""; var firstRoot = ""; var secondRoot = ""; var i: Int64 = 0
    while (i < args.size) {
        let arg = args[i]
        if (arg == "cangjie-eval-development-close") { i += 1; continue }
        if ((arg == "--run-root" || arg == "--run-id" || arg == "--transport" || arg == "--classifier-a-root" || arg == "--classifier-b-root") && i + 1 < args.size) {
            let value = args[i + 1].trimAscii()
            if (arg == "--run-root") { runRoot = value } else if (arg == "--run-id") { runId = value } else if (arg == "--transport") { transport = value } else if (arg == "--classifier-a-root") { firstRoot = value } else { secondRoot = value }
            i += 2; continue
        }
        println("usage error: invalid cangjie-eval-development-close argument"); return 2
    }
    if (runRoot == "" || runId == "" || firstRoot == "" || secondRoot == "" || (transport != "C" && transport != "D")) {
        println("usage error: development close requires --run-root --run-id --transport C|D --classifier-a-root --classifier-b-root"); return 2
    }
    let group = if (transport == "C") { CkbAbcdeGroups.C } else { CkbAbcdeGroups.D }
    for (caseIndex in 0..164) {
        let id = triageCaseId(caseIndex); let first = Path(firstRoot).join("${id}.json"); let second = Path(secondRoot).join("${id}.json")
        if (!exists(first) && !exists(second)) { continue }
        if (!exists(first) || !exists(second)) { println("development close blocked: classifier pair incomplete"); return 1 }
        let firstText = triageReadText(first); let secondText = triageReadText(second); let confirmation = confirmIndependentClassifierPair(firstText, secondText)
        if (!confirmation.confirmed) { println("development close blocked: classifier evidence invalid"); return 1 }
        let target = Path(runRoot).join("cases").join(id).join(group)
        if (!exists(target)) { println("development close blocked: case result missing"); return 1 }
        if (!triageAtomicWrite(target.join("classifier-1.json"), firstText) || !triageAtomicWrite(target.join("classifier-2.json"), secondText)) { println("development close blocked: classifier injection failed"); return 1 }
    }
    let options = CkbAbcdeRunnerOptions(); options.runId = runId; options.groups.clear(); options.groups.add(group)
    let aggregate = aggregateDevelopmentRun(options, runRoot)
    if (!aggregate.ok || aggregate.pendingClassifierCount > 0) { println("development close blocked diagnostics=${aggregate.diagnostics.size} pending=${aggregate.pendingClassifierCount}"); return 1 }
    println("development close written total=164 knowledgeGaps=${aggregate.knowledgeGapCount}"); 0
}

public func runCangjieEvalSingleCaseClose(args: Array<String>): Int64 {
    var caseRoot="";var firstPath="";var secondPath="";var teacherRunId="";var outputRoot=""
    var gapCode="";var interfaceId="";var contentFamily="";var targetVersion="";var i:Int64=0
    while(i<args.size){
        let arg=args[i];if(arg=="cangjie-eval-case-close"){i+=1;continue}
        let known=arg=="--case-root"||arg=="--classifier-a"||arg=="--classifier-b"||arg=="--teacher-run-id"||arg=="--output-root"||arg=="--gap-code"||arg=="--interface-id"||arg=="--content-family"||arg=="--target-version"
        if(!known||i+1>=args.size){println("usage error: invalid cangjie-eval-case-close argument");return 2}
        let value=args[i+1].trimAscii();if(value==""){println("usage error: empty cangjie-eval-case-close value");return 2}
        if(arg=="--case-root"){caseRoot=value}else if(arg=="--classifier-a"){firstPath=value}else if(arg=="--classifier-b"){secondPath=value}else if(arg=="--teacher-run-id"){teacherRunId=value}else if(arg=="--output-root"){outputRoot=value}else if(arg=="--gap-code"){gapCode=value}else if(arg=="--interface-id"){interfaceId=value}else if(arg=="--content-family"){contentFamily=value}else{targetVersion=value};i+=2
    }
    var missing=false;for(v in [caseRoot,firstPath,secondPath,teacherRunId,outputRoot,gapCode,interfaceId,contentFamily,targetVersion]){if(v==""){missing=true}}
    if(missing){
        println("usage error: cangjie-eval-case-close requires all authority arguments");return 2
    }
    if(!triageSingleCasePathAllowed(caseRoot)||!triageSingleCasePathAllowed(firstPath)||!triageSingleCasePathAllowed(secondPath)||!triageSingleCasePathAllowed(outputRoot)||exists(Path(outputRoot))){
        println("case close blocked diagnostic=path_boundary_invalid");return 1
    }
    let caseResult=triageReadText(Path(caseRoot).join("case-result.json"));let evidence=triageReadText(Path(caseRoot).join("result-evidence.json"))
    let first=triageReadText(Path(firstPath));let second=triageReadText(Path(secondPath));let context=triageReadText(Path(caseRoot).join("canonical-task-context.json"))
    if(caseResult==""||evidence==""||first==""||second==""||context==""){println("case close blocked diagnostic=authority_input_missing_or_invalid_encoding");return 1}
    let taskText=try{triageJsonString(JsonValue.fromStr(context).asObject(),"taskText")}catch(_:Exception){""}
    if(taskText==""){println("case close blocked diagnostic=task_context_invalid");return 1}
    let input=CangjieEvalDevelopmentClosureInput();input.caseResultJson=caseResult;input.resultEvidenceJson=evidence;input.firstClassifierJson=first;input.secondClassifierJson=second;input.taskText=taskText
    let failureType=try{triageJsonString(JsonValue.fromStr(evidence).asObject(),"failureType")}catch(_:Exception){""};input.failureSummary=ckbP5CompilerSummary(triageReadText(Path(caseRoot).join("test.log")),failureType)
    input.gapCode=gapCode;input.interfaceId=interfaceId;input.contentFamily=contentFamily;input.targetVersion=targetVersion
    let inputs=ArrayList<CangjieEvalDevelopmentClosureInput>();inputs.add(input);let closure=orchestrateDevelopmentClosure(inputs,teacherRunId)
    if(!closure.ok||closure.knowledgeGapCount!=1||closure.pendingClassifierCount!=0||closure.diagnostics.size!=0||closure.authoritativeGapJsonl.trimAscii()==""){
        println("case close blocked diagnostic=authority_confirmation_failed");return 1
    }
    let stage=outputRoot+".tmp-"+benchmarkGapSha256(closure.authoritativeGapJsonl).replace("sha256:","")
    try{
        if(exists(Path(stage))){_=launch("/bin/rm",["-rf",stage]).wait()};Directory.create(Path(stage),recursive:true)
        if(!triageAtomicWrite(Path(stage).join("development-closure.json"),closure.developmentClosureJson+"\n")||!triageAtomicWrite(Path(stage).join("authority-gap.jsonl"),closure.authoritativeGapJsonl)){throw IllegalStateException("write_failed")}
        if(launch("/bin/mv",[stage,outputRoot]).wait()!=0){throw IllegalStateException("publish_failed")}
    }catch(_:Exception){try{_=launch("/bin/rm",["-rf",stage]).wait()}catch(_:Exception){};println("case close blocked diagnostic=atomic_publish_failed");return 1}
    println("case close written knowledgeGaps=1");0
}

private func triageSingleCasePathAllowed(value:String):Bool{
    let lower=value.toAsciiLower();value.startsWith("/")&&!value.contains("..")&&!lower.contains("/ckb-data")&&!lower.contains("/teacher-solutions")&&!lower.contains("/reference/")&&!lower.contains("/hidden/")
}

private func triageAtomicWrite(path: Path, text: String): Bool {
    let tmpId = benchmarkGapSha256(path.toString() + text).replace("sha256:", "")
    let tmp = path.parent.join(".tmp-${tmpId}")
    try { File.writeTo(tmp, text.toArray()); if (triageReadText(tmp) != text) { _ = launch("/bin/rm", ["-f", tmp.toString()]).wait(); return false }; launch("/bin/mv", ["-f", tmp.toString(), path.toString()]).wait() == 0 } catch (_: Exception) { try { _ = launch("/bin/rm", ["-f", tmp.toString()]).wait() } catch (_: Exception) {}; false }
}

public func renderCkbCompletionEvaluationOutcome(runId:String,caseId:String,group:String,
    datasetVersion:String,completionHash:String,baseStatus:String,plusStatus:String,
    resultHash:String):String {
    let fields="\"schemaVersion\":\"ckb-completion-evaluation-outcome-v1\",\"runId\":\"${triageJsonEscape(runId)}\",\"caseId\":\"${triageJsonEscape(caseId)}\",\"group\":\"${triageJsonEscape(group)}\",\"datasetVersion\":\"${triageJsonEscape(datasetVersion)}\",\"generationProtocol\":\"completion-only-v1\",\"completionHash\":\"${triageJsonEscape(completionHash)}\",\"baseStatus\":\"${triageJsonEscape(baseStatus)}\",\"plusStatus\":\"${triageJsonEscape(plusStatus)}\",\"resultHash\":\"${triageJsonEscape(resultHash)}\""
    let payload="{${fields}}"
    "{${fields},\"outcomeHash\":\"${benchmarkGapSha256(payload)}\"}"
}

public func buildCkbCompletionFailureIndex(runRoot:String,runId:String,groups:ArrayList<String>,
    caseStart:Int64,caseEnd:Int64):(String,String) {
    if(runRoot==""||runId==""||groups.size==0||caseStart<0||caseEnd<caseStart){return("","failure_index_identity_invalid")}
    let identities=HashSet<String>();var index=""
    for(caseIndex in caseStart..=caseEnd){
        let caseId=triageCaseId(caseIndex)
        for(group in groups){
            let identity="${caseId}:${group}";if(identities.contains(identity)){return("","failure_index_duplicate")};identities.add(identity)
            let root=Path(runRoot).join("cases").join(caseId).join(group)
            let outcomeText=triageReadText(root.join("evaluation-outcome.json")).trimAscii()
            if(outcomeText==""){return("","failure_index_outcome_missing")}
            try{
                let outcome=JsonValue.fromStr(outcomeText).asObject()
                let base=triageJsonString(outcome,"baseStatus");let plus=triageJsonString(outcome,"plusStatus")
                let resultText=triageReadText(root.join("result-evidence.json")).trimAscii()
                if(triageJsonString(outcome,"schemaVersion")!="ckb-completion-evaluation-outcome-v1"||
                    triageJsonString(outcome,"runId")!=runId||triageJsonString(outcome,"caseId")!=caseId||
                    triageJsonString(outcome,"group")!=group||resultText==""||
                    triageJsonString(outcome,"resultHash")!=benchmarkGapSha256(resultText)){
                    return("","failure_index_identity_mismatch")
                }
                let canonical=renderCkbCompletionEvaluationOutcome(runId,caseId,group,
                    triageJsonString(outcome,"datasetVersion"),triageJsonString(outcome,"completionHash"),base,plus,
                    triageJsonString(outcome,"resultHash"))
                if(canonical!=outcomeText){
                    return("","failure_index_outcome_hash_mismatch")
                }
                let failureText=triageReadText(root.join("completion-failure.json")).trimAscii()
                var failureHash=""
                if(base=="passed"&&plus=="passed"){
                    if(failureText!=""){return("","failure_index_stale_failure")}
                }else{
                    if(failureText==""){return("","failure_index_failure_missing")}
                    let parsed=parseCkbCompletionFailure(failureText.toArray())
                    if(parsed[1]!="ok"||parsed[0].runId!=runId||parsed[0].caseId!=caseId||
                        parsed[0].datasetVersion!=triageJsonString(outcome,"datasetVersion")||
                        parsed[0].completionHash!=triageJsonString(outcome,"completionHash").replace("sha256:","")||
                        parsed[0].baseStatus!=base||parsed[0].plusStatus!=plus){return("","failure_index_failure_mismatch")}
                    failureHash=parsed[0].evidenceHash
                }
                index+="{\"caseId\":\"${caseId}\",\"group\":\"${triageJsonEscape(group)}\",\"outcomeHash\":\"${triageJsonString(outcome,"outcomeHash")}\",\"failureEvidenceHash\":\"${failureHash}\"}\n"
            }catch(_:Exception){return("","failure_index_malformed")}
        }
    }
    (index,"ok")
}

public func finalizeCkbCompletionFailureIndex(runRoot:String,runId:String,groups:ArrayList<String>,
    caseStart:Int64,caseEnd:Int64):String {
    let built=buildCkbCompletionFailureIndex(runRoot,runId,groups,caseStart,caseEnd)
    if(built[1]!="ok"){return built[1]}
    let target=Path(runRoot).join("completion-failures.jsonl")
    if(exists(target)){return if(triageReadText(target)==built[0]){"ok"}else{"failure_evidence_frozen"}}
    if(triageAtomicWrite(target,built[0])){"ok"}else{"failure_index_persist_failed"}
}

private func triageReadText(path: Path): String {
    if (!exists(path)) { return "" }
    try { String.fromUtf8(File.readFrom(path)) } catch (_: Exception) { "" }
}
private func triageCaseId(index: Int64): String {
    if (index < 10) { return "CJ-HUMANEVAL-00${index}" }
    if (index < 100) { return "CJ-HUMANEVAL-0${index}" }
    "CJ-HUMANEVAL-${index}"
}

public func orchestrateDevelopmentClosure(inputs: ArrayList<CangjieEvalDevelopmentClosureInput>, teacherRunId: String): CangjieEvalDevelopmentClosureResult {
    let output = CangjieEvalDevelopmentClosureResult()
    let closures = ArrayList<CangjieEvalDevelopmentCaseClosure>()
    let workspaces = HashSet<String>(); let sessions = HashSet<String>(); let runtimeHomes = HashSet<String>()
    for (input in inputs) {
        let closure = CangjieEvalDevelopmentCaseClosure()
        try {
            let row = JsonValue.fromStr(input.caseResultJson.trimAscii()).asObject()
            closure.caseId = triageJsonString(row, "caseId")
            let runId = triageJsonString(row, "runId")
            let datasetVersion = triageJsonString(row, "datasetVersion")
            let mode = triageJsonString(row, "runMode").toAsciiLower()
            let workspace = triageJsonString(row, "workspaceId"); let session = triageJsonString(row, "sessionId"); let runtimeHome = triageJsonString(row, "runtimeHomeId")
            let certUnset = match (row.get("certificationPassAt1")) { case Some(value) => value.toString() == "null"; case None => false }
            if (closure.caseId == "" || runId == "" || datasetVersion == "" || mode != "development" || workspace == "" || session == "" || runtimeHome == "" || !certUnset) {
                throw IllegalArgumentException("case_result_contract_invalid")
            }
            if (workspaces.contains(workspace) || sessions.contains(session) || runtimeHomes.contains(runtimeHome)) {
                output.ok = false; output.diagnostics.add("duplicate_isolation_identity:${closure.caseId}"); closure.category = "runner_failure"; closure.route = "runner"; closures.add(closure); continue
            }
            workspaces.add(workspace); sessions.add(session); runtimeHomes.add(runtimeHome)
            let triage = triageEvalFailure(input.resultEvidenceJson)
            if (!triage.ok) { throw IllegalArgumentException("triage:${triage.diagnostic}") }
            let evidence = JsonValue.fromStr(input.resultEvidenceJson.trimAscii()).asObject()
            if (triageJsonString(evidence, "caseId") != closure.caseId || triageJsonString(evidence, "runId") != runId || triageJsonString(evidence, "datasetVersion") != datasetVersion) {
                throw IllegalArgumentException("result_evidence_identity_mismatch")
            }
            closure.category = triage.category; closure.route = triage.route
            closure.developmentPass = triage.category == "none" && triageJsonBool(row, "developmentPass")
            if (triage.category != "none") {
                if (!cangjieEvalBusinessClassificationRequired(triage.category)) {
                    let confirmation = cangjieEvalSealedNonBusinessRoute(input.resultEvidenceJson)
                    if (confirmation.confirmed) {
                        closure.category = confirmation.category; closure.route = confirmation.route
                        closure.classifierFirstCategory = confirmation.firstCategory
                        closure.classifierSecondCategory = confirmation.secondCategory
                        closure.nonKnowledgeRouteConfirmed = true
                        closure.routeEvidenceHash = confirmation.evidenceHash
                    } else {
                        output.diagnostics.add("sealed_route:${closure.caseId}:${confirmation.diagnostic}")
                    }
                } else if (input.firstClassifierJson.trimAscii() == "" || input.secondClassifierJson.trimAscii() == "") {
                    output.pendingClassifierCount += 1
                } else {
                    let confirmation = confirmIndependentClassifierPair(input.firstClassifierJson, input.secondClassifierJson)
                    if (confirmation.confirmed) {
                        closure.category = confirmation.category; closure.route = confirmation.route
                        closure.classifierFirstCategory = confirmation.firstCategory; closure.classifierSecondCategory = confirmation.secondCategory
                        if (confirmation.category == "knowledge_gap") {
                            closure.knowledgeGapConfirmed = true; closure.confirmationEvidenceHash = confirmation.evidenceHash
                            let gap = cangjieEvalConfirmedGapInput(input, closure.caseId, datasetVersion, teacherRunId, confirmation)
                            output.authoritativeGapJsonl += renderAuthoritativeBenchmarkGapInput(gap) + "\n"; output.knowledgeGapCount += 1
                        } else {
                            closure.nonKnowledgeRouteConfirmed = true; closure.routeEvidenceHash = confirmation.evidenceHash
                        }
                    } else { output.diagnostics.add("classifier:${closure.caseId}:${confirmation.diagnostic}") }
                }
            }
        } catch (error: Exception) {
            output.ok = false; output.diagnostics.add("case:${closure.caseId}:${utf8SafePrefix(error.message, 120)}")
        }
        closures.add(closure)
    }
    output.developmentClosureJson = renderDevelopmentClosure(closures)
    output
}

private func cangjieEvalConfirmedGapInput(source: CangjieEvalDevelopmentClosureInput, caseId: String, datasetVersion: String, teacherRunId: String, confirmation: CangjieEvalKnowledgeGapConfirmation): CangjieBenchmarkGapInput {
    let input = CangjieBenchmarkGapInput()
    input.schemaVersion = "ckb-benchmark-gap-v1"; input.datasetVersion = datasetVersion; input.teacherRunId = teacherRunId
    input.candidatePath = "authority/benchmark-gap.jsonl"; input.revision = 1; input.attempt = 1; input.failureTaxonomy = "knowledge_gap"; input.knowledgeGapConfirmations = 2
    input.caseId = caseId; input.taskText = source.taskText; input.compilerOutput = if(source.failureSummary==""){"knowledge_gap"}else{source.failureSummary}; input.missingKnowledge = source.gapCode
    input.interfaceId = source.interfaceId; input.contentFamily = source.contentFamily; input.updateMechanism = "KU-11"; input.targetVersion = source.targetVersion
    input.officialCitation = "https://docs.cangjie-lang.cn/docs/1.0.0/"
    input.evidence = "case=${caseId}|taxonomy=knowledge_gap|independentClassifierEvidence=${confirmation.evidenceHash}|failureSummaryHash=${benchmarkGapSha256(input.compilerOutput)}"
    input.evidenceHash = benchmarkGapSha256(input.evidence); input.candidateHash = canonicalBenchmarkGapCandidateHash(input)
    input
}

public func triageEvalFailure(inputJson: String): CangjieEvalFailureTriageResult {
    let result = CangjieEvalFailureTriageResult()
    let raw = inputJson.trimAscii()
    if (raw == "") { result.diagnostic = "empty_input"; return result }
    if (raw.toRuneArray().size > 262144) { result.diagnostic = "input_too_large"; return result }
    try {
        let object = JsonValue.fromStr(raw).asObject()
        let attempt = triageJsonInt(object, "attempt", -1)
        let runMode = triageJsonString(object, "runMode").toAsciiLower()
        if (attempt < 1 || (runMode != "development" && runMode != "certification") ||
            triageJsonString(object, "caseId") == "" || triageJsonString(object, "runId") == "" ||
            triageJsonString(object, "datasetVersion") == "" || triageJsonString(object, "failureObservation") == "" || !triageHasOutcomeSignal(object)) {
            result.diagnostic = "field_contract_invalid"; return result
        }
        let declaredHash = triageJsonString(object, "resultEvidenceHash").toAsciiLower()
        if (!triageSha256Format(declaredHash) || declaredHash != triageResultEvidenceHash(object)) {
            result.diagnostic = "result_evidence_hash_mismatch"; return result
        }
        result.category = triageCategory(object)
        result.route = routeNonKnowledgeFailure(result.category)
        result.evidenceHash = declaredHash
        result.ok = true
        result.diagnostic = "ok"
    } catch (_: Exception) {
        result.diagnostic = "malformed_json"
    }
    result
}

public func triageEvalFailureFromUtf8(input: Array<UInt8>): CangjieEvalFailureTriageResult {
    try {
        triageEvalFailure(String.fromUtf8(input))
    } catch (_: Exception) {
        let result = CangjieEvalFailureTriageResult()
        result.diagnostic = "invalid_response_encoding"
        result
    }
}

public func confirmIndependentClassifierPair(firstJson: String, secondJson: String): CangjieEvalKnowledgeGapConfirmation {
    let result = CangjieEvalKnowledgeGapConfirmation()
    if (firstJson.toRuneArray().size > 262144 || secondJson.toRuneArray().size > 262144) {
        result.diagnostic = "classifier_evidence_too_large"; return result
    }
    try {
        let first = JsonValue.fromStr(firstJson.trimAscii()).asObject()
        let second = JsonValue.fromStr(secondJson.trimAscii()).asObject()
        let firstId = triageJsonString(first, "classifierId")
        let secondId = triageJsonString(second, "classifierId")
        let firstSource = triageJsonString(first, "sourceEvidenceId")
        let secondSource = triageJsonString(second, "sourceEvidenceId")
        if (firstId == "" || secondId == "" || firstId == secondId || firstSource == "" || secondSource == "" || firstSource == secondSource ||
            triageJsonString(first,"provider")==triageJsonString(second,"provider") || triageJsonString(first,"provenanceHash")==triageJsonString(second,"provenanceHash")) {
            result.diagnostic = "independent_classifier_required"; return result
        }
        if (!triageClassifierContractValid(first) || !triageClassifierContractValid(second) ||
            !ckbP5ClassifierArtifactIdentityValid(firstJson) || !ckbP5ClassifierArtifactIdentityValid(secondJson)) {
            result.diagnostic = "classifier_field_contract_invalid"; return result
        }
        let firstHash = triageJsonString(first, "evidenceHash")
        let secondHash = triageJsonString(second, "evidenceHash")
        let firstConsensus = triageJsonString(first,"consensusHash");let secondConsensus=triageJsonString(second,"consensusHash")
        if (firstHash == "" || secondHash == "" || firstHash == secondHash) {
            result.diagnostic = "classifier_evidence_hash_mismatch"; return result
        }
        if (firstConsensus == "" || secondConsensus == "" ||
            firstConsensus != ckbP5ClassifierArtifactConsensusHash(firstJson) || secondConsensus != ckbP5ClassifierArtifactConsensusHash(secondJson)) {
            result.diagnostic = "classifier_consensus_hash_invalid"; return result
        }
        let firstCategory = triageJsonString(first, "category").toAsciiLower()
        let secondCategory = triageJsonString(second, "category").toAsciiLower()
        if (triageJsonInt(first, "attempt", -1) != 1 || triageJsonInt(second, "attempt", -1) != 1 ||
            triageJsonString(first, "runMode").toAsciiLower() != "development" || triageJsonString(second, "runMode").toAsciiLower() != "development") {
            result.diagnostic = "development_first_attempt_required"; return result
        }
        result.firstCategory = firstCategory; result.secondCategory = secondCategory
        if (secondCategory != firstCategory) {
            let firstRoute = routeNonKnowledgeFailure(firstCategory); let secondRoute = routeNonKnowledgeFailure(secondCategory)
            if (firstCategory == "knowledge_gap" || secondCategory == "knowledge_gap" || firstRoute != secondRoute) {
                result.diagnostic = "classifier_disagreement"; return result
            }
            let firstAgreement = triageClassifierRouteAgreementHash(first, firstRoute)
            let secondAgreement = triageClassifierRouteAgreementHash(second, secondRoute)
            if (firstAgreement != secondAgreement) {
                result.diagnostic = "classifier_semantic_disagreement"; return result
            }
            result.confirmed = true; result.diagnostic = "nonknowledge_route_consensus"; result.category = firstCategory
            result.route = firstRoute; result.nonKnowledgeRouteConsensus = true; result.evidenceHash = firstAgreement
            return result
        }
        let firstAgreement = triageClassifierAgreementHash(first)
        let secondAgreement = triageClassifierAgreementHash(second)
        if (firstAgreement != secondAgreement) {
            result.diagnostic = "classifier_semantic_disagreement"; return result
        }
        if (firstCategory == "knowledge_gap" && (!triageK4Eligible(first) || !triageK4Eligible(second))) {
            result.diagnostic = "knowledge_policy_not_satisfied"; return result
        }
        result.confirmed = true
        result.diagnostic = "ok"
        result.category = firstCategory
        result.route = routeNonKnowledgeFailure(firstCategory)
        result.nonKnowledgeRouteConsensus = firstCategory != "knowledge_gap"
        result.evidenceHash = firstAgreement
    } catch (_: Exception) {
        result.diagnostic = "malformed_classifier_evidence"
    }
    result
}

// Independent classifiers can choose different eligible K4 families and official citation pages
// for the same root cause. Agreement binds the failure identity and publication policy facts;
// Teacher extraction later owns the canonical family, citation and reusable knowledge text.
private func triageClassifierAgreementHash(object: JsonObject): String {
    let canonical = triageCanonicalPart(triageJsonString(object, "category").toAsciiLower()) +
        triageCanonicalPart(triageJsonString(object, "caseId")) +
        triageCanonicalPart(triageJsonString(object, "runId")) +
        triageCanonicalPart(triageJsonString(object, "datasetVersion")) +
        triageCanonicalPart("${triageJsonInt(object, "attempt", -1)}") +
        triageCanonicalPart(triageJsonString(object, "runMode").toAsciiLower()) +
        triageCanonicalPart(triageJsonString(object, "studentSourceHash").toAsciiLower()) +
        triageCanonicalPart(triageJsonString(object, "resultEvidenceHash").toAsciiLower()) +
        triageCanonicalPart(triageJsonString(object, "failureObservation")) +
        triageCanonicalPart("${triageJsonBool(object, "reusable")}") +
        triageCanonicalPart(triageJsonString(object, "sourceClass").toAsciiLower()) +
        triageCanonicalPart("${triageJsonBool(object, "purificationPassed")}") +
        triageCanonicalPart(triageJsonString(object, "targetVersion")) +
        triageCanonicalPart(triageJsonString(object, "evidenceId"))
    triageSha256(canonical)
}

private func triageClassifierRouteAgreementHash(object: JsonObject, route: String): String {
    let canonical = triageCanonicalPart(route) +
        triageCanonicalPart(triageJsonString(object, "caseId")) +
        triageCanonicalPart(triageJsonString(object, "runId")) +
        triageCanonicalPart(triageJsonString(object, "datasetVersion")) +
        triageCanonicalPart("${triageJsonInt(object, "attempt", -1)}") +
        triageCanonicalPart(triageJsonString(object, "runMode").toAsciiLower()) +
        triageCanonicalPart(triageJsonString(object, "studentSourceHash").toAsciiLower()) +
        triageCanonicalPart(triageJsonString(object, "resultEvidenceHash").toAsciiLower()) +
        triageCanonicalPart(triageJsonString(object, "failureObservation"))
    triageSha256(canonical)
}

public func confirmKnowledgeGap(firstJson: String, secondJson: String): CangjieEvalKnowledgeGapConfirmation {
    let result = confirmIndependentClassifierPair(firstJson, secondJson)
    if (result.confirmed && result.category != "knowledge_gap") {
        result.confirmed = false; result.diagnostic = "knowledge_gap_not_confirmed"
    }
    result
}

public func routeNonKnowledgeFailure(category: String): String {
    let value = category.trimAscii().toAsciiLower()
    if (value == "knowledge_gap" || value == "none") { return value }
    if (value == "retrieval_failure") { return "retrieval" }
    if (value == "reasoning_failure" || value == "compile_error" || value == "unit_failure" || value == "model_empty") { return "reasoning" }
    if (value == "dataset_failure") { return "dataset" }
    if (value == "runner_failure") { return "runner" }
    if (value == "environment_failure") { return "environment" }
    if (value == "protocol_violation" || value == "malformed_tool_payload") { return "protocol" }
    if (value == "tool_error") { return "tool" }
    if (value == "evidence_missing") { return "retrieval" }
    if (value == "timeout") { return "timeout" }
    "protocol"
}

public func cangjieEvalBusinessClassificationRequired(category: String): Bool {
    let value = category.trimAscii().toAsciiLower()
    value == "knowledge_gap" || value == "reasoning_failure" ||
        value == "compile_error" || value == "unit_failure"
}

public func cangjieEvalSealedNonBusinessRoute(
    resultEvidenceJson: String): CangjieEvalKnowledgeGapConfirmation {
    let confirmation = CangjieEvalKnowledgeGapConfirmation()
    let triage = triageEvalFailure(resultEvidenceJson)
    if (!triage.ok) {
        confirmation.diagnostic = "sealed_result_evidence_invalid"
        return confirmation
    }
    if (triage.category == "none" ||
        cangjieEvalBusinessClassificationRequired(triage.category)) {
        confirmation.diagnostic = "business_classification_required"
        return confirmation
    }
    confirmation.confirmed = true
    confirmation.diagnostic = "sealed_nonbusiness_route"
    confirmation.category = triage.category
    confirmation.route = triage.route
    confirmation.firstCategory = "not_run"
    confirmation.secondCategory = "not_run"
    confirmation.nonKnowledgeRouteConsensus = true
    confirmation.evidenceHash = benchmarkGapSha256(
        triageCanonicalPart("ckb-p5-sealed-nonbusiness-route-v1") +
        triageCanonicalPart(triage.category) +
        triageCanonicalPart(triage.route) +
        triageCanonicalPart(triage.evidenceHash))
    confirmation
}

public func renderDevelopmentClosure(cases: ArrayList<CangjieEvalDevelopmentCaseClosure>): String {
    var passed: Int64 = 0
    var knowledgeCandidates: Int64 = 0
    var rows = ""
    var diagnostics = ""
    var invalidCount: Int64 = 0
    for (i in 0..cases.size) {
        let item = cases[i]
        let confirmationHashValid = triageSha256Format(item.confirmationEvidenceHash)
        let routeHashValid = triageSha256Format(item.routeEvidenceHash)
        let invalid = item.caseId.trimAscii() == "" ||
            (item.developmentPass && item.category != "none") ||
            (item.knowledgeGapConfirmed && (item.developmentPass || item.category != "knowledge_gap" || !confirmationHashValid)) ||
            (!item.knowledgeGapConfirmed && item.confirmationEvidenceHash != "") ||
            (item.nonKnowledgeRouteConfirmed && (item.developmentPass || item.knowledgeGapConfirmed || item.route == "knowledge_gap" || item.route == "none" ||
                item.classifierFirstCategory == "" || item.classifierSecondCategory == "" || !routeHashValid)) ||
            (!item.nonKnowledgeRouteConfirmed && item.routeEvidenceHash != "")
        if (invalid) {
            invalidCount += 1
            if (diagnostics != "") { diagnostics += "," }
            diagnostics += "\"case_state_conflict:${triageJsonEscape(item.caseId)}\""
        } else {
            if (item.developmentPass) { passed += 1 }
            if (item.knowledgeGapConfirmed) { knowledgeCandidates += 1 }
        }
        if (i > 0) { rows += "," }
        rows += "{\"caseId\":\"${triageJsonEscape(item.caseId)}\",\"developmentPass\":${item.developmentPass},\"category\":\"${triageJsonEscape(item.category)}\",\"route\":\"${triageJsonEscape(item.route)}\",\"knowledgeGapConfirmed\":${item.knowledgeGapConfirmed},\"confirmationEvidenceHash\":\"${triageJsonEscape(item.confirmationEvidenceHash)}\",\"classifierFirstCategory\":\"${triageJsonEscape(item.classifierFirstCategory)}\",\"classifierSecondCategory\":\"${triageJsonEscape(item.classifierSecondCategory)}\",\"nonKnowledgeRouteConfirmed\":${item.nonKnowledgeRouteConfirmed},\"routeEvidenceHash\":\"${triageJsonEscape(item.routeEvidenceHash)}\",\"valid\":${!invalid}}"
    }
    let closed = cases.size > 0 && invalidCount == 0 && passed == cases.size
    "{\"developmentClosed\":${closed},\"developmentPassed\":${passed},\"developmentTotal\":${cases.size},\"knowledgeCandidateCount\":${knowledgeCandidates},\"invalidCaseCount\":${invalidCount},\"diagnostics\":[${diagnostics}],\"certifiedPassAt1\":null,\"certificationStatus\":\"unset\",\"cases\":[${rows}]}"
}

public func cangjieEvalTriageClassifierEvidenceHash(classifierJson: String): String {
    ckbP5ClassifierArtifactEvidenceHash(classifierJson)
}

public func cangjieEvalTriageResultEvidenceHash(inputJson: String): String {
    try { triageResultEvidenceHash(JsonValue.fromStr(inputJson.trimAscii()).asObject()) } catch (_: Exception) { "" }
}

public func cangjieEvalAuthoritativeFailureCategory(inputJson: String): String {
    try { triageCategory(JsonValue.fromStr(inputJson.trimAscii()).asObject()) } catch (_: Exception) { "" }
}

private func triageCategory(object: JsonObject): String {
    if (triageJsonBool(object, "protocolViolation")) { return "protocol_violation" }
    if (triageJsonBool(object, "timedOut")) { return "timeout" }
    if (triageJsonBool(object, "malformedToolPayload")) { return "malformed_tool_payload" }
    if (triageJsonBool(object, "toolFailure")) { return "tool_error" }
    if (triageJsonBool(object, "emptyModelResponse")) { return "model_empty" }
    if (triageJsonBool(object, "zeroKnowledgeHits")) { return "evidence_missing" }
    if (triageJsonBool(object, "datasetFailure")) { return "dataset_failure" }
    if (triageJsonBool(object, "runnerFailure")) { return "runner_failure" }
    if (triageJsonBool(object, "environmentFailure")) { return "environment_failure" }
    if (triageJsonBool(object, "suspectedKnowledgeGap")) { return "knowledge_gap" }
    if (triageJsonBool(object, "reasoningFailure")) { return "reasoning_failure" }
    let failureType = triageJsonString(object, "failureType").toAsciiLower()
    if (failureType == "compile_error" || failureType == "unit_failure") { return failureType }
    if (triageJsonBool(object, "unitPass") && triageJsonInt(object, "attempt", -1) == 1) { return "none" }
    "reasoning_failure"
}

private func triageK4Eligible(object: JsonObject): Bool {
    let families = HashSet<String>(["syntax", "standard_library", "stdx", "toolchain", "compiler_diagnostic", "version_migration", "engineering_practice"])
    let family = triageJsonString(object, "knowledgeFamily").toAsciiLower()
    let sourceClass = triageJsonString(object, "sourceClass").toAsciiLower()
    let citation = triageJsonString(object, "citation").toAsciiLower()
    if (triageJsonString(object, "canonicalKnowledgeId") == "" || triageJsonString(object, "targetVersion") == "" ||
        triageJsonString(object, "evidenceId") == "" || !families.contains(family) || !triageJsonBool(object, "reusable") ||
        !triageJsonBool(object, "purificationPassed") || triageForbiddenKnowledgeEvidence(object)) { return false }
    if (sourceClass == "official") { return citation.startsWith("https://docs.cangjie-lang.cn/") }
    if (sourceClass == "approved_trusted") { return citation.startsWith("https://github.com/dyingchinese/cangjie-stdx") }
    false
}

private func triageForbiddenKnowledgeEvidence(object: JsonObject): Bool {
    let raw = triageJsonString(object, "knowledgeText") + "\n" + triageJsonString(object, "exampleText") + "\n" +
        triageJsonString(object, "testText") + "\n" + triageJsonString(object, "publishableMetadata")
    let lowered = raw.toAsciiLower()
    lowered.contains("cj-humaneval-") || lowered.contains("canonical_solution") || lowered.contains("hidden_test") ||
        lowered.contains("hidden assertion") || lowered.contains("teacher-solutions") || lowered.contains("/reference/")
}

private func triageClassifierEvidenceHash(object: JsonObject): String {
    let canonical = triageCanonicalPart(triageJsonString(object, "category").toAsciiLower()) +
        triageCanonicalPart(triageJsonString(object, "caseId")) +
        triageCanonicalPart(triageJsonString(object, "runId")) +
        triageCanonicalPart(triageJsonString(object, "datasetVersion")) +
        triageCanonicalPart("${triageJsonInt(object, "attempt", -1)}") +
        triageCanonicalPart(triageJsonString(object, "runMode").toAsciiLower()) +
        triageCanonicalPart(triageJsonString(object, "resultEvidenceHash").toAsciiLower()) +
        triageCanonicalPart(triageJsonString(object, "failureObservation")) +
        triageCanonicalPart(triageJsonString(object, "knowledgeFamily").toAsciiLower()) +
        triageCanonicalPart("${triageJsonBool(object, "reusable")}") +
        triageCanonicalPart(triageJsonString(object, "sourceClass").toAsciiLower()) +
        triageCanonicalPart(triageJsonString(object, "citation").toAsciiLower()) +
        triageCanonicalPart("${triageJsonBool(object, "purificationPassed")}") +
        triageCanonicalPart(triageJsonString(object, "canonicalKnowledgeId")) +
        triageCanonicalPart(triageJsonString(object, "targetVersion")) +
        triageCanonicalPart(triageJsonString(object, "evidenceId")) +
        triageCanonicalPart("${triageJsonBool(object, "positiveTestPassed")}") +
        triageCanonicalPart("${triageJsonBool(object, "negativeTestPassed")}") +
        triageCanonicalPart("${triageJsonBool(object, "boundaryTestPassed")}") +
        triageCanonicalPart(triageJsonString(object, "knowledgeText")) +
        triageCanonicalPart(triageJsonString(object, "exampleText")) +
        triageCanonicalPart(triageJsonString(object, "testText")) +
        triageCanonicalPart(triageJsonString(object, "publishableMetadata"))
    triageSha256(canonical)
}

private func triageClassifierContractValid(object: JsonObject): Bool {
    let mode = triageJsonString(object, "runMode").toAsciiLower()
    triageJsonString(object,"schemaVersion")=="ckb-p5-classifier-v1" && triageKnownCategory(triageJsonString(object, "category")) && triageJsonString(object, "caseId") != "" &&
        triageJsonString(object, "runId") != "" && triageJsonString(object, "datasetVersion") != "" &&
        triageJsonInt(object, "attempt", -1) >= 1 && (mode == "development" || mode == "certification") &&
        (triageJsonString(object,"studentSourceHash")==""||triageSha256Format(triageJsonString(object,"studentSourceHash").toAsciiLower())) &&
        triageJsonString(object, "failureObservation") != "" && triageSha256Format(triageJsonString(object, "resultEvidenceHash").toAsciiLower()) &&
        triageSha256Format(triageJsonString(object, "evidenceHash").toAsciiLower())
}
private func triageKnownCategory(category: String): Bool {
    let value = category.toAsciiLower()
    value == "knowledge_gap" || value == "retrieval_failure" || value == "reasoning_failure" || value == "dataset_failure" || value == "runner_failure" ||
        value == "environment_failure" || value == "protocol_violation" || value == "malformed_tool_payload" || value == "tool_error" ||
        value == "evidence_missing" || value == "timeout" || value == "model_empty" || value == "compile_error" || value == "unit_failure" || value == "none"
}

private func triageResultEvidenceHash(object: JsonObject): String {
    let canonical = triageCanonicalPart(triageJsonString(object, "caseId")) + triageCanonicalPart(triageJsonString(object, "runId")) +
        triageCanonicalPart(triageJsonString(object, "datasetVersion")) + triageCanonicalPart("${triageJsonInt(object, "attempt", -1)}") +
        triageCanonicalPart(triageJsonString(object, "runMode").toAsciiLower()) + triageCanonicalPart(triageJsonString(object, "failureObservation")) +
        triageCanonicalPart("${triageJsonBool(object, "protocolViolation")}") + triageCanonicalPart("${triageJsonBool(object, "timedOut")}") +
        triageCanonicalPart("${triageJsonBool(object, "malformedToolPayload")}") + triageCanonicalPart("${triageJsonBool(object, "toolFailure")}") +
        triageCanonicalPart("${triageJsonBool(object, "emptyModelResponse")}") + triageCanonicalPart("${triageJsonBool(object, "zeroKnowledgeHits")}") +
        triageCanonicalPart("${triageJsonBool(object, "datasetFailure")}") + triageCanonicalPart("${triageJsonBool(object, "runnerFailure")}") +
        triageCanonicalPart("${triageJsonBool(object, "environmentFailure")}") + triageCanonicalPart("${triageJsonBool(object, "suspectedKnowledgeGap")}") +
        triageCanonicalPart(triageJsonString(object, "retrievalDiagnostic")) + triageCanonicalPart(triageJsonString(object, "retrievalEvidenceHash")) +
        triageCanonicalPart("${triageJsonBool(object, "reasoningFailure")}") + triageCanonicalPart(triageJsonString(object, "failureType").toAsciiLower()) +
        triageCanonicalPart("${triageJsonBool(object, "unitPass")}")
    triageSha256(canonical)
}
private func triageHasOutcomeSignal(object: JsonObject): Bool {
    triageJsonBool(object, "protocolViolation") || triageJsonBool(object, "timedOut") || triageJsonBool(object, "malformedToolPayload") ||
        triageJsonBool(object, "toolFailure") || triageJsonBool(object, "emptyModelResponse") || triageJsonBool(object, "zeroKnowledgeHits") ||
        triageJsonBool(object, "datasetFailure") || triageJsonBool(object, "runnerFailure") || triageJsonBool(object, "environmentFailure") ||
        triageJsonBool(object, "suspectedKnowledgeGap") || triageJsonBool(object, "reasoningFailure") ||
        triageJsonString(object, "failureType") != "" || triageJsonBool(object, "unitPass") || triageJsonFieldPresent(object, "unitPass")
}
private func triageJsonFieldPresent(object: JsonObject, field: String): Bool { match (object.get(field)) { case Some(_) => true; case None => false } }
private func triageSha256Format(value: String): Bool {
    let runes = value.toRuneArray(); if (runes.size != 71 || !value.startsWith("sha256:")) { return false }
    for (i in 7..71) { let ch = runes[i]; if (!((ch >= r'0' && ch <= r'9') || (ch >= r'a' && ch <= r'f'))) { return false } }
    true
}
private func triageCanonicalPart(value: String): String { "${value.toArray().size}:${value}" }
private func triageSha256(value: String): String {
    let digest = SHA256(); digest.write(value.toArray()); let out = StringBuilder()
    for (byte in digest.finish()) { out.append(triageHex(byte / UInt8(16))); out.append(triageHex(byte % UInt8(16))) }
    "sha256:${out.toString()}"
}
private func triageHex(value: UInt8): String { "0123456789abcdef".toRuneArray()[Int64(value)].toString() }
private func triageJsonString(object: JsonObject, field: String): String { match (object.get(field)) { case Some(value) => value.asString().getValue().trimAscii(); case None => "" } }
private func triageJsonBool(object: JsonObject, field: String): Bool { match (object.get(field)) { case Some(value) => value.asBool().getValue(); case None => false } }
private func triageJsonInt(object: JsonObject, field: String, fallback: Int64): Int64 { match (object.get(field)) { case Some(value) => value.asInt().getValue(); case None => fallback } }
private func triageJsonEscape(value: String): String { value.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t") }
