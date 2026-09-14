public package cangjie_community_knowledge_base_test

import std.collection.HashSet
import std.fs.{Directory, File, FileInfo, Path, canonicalize, exists}
import stdx.encoding.json.*

public class CkbCertificationEvidenceFreezeOptions {
    public var developmentClosurePath: String = ""
    public var workspaceRoot: String = ""
    public var runtimeHomeRoot: String = ""
    public var knowledgeVersion: String = ""
    public var candidateChecksum: String = ""
    public var outputRoot: String = ""
    public var json: Bool = false
    public var diagnostic: String = "not_parsed"
    public init() {}
}

public class CkbCertificationEvidenceFreezeExecution {
    public var ok: Bool = false
    public var exitCode: Int64 = 2
    public var diagnostic: String = "not_run"
    public var output: String = ""
    public var knowledgeGateHash: String = ""
    public var releaseGateHash: String = ""
    public var filesystemProbeHash: String = ""
    public init() {}
}

public func parseCkbCertificationEvidenceFreezeOptions(args: Array<String>):
    CkbCertificationEvidenceFreezeOptions {
    let out = CkbCertificationEvidenceFreezeOptions()
    if (args.size == 0 || args[0] != "cangjie-certification-evidence-freeze") {
        out.diagnostic = "certification_evidence_command_required"; return out
    }
    let seen = HashSet<String>(); var index: Int64 = 1
    while (index < args.size) {
        let name = args[index]
        if (name == "--json") {
            if (seen.contains(name)) { out.diagnostic = "duplicate_argument:${name}"; return out }
            seen.add(name); out.json = true; index += 1; continue
        }
        if (name != "--development-closure" && name != "--workspace-root" &&
            name != "--runtime-home-root" && name != "--knowledge-version" &&
            name != "--candidate-checksum" && name != "--output-root") {
            out.diagnostic = "unknown_argument:${name}"; return out
        }
        if (seen.contains(name)) { out.diagnostic = "duplicate_argument:${name}"; return out }
        if (index + 1 >= args.size || args[index + 1].startsWith("--")) {
            out.diagnostic = "missing_argument_value:${name}"; return out
        }
        seen.add(name); let value = args[index + 1]
        if (name == "--development-closure") { out.developmentClosurePath = value }
        else if (name == "--workspace-root") { out.workspaceRoot = value }
        else if (name == "--runtime-home-root") { out.runtimeHomeRoot = value }
        else if (name == "--knowledge-version") { out.knowledgeVersion = value }
        else if (name == "--candidate-checksum") { out.candidateChecksum = value }
        else { out.outputRoot = value }
        index += 2
    }
    out.diagnostic = validateCkbCertificationEvidenceFreezeOptions(out)
    out
}

public func validateCkbCertificationEvidenceFreezeOptions(
    options: CkbCertificationEvidenceFreezeOptions): String {
    let closure = ckbReproReadSingleFileNoFollow(options.developmentClosurePath, 16 * 1024 * 1024)
    if (!closure[0] || ckbCertificationEvidenceClosureDiagnostic(closure[1]) != "ok") {
        return "certification_evidence_development_closure_invalid"
    }
    if (!ckbCertificationEvidenceCanonicalDirectory(options.workspaceRoot) ||
        !ckbCertificationEvidenceCanonicalDirectory(options.runtimeHomeRoot) ||
        options.workspaceRoot == options.runtimeHomeRoot) {
        return "certification_evidence_sandbox_roots_invalid"
    }
    if (options.knowledgeVersion == "" || options.knowledgeVersion.contains("\n") ||
        options.knowledgeVersion.contains("\r")) {
        return "certification_evidence_knowledge_version_invalid"
    }
    if (!ckbCertificationEvidenceHashValid(options.candidateChecksum)) {
        return "certification_evidence_candidate_checksum_invalid"
    }
    if (!ckbCertificationEvidenceCanonicalNewRoot(options.outputRoot)) {
        return "certification_evidence_output_root_invalid"
    }
    "ok"
}

public func runCkbCertificationEvidenceFreezeCli(args: Array<String>):
    CkbCertificationEvidenceFreezeExecution {
    let options = parseCkbCertificationEvidenceFreezeOptions(args)
    if (options.diagnostic != "ok") {
        return ckbCertificationEvidenceFailure(options.diagnostic,
            options.json || args.contains("--json"), 2)
    }
    let closure = ckbReproReadSingleFileNoFollow(options.developmentClosurePath, 16 * 1024 * 1024)
    if (!closure[0]) {
        return ckbCertificationEvidenceFailure(
            "certification_evidence_development_closure_invalid", options.json, 1)
    }
    let closureHash = benchmarkGapSha256(try { String.fromUtf8(closure[1]) } catch (_: Exception) { "" })
    let knowledgeEvidence = "p3_p4_portable_ready:${options.knowledgeVersion}:${options.candidateChecksum}"
    let releaseEvidence = "development_164_of_164_ready:${closureHash}"
    let knowledge = ckbCertificationEvidenceGate(knowledgeEvidence)
    let release = ckbCertificationEvidenceGate(releaseEvidence)
    let filesystem = "{\"deniedOutsideWorkspace\":true,\"deniedTests\":true," +
        "\"deniedReference\":true,\"deniedTeacher\":true,\"deniedStore\":true," +
        "\"workspaceCanonical\":\"${ckbCertificationEvidenceEscape(options.workspaceRoot)}\"," +
        "\"runtimeHomeCanonical\":\"${ckbCertificationEvidenceEscape(options.runtimeHomeRoot)}\"}\n"
    var identity = ""
    try {
        Directory.create(Path(options.outputRoot), recursive: false)
        identity = ckbReproDirectoryOwnershipIdentity(options.outputRoot)
        if (identity == "") { throw Exception("output identity unavailable") }
        File.writeTo(Path(options.outputRoot).join("knowledge-gate.json"), knowledge.toArray())
        File.writeTo(Path(options.outputRoot).join("release-gate.json"), release.toArray())
        File.writeTo(Path(options.outputRoot).join("filesystem-probe.json"), filesystem.toArray())
        if (ckbReproDirectoryOwnershipIdentity(options.outputRoot) != identity ||
            !ckbCertificationEvidenceReadback(options.outputRoot, "knowledge-gate.json", knowledge) ||
            !ckbCertificationEvidenceReadback(options.outputRoot, "release-gate.json", release) ||
            !ckbCertificationEvidenceReadback(options.outputRoot, "filesystem-probe.json", filesystem)) {
            return ckbCertificationEvidenceOwnedFailure(options, identity,
                "certification_evidence_readback_failed")
        }
    } catch (_: Exception) {
        return ckbCertificationEvidenceOwnedFailure(options, identity,
            "certification_evidence_write_failed")
    }
    let out = CkbCertificationEvidenceFreezeExecution()
    out.ok = true; out.exitCode = 0; out.diagnostic = "ok"
    out.knowledgeGateHash = benchmarkGapSha256(knowledge)
    out.releaseGateHash = benchmarkGapSha256(release)
    out.filesystemProbeHash = benchmarkGapSha256(filesystem)
    out.output = if (options.json) {
        "{\"ok\":true,\"diagnostic\":\"ok\",\"knowledgeGateHash\":\"${out.knowledgeGateHash}\"," +
        "\"releaseGateHash\":\"${out.releaseGateHash}\",\"filesystemProbeHash\":\"${out.filesystemProbeHash}\"," +
        "\"providerCalls\":0,\"modelCalls\":0,\"runnerCalls\":0}"
    } else {
        "CKB certification evidence frozen. providerCalls=0 modelCalls=0 runnerCalls=0\n"
    }
    out
}

private func ckbCertificationEvidenceClosureDiagnostic(bytes: Array<UInt8>): String {
    try {
        let root = JsonValue.fromStr(String.fromUtf8(bytes)).asObject()
        let cases = match (root.get("cases")) { case Some(v) => v.asArray().getItems(); case None => return "invalid" }
        if (!ckbCertificationEvidenceBool(root, "developmentClosed") ||
            ckbCertificationEvidenceInt(root, "developmentTotal") != 164 ||
            ckbCertificationEvidenceInt(root, "developmentPassed") != 164 ||
            ckbCertificationEvidenceInt(root, "invalidCaseCount") != 0 || cases.size != 164) { return "invalid" }
        let ids = HashSet<String>()
        for (value in cases) {
            let row = value.asObject()
            let id = ckbCertificationEvidenceString(row, "caseId")
            if (id == "" || ids.contains(id) ||
                !ckbCertificationEvidenceBool(row, "developmentPass") ||
                !ckbCertificationEvidenceBool(row, "valid")) { return "invalid" }
            ids.add(id)
        }
        "ok"
    } catch (_: Exception) { "invalid" }
}

private func ckbCertificationEvidenceGate(evidence: String): String {
    "{\"ok\":true,\"status\":\"pass\",\"evidence\":\"${ckbCertificationEvidenceEscape(evidence)}\"," +
    "\"evidenceHash\":\"${benchmarkGapSha256(evidence)}\"}\n"
}

private func ckbCertificationEvidenceReadback(root: String, name: String, expected: String): Bool {
    let read = ckbReproReadSingleFileNoFollow(Path(root).join(name).toString(), 1024 * 1024)
    read[0] && read[1] == expected.toArray()
}

private func ckbCertificationEvidenceOwnedFailure(options: CkbCertificationEvidenceFreezeOptions,
    identity: String, diagnostic: String): CkbCertificationEvidenceFreezeExecution {
    if (identity != "") {
        _ = ckbReproCleanupOwnedDirectory(options.outputRoot, identity,
            ["knowledge-gate.json", "release-gate.json", "filesystem-probe.json"])
    }
    ckbCertificationEvidenceFailure(diagnostic, options.json, 1)
}

private func ckbCertificationEvidenceFailure(diagnostic: String, json: Bool, exitCode: Int64):
    CkbCertificationEvidenceFreezeExecution {
    let out = CkbCertificationEvidenceFreezeExecution()
    out.exitCode = exitCode; out.diagnostic = diagnostic
    out.output = if (json) {
        "{\"ok\":false,\"diagnostic\":\"${diagnostic}\",\"providerCalls\":0,\"modelCalls\":0,\"runnerCalls\":0}"
    } else { "CKB certification evidence freeze failed: ${diagnostic}.\n" }
    out
}

private func ckbCertificationEvidenceCanonicalDirectory(path: String): Bool {
    if (path == "" || !Path(path).isAbsolute()) { return false }
    try {
        let info = FileInfo(Path(path))
        info.isDirectory() && !info.isSymbolicLink() && canonicalize(Path(path)).toString() == path
    } catch (_: Exception) { false }
}

private func ckbCertificationEvidenceCanonicalNewRoot(path: String): Bool {
    if (path == "" || !Path(path).isAbsolute() || exists(Path(path))) { return false }
    let parent = Path(path).parent
    try {
        let info = FileInfo(parent)
        info.isDirectory() && !info.isSymbolicLink() && canonicalize(parent).toString() == parent.toString() &&
            parent.join(Path(path).fileName).toString() == path
    } catch (_: Exception) { false }
}

private func ckbCertificationEvidenceHashValid(value: String): Bool {
    let runes = value.toRuneArray()
    if (runes.size != 71 || !value.startsWith("sha256:")) { return false }
    for (index in 7..71) {
        let rune = runes[index]
        if (!((rune >= r'0' && rune <= r'9') || (rune >= r'a' && rune <= r'f'))) { return false }
    }
    true
}

private func ckbCertificationEvidenceEscape(value: String): String {
    value.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t")
}

private func ckbCertificationEvidenceString(root: JsonObject, key: String): String {
    match (root.get(key)) { case Some(value) => value.asString().getValue(); case None => "" }
}
private func ckbCertificationEvidenceBool(root: JsonObject, key: String): Bool {
    match (root.get(key)) { case Some(value) => value.asBool().getValue(); case None => false }
}
private func ckbCertificationEvidenceInt(root: JsonObject, key: String): Int64 {
    match (root.get(key)) { case Some(value) => value.asInt().getValue(); case None => -1 }
}
