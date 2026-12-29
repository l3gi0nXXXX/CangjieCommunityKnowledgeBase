package cangjie_community_knowledge_base_test

import std.collection.{ArrayList, HashMap, HashSet}
import std.fs.{Directory, File, OpenMode, Path, canonicalize, exists, remove}
import std.sort.*
import stdx.crypto.digest.SHA256
import stdx.encoding.json.*

public class CkbReproBuildInputAsset {
    public var role: String = ""
    public var relativePath: String = ""
    public var size: Int64 = -1
    public var sha256: String = ""
    public init() {}
}

public class CkbReproBuildInputManifest {
    public var schemaVersion: String = ""
    public var candidateVersion: String = ""
    public var targetVersion: String = ""
    public var expectedRawCount: Int64 = -1
    public let assets = ArrayList<CkbReproBuildInputAsset>()
    public init() {}
}

public class CkbReproBuildContract {
    public var schemaVersion: String = ""
    public var candidateVersion: String = ""
    public var targetVersion: String = ""
    public var expectedRawCount: Int64 = -1
    public var sourceLockHash: String = ""
    public var sourceMaterialsHash: String = ""
    public var knowledgeInventoryHash: String = ""
    public var knowledgeSelectionHash: String = ""
    public var portablePolicyHash: String = ""
    public var apiRoutesHash: String = ""
    public var assemblerIdentityHash: String = ""
    public var privateAuthorityIdentityHash: String = ""
    public init() {}
}

public class CkbReproPrivateBuildContext {
    private var authorized: Bool = false
    private var authority: CkbReproPrivateBuildAuthority =
        CkbReproPrivateBuildAuthority()
    public init() {}
    init(authority: CkbReproPrivateBuildAuthority) {
        this.authorized = true; this.authority = authority
    }
    func permitsBuild(): Bool { this.authorized }
    func buildAuthority(): CkbReproPrivateBuildAuthority { this.authority }
}

public class CkbReproPrivateBuildAuthority {
    public var evalSupport: CangjieEvalSupportSnapshot =
        CangjieEvalSupportSnapshot()
    public var leakage: CangjieBenchmarkLeakageAuthority =
        CangjieBenchmarkLeakageAuthority()
    public var leakageHash: String = ""
    public var pathContext: CkbPortablePathContext = CkbPortablePathContext()
    public var temporaryRoot: String = ""
    public var outputRoot: String = ""
    public init() {}
}

private func issueCkbReproPrivateBuildContext(
    authority: CkbReproPrivateBuildAuthority): CkbReproPrivateBuildContext {
    CkbReproPrivateBuildContext(authority)
}

public class CkbReproOwnedSourceMaterials {
    public var ok: Bool = false
    public var diagnostic: String = "source_materials_not_materialized"
    public var root: String = ""
    public var proofHash: String = ""
    public init() {}
}

public interface CkbReproSourceMaterialReadHandle {
    func read(maxBytes: Int64): Array<UInt8>
    func noFollow(): Bool
    func identity(): String
    func observedIdentity(): String
    func close(): Unit
}

public interface CkbReproMaterializingSourceBackend <:
    CkbReproSourceMaterialBackend {
    func open(entry: CkbReproSourceMaterialEntry):
        CkbReproSourceMaterialReadHandle
}

public class CkbReproActualSourceRecords {
    public var ok: Bool = false
    public var diagnostic: String = "source_records_not_assembled"
    public let typed = ArrayList<CangjieTypedRecord>()
    public let raw = ArrayList<RawRecord>()
    public init() {}
}

public class CkbReproKnowledgeInventoryLoadResult {
    public var contract: CkbReproContractResult = CkbReproContractResult()
    public let rows = ArrayList<CkbReproKnowledgeInventoryRow>()
    public var size: Int64 = 0
    public var sha256: String = ""
    public init() {}
}

public class CkbReproActualCoverageResult {
    public var ok: Bool = false
    public var diagnostic: String = "actual_record_coverage_not_validated"
    public var actualCount: Int64 = 0
    public var selectedCount: Int64 = 0
    public var excludedCount: Int64 = 0
    public init() {}
}

public class CkbReproCapturedBuildInput {
    public var contract: CkbReproContractResult = CkbReproContractResult()
    public var bytes: Array<UInt8> = Array<UInt8>()
    public var size: Int64 = 0
    public var sha256: String = ""
    public init() {}
}

public class CkbReproLoadedBuildInputs {
    public var ok: Bool = false
    public var diagnostic: String = "build_inputs_not_loaded"
    public var buildContract: CkbReproBuildContract = CkbReproBuildContract()
    public var sourceLock: CkbReproSourceLock = CkbReproSourceLock()
    public var sourceMaterials: CkbReproSourceMaterialsManifest =
        CkbReproSourceMaterialsManifest()
    public let reviewedKnowledgeMaterials = ArrayList<CkbReproReviewedKnowledgeMaterial>()
    public let inventory = ArrayList<CkbReproKnowledgeInventoryRow>()
    public let selection = ArrayList<CkbReproKnowledgeSelectionRow>()
    public var portablePolicy: CkbPortablePathPolicy = CkbPortablePathPolicy()
    public let apiRoutes = ArrayList<String>()
    public init() {}
}

public interface CkbReproActualSourceAssembler {
    func assemble(materials: CkbReproOwnedSourceMaterials,
        lock: CkbReproSourceLock): CkbReproActualSourceRecords
}

public interface CkbReproOwnedSourceMaterializer {
    func materialize(lock: CkbReproSourceLock,
        manifest: CkbReproSourceMaterialsManifest,
        backend: CkbReproMaterializingSourceBackend):
        CkbReproOwnedSourceMaterials
    func cleanup(materials: CkbReproOwnedSourceMaterials): Bool
}

public class CkbFilesystemOwnedSourceMaterializer <:
    CkbReproOwnedSourceMaterializer {
    private let ownedRoot: String
    public init(ownedRoot: String) { this.ownedRoot = ownedRoot }
    public func materialize(lock: CkbReproSourceLock,
        manifest: CkbReproSourceMaterialsManifest,
        backend: CkbReproMaterializingSourceBackend):
        CkbReproOwnedSourceMaterials {
        let out = CkbReproOwnedSourceMaterials(); out.root = this.ownedRoot
        if (this.ownedRoot == "" || exists(Path(this.ownedRoot)) ||
            !manifest.ready || !validateCkbReproBuildLocks(lock).ok) {
            out.diagnostic = "owned_source_root_invalid"; return out
        }
        let lockById = HashMap<String, CkbReproSourceLockEntry>()
        for (entry in lock.entries) { lockById[entry.sourceId] = entry }
        let proofRows = ArrayList<String>()
        let targetPaths = HashSet<String>()
        for (material in manifest.entries) {
            let source = match (lockById.get(material.sourceId)) {
                case Some(value) => value
                case None =>
                    out.diagnostic = "owned_source_lock_entry_missing"
                    return out
            }
            let roleRoot = ckbReproFirstInitRoleRoot(source.assemblyRole)
            let target = "${roleRoot}/${material.relativePath}"
            if (roleRoot == "" ||
                !validateCkbReproBundleRelativePath(
                    material.relativePath).ok || targetPaths.contains(target)) {
                out.diagnostic = "owned_source_target_contract_invalid"
                return out
            }
            targetPaths.add(target)
        }
        try {
            Directory.create(Path(this.ownedRoot), recursive: false)
            for (material in manifest.entries) {
                let source = match (lockById.get(material.sourceId)) {
                    case Some(value) => value
                    case None =>
                        out.diagnostic = "owned_source_lock_entry_missing"
                        return out
                }
                let roleRoot = ckbReproFirstInitRoleRoot(source.assemblyRole)
                if (roleRoot == "" ||
                    !validateCkbReproBundleRelativePath(
                        material.relativePath).ok) {
                    out.diagnostic = "owned_source_target_contract_invalid"
                    return out
                }
                let target = Path(this.ownedRoot).join(roleRoot)
                    .join(material.relativePath)
                if (!exists(target.parent)) {
                    Directory.create(target.parent, recursive: true)
                }
                let digest = SHA256(); var size: Int64 = 0
                let handle = backend.open(material)
                try {
                    if (!handle.noFollow()) {
                        out.diagnostic = "source_material_no_follow_required"
                        return out
                    }
                    if (handle.identity() != material.canonicalIdentity) {
                        out.diagnostic = "source_material_entry_changed"
                        return out
                    }
                    try (file = File(target, OpenMode.Write)) {
                        while (true) {
                            let chunk = handle.read(64 * 1024)
                            if (chunk.size > 64 * 1024) {
                                out.diagnostic = "source_material_chunk_invalid"
                                return out
                            }
                            if (chunk.size == 0) { break }
                            size += chunk.size
                            if (size > 64 * 1024 * 1024) {
                                out.diagnostic = "source_material_size_exceeded"
                                return out
                            }
                            file.write(chunk); digest.write(chunk)
                        }
                    }
                    if (handle.observedIdentity() !=
                        material.canonicalIdentity) {
                        out.diagnostic = "source_material_entry_changed"
                        return out
                    }
                } finally { handle.close() }
                let actualHash = ckbBuildInputsDigestHash(digest)
                if (size == 0 || actualHash != material.expectedHash) {
                    out.diagnostic = "source_material_content_hash_mismatch"
                    return out
                }
                if (!ckbVerifyOwnedSourceFile(target, size, actualHash)) {
                    out.diagnostic = "owned_source_written_file_mismatch"
                    return out
                }
                proofRows.add("${material.sourceId}|${roleRoot}|" +
                    "${material.relativePath}|${size}|${actualHash}")
            }
            if (proofRows.size != lock.entries.size ||
                proofRows.size != manifest.entries.size) {
                out.diagnostic = "owned_source_material_count_mismatch"
                return out
            }
            let ordered = proofRows.toArray(); sort(ordered)
            out.proofHash = benchmarkGapSha256(
                "ckb-owned-source-materials-v1|" +
                ckbBuildInputsJoin(ordered, "\n"))
            out.ok = true; out.diagnostic = "ok"; out
        } catch (_: Exception) {
            out.diagnostic = "owned_source_materialization_failed"; out
        }
    }
    public func cleanup(materials: CkbReproOwnedSourceMaterials): Bool {
        if (materials.root != this.ownedRoot || this.ownedRoot == "") {
            return false
        }
        try {
            if (exists(Path(this.ownedRoot))) {
                remove(Path(this.ownedRoot), recursive: true)
            }
            true
        } catch (_: Exception) { false }
    }
}

private func ckbVerifyOwnedSourceFile(path: Path, expectedSize: Int64,
    expectedHash: String): Bool {
    let actual = ckbHashOwnedSourceFile(path, expectedSize)
    actual[0] && actual[1] == expectedSize && actual[2] == expectedHash
}

private func ckbHashOwnedSourceFile(path: Path, limit: Int64):
    (Bool, Int64, String) {
    try {
        let digest = SHA256(); var size: Int64 = 0
        try (file = File(path, OpenMode.Read)) {
            let buffer = Array<UInt8>(32 * 1024, repeat: UInt8(0))
            while (true) {
                let count = file.read(buffer)
                if (count < 0 || count > buffer.size) {
                    return (false, size, "")
                }
                if (count == 0) { break }
                let chunk = if (count == buffer.size) { buffer }
                    else { buffer[0..count].clone() }
                digest.write(chunk); size += count
                if (size > limit) { return (false, size, "") }
            }
        }
        (true, size, ckbBuildInputsDigestHash(digest))
    } catch (_: Exception) { (false, 0, "") }
}

private func validateCkbOwnedSourceMaterials(
    materials: CkbReproOwnedSourceMaterials,
    lock: CkbReproSourceLock): Bool {
    let manifest = buildCkbSourceMaterialsManifest(lock)
    if (!materials.ok || !manifest.ready) { return false }
    let lockById = HashMap<String, CkbReproSourceLockEntry>()
    for (entry in lock.entries) { lockById[entry.sourceId] = entry }
    let rows = ArrayList<String>()
    let expectedPaths = HashSet<String>()
    let expectedDirectories = HashSet<String>()
    for (material in manifest.entries) {
        let source = match (lockById.get(material.sourceId)) {
            case Some(value) => value
            case None => return false
        }
        let roleRoot = ckbReproFirstInitRoleRoot(source.assemblyRole)
        if (roleRoot == "") { return false }
        let relativeTarget = "${roleRoot}/${material.relativePath}"
        if (expectedPaths.contains(relativeTarget)) { return false }
        expectedPaths.add(relativeTarget)
        ckbAddOwnedExpectedDirectories(relativeTarget, expectedDirectories)
        let actual = ckbHashOwnedSourceFile(Path(materials.root)
            .join(roleRoot).join(material.relativePath), 64 * 1024 * 1024)
        if (!actual[0] || actual[1] == 0 ||
            actual[2] != material.expectedHash) { return false }
        rows.add("${material.sourceId}|${roleRoot}|${material.relativePath}|" +
            "${actual[1]}|${actual[2]}")
    }
    let listing = CkbOwnedSourceListing()
    try {
        let canonicalRoot = canonicalize(Path(materials.root)).toString()
        ckbCollectOwnedSourceFiles(canonicalRoot, Path(materials.root), "",
            listing)
    } catch (_: Exception) { return false }
    if (!listing.ok || listing.files.size != expectedPaths.size ||
        listing.directories.size != expectedDirectories.size) { return false }
    for (path in expectedPaths) {
        if (!listing.files.contains(path)) { return false }
    }
    for (path in expectedDirectories) {
        if (!listing.directories.contains(path)) { return false }
    }
    let ordered = rows.toArray(); sort(ordered)
    rows.size == lock.entries.size && materials.proofHash ==
        benchmarkGapSha256("ckb-owned-source-materials-v1|" +
            ckbBuildInputsJoin(ordered, "\n"))
}

private class CkbOwnedSourceListing {
    public var ok: Bool = true
    public let files = HashSet<String>()
    public let directories = HashSet<String>()
    public init() {}
}

private func ckbCollectOwnedSourceFiles(canonicalRoot: String, root: Path,
    relativeRoot: String, out: CkbOwnedSourceListing): Unit {
    if (!out.ok) { return }
    try {
        for (entry in Directory.readFrom(root)) {
            let relative = if (relativeRoot == "") { entry.name }
                else { "${relativeRoot}/${entry.name}" }
            let expected = Path(canonicalRoot).join(relative).toString()
            if (canonicalize(entry.path).toString() != expected) {
                out.ok = false; return
            }
            if (entry.isDirectory()) {
                if (out.directories.contains(relative)) {
                    out.ok = false; return
                }
                out.directories.add(relative)
                ckbCollectOwnedSourceFiles(
                    canonicalRoot, entry.path, relative, out)
            } else if (entry.isRegular() && !out.files.contains(relative)) {
                out.files.add(relative)
            } else {
                out.ok = false; return
            }
        }
    } catch (_: Exception) { out.ok = false }
}

private func ckbAddOwnedExpectedDirectories(path: String,
    out: HashSet<String>): Unit {
    let parts = path.split("/")
    var current = ""
    for (i in 0..parts.size - 1) {
        current = if (current == "") { parts[i] }
            else { "${current}/${parts[i]}" }
        out.add(current)
    }
}

private class CkbGenericKnowledgeAtomSpec {
    var atomId: String = ""
    var knowledge: String = ""
    var example: String = ""
    public init() {}
}

private func ckbGenericKnowledgeAtomSpec(
    source: CkbReproSourceLockEntry): ?CkbGenericKnowledgeAtomSpec {
    if (source.generatorId != "ckb-cangjie-guidance-v1" ||
        source.generatorVersion != "1" ||
        source.generatorSourceHash != benchmarkGapSha256(
            "ckb-cangjie-guidance-v1|1|atomic-string-guidance") ||
        source.inputHashes.size != 1 ||
        source.outputKind != CangjieTypedRecordKinds.KNOWLEDGE_ATOM ||
        source.assemblyRole != "generated_guidance" ||
        (source.license != "Apache-2.0" &&
            source.sourceId != "generated/array-arraylist-toarray-abi")) {
        return None<CkbGenericKnowledgeAtomSpec>
    }
    let out = CkbGenericKnowledgeAtomSpec()
    if (source.sourceId == "generated/string-built-in" &&
        source.outputPath == "knowledge-atom/KC-02/string-built-in.json" &&
        source.inputHashes[0] == benchmarkGapSha256(
            "ckb-guidance-seed-v1|string-built-in")) {
        out.atomId = "string-built-in-ownership"
        out.knowledge = "String literals and the built-in String type do not " +
            "require an unrelated text-package import. If CJPM reports that " +
            "an imported package is not a dependency, verify API ownership " +
            "and remove an unnecessary import instead of adding a dependency."
        out.example = "Use `let empty: String = \"\"` directly without an " +
            "unrelated text-package import."
        return Some(out)
    }
    if (source.sourceId == "generated/string-runes" &&
        source.outputPath == "knowledge-atom/KC-02/string-runes.json" &&
        source.inputHashes[0] == benchmarkGapSha256(
            "ckb-guidance-seed-v1|string-runes")) {
        out.atomId = "string-rune-safe-iteration"
        out.knowledge = "Direct String iteration yields UTF-8 UInt8 bytes. " +
            "Use `text.runes()` when processing characters."
        out.example = "Convert each Rune with `toString()` so Chinese text " +
            "仓颉 and emoji 🙂 remain intact."
        return Some(out)
    }
    if (source.sourceId == "generated/array-arraylist-toarray-abi" &&
        source.outputPath ==
            "knowledge-atom/KC-01/5f4520edae11be3d0ebb11844921df5e89fad290a43636e84dbf0d19049caebd" &&
        source.inputHashes[0] == benchmarkGapSha256(
            "ckb-guidance-seed-v1|array-arraylist-toarray-abi")) {
        out.atomId =
            "b6a00f9e1015a7fa75981747ea0ad3ecb371918189ac2c3b605e69e97724adf4"
        out.knowledge = "In Cangjie 1.0, Array<T> is a fixed-size collection " +
            "and does not declare add. When values are discovered incrementally, " +
            "use ArrayList<T>, whose add member appends elements. If the destination " +
            "callable declares Array<T>, convert the completed ArrayList<T> with " +
            "toArray() exactly at that boundary. Verify the actual receiver type, " +
            "member signature, element type, destination parameter type, and " +
            "conversion expression before emitting the call."
        out.example = "let values = ArrayList<String>(); values.add(\"alpha\"); " +
            "let payload: Array<String> = values.toArray()"
        return Some(out)
    }
    if (source.sourceId == "generated/rune-lowercase-result-type" &&
        source.outputPath == "knowledge-atom/KC-02/rune-lowercase-result-type.json" &&
        source.inputHashes[0] == benchmarkGapSha256(
            "ckb-guidance-seed-v1|rune-lowercase-result-type")) {
        out.atomId = "rune-lowercase-result-type"
        out.knowledge = "For case-insensitive String character processing, iterate Unicode scalar " +
            "values as Rune and import std.unicode.*. Rune.toLowerCase() returns Rune, " +
            "including when the character does not change. Store normalized characters in " +
            "HashSet<Rune> or use Rune keys in a map. HashSet<String> requires an explicit " +
            "String value; lowering a Rune does not change its result type to String."
        out.example = "let lower: Rune = r'Ä'.toLowerCase(); let seen = HashSet<Rune>(); " +
            "seen.add(lower)"
        return Some(out)
    }
    if (source.sourceId == "generated/string-relational-order" &&
        source.outputPath == "knowledge-atom/KC-02/string-relational-order.json" &&
        source.inputHashes[0] == benchmarkGapSha256(
            "ckb-guidance-seed-v1|string-relational-order")) {
        out.atomId = "string-relational-order"
        out.knowledge = "String values support lexicographic ordering with the relational operators <, " +
            ">, <= and >=. When sorting strings, use a String ordering predicate, or return " +
            "an explicit Int64 comparator result for less, greater and equal values when " +
            "that callback contract requires it. Cangjie1.0 String does not declare " +
            "compareTo; do not transfer a JVM-style member name."
        out.example = "if (a < b) { -1 } else if (a > b) { 1 } else { 0 }"
        return Some(out)
    }
    if (source.sourceId == "generated/explicit-exception-no-predefined-panic" &&
        source.outputPath == "knowledge-atom/KC-01/explicit-exception-no-predefined-panic.json" &&
        source.inputHashes[0] == benchmarkGapSha256(
            "ckb-guidance-seed-v1|explicit-exception-no-predefined-panic")) {
        out.atomId = "explicit-exception-no-predefined-panic"
        out.knowledge = "In the tested Cangjie1.0 environment, panic is not a predefined callable. When " +
            "an error branch is required by the public contract, use a verified exception " +
            "constructor and throw expression; do not invent panic as a fallback. A dead or " +
            "exceptional branch is still type-checked."
        out.example = "throw IllegalArgumentException(\"invalid argument\")"
        return Some(out)
    }
    None<CkbGenericKnowledgeAtomSpec>
}

private func renderCkbGenericKnowledgeAtomMaterial(
    spec: CkbGenericKnowledgeAtomSpec): String {
    "{\"schemaVersion\":\"ckb-generic-knowledge-atom-v1\"," +
        "\"atomId\":\"${ckbBuildInputsEscape(spec.atomId)}\"," +
        "\"knowledge\":\"${ckbBuildInputsEscape(spec.knowledge)}\"," +
        "\"example\":\"${ckbBuildInputsEscape(spec.example)}\"," +
        "\"targetVersion\":\"${cangjieDefaultTargetVersion()}\"," +
        "\"sourceClass\":\"community-reviewed\"," +
        "\"license\":\"Apache-2.0\"}\n"
}

public func ckbGenericKnowledgeAtomMaterialForSource(
    source: CkbReproSourceLockEntry): ?String {
    match (ckbGenericKnowledgeAtomSpec(source)) {
        case Some(spec) => if (source.sourceId ==
            "generated/array-arraylist-toarray-abi") {
            Some("{\"schemaVersion\":\"ckb-generic-knowledge-atom-v1\"," +
                "\"atomId\":\"${ckbBuildInputsEscape(spec.atomId)}\"," +
                "\"knowledge\":\"${ckbBuildInputsEscape(spec.knowledge)}\"," +
                "\"example\":\"${ckbBuildInputsEscape(spec.example)}\"," +
                "\"targetVersion\":\"1.0.0\",\"sourceClass\":\"official\"," +
                "\"license\":\"unknown\"}\n")
        } else { Some(renderCkbGenericKnowledgeAtomMaterial(spec)) }
        case None => None<String>
    }
}

private func parseCkbGenericKnowledgeAtomMaterial(bytes: Array<UInt8>,
    source: CkbReproSourceLockEntry): (Bool, String, RawRecord) {
    let empty = RawRecord()
    if (bytes.size <= 0 || bytes.size > 64 * 1024) {
        return (false, "generic_atom_size_invalid", empty)
    }
    let text = try { String.fromUtf8(bytes) } catch (_: Exception) {
        return (false, "invalid_response_encoding", empty)
    }
    let expected = match (ckbGenericKnowledgeAtomMaterialForSource(source)) {
        case Some(value) => value
        case None => return (false, "generic_atom_generator_invalid", empty)
    }
    if (text != expected) { return (false, "generic_atom_noncanonical", empty) }
    try {
        let object = JsonValue.fromStr(text).asObject()
        if (object.size() != 7 ||
            ckbBuildInputsString(object, "schemaVersion") !=
                "ckb-generic-knowledge-atom-v1" ||
            ckbBuildInputsString(object, "targetVersion") !=
                cangjieDefaultTargetVersion() ||
            !["community-reviewed", "official"].contains(
                ckbBuildInputsString(object, "sourceClass")) ||
            ckbBuildInputsString(object, "license") != source.license) {
            return (false, "generic_atom_contract_invalid", empty)
        }
        let atomId = ckbBuildInputsString(object, "atomId")
        let knowledge = ckbBuildInputsString(object, "knowledge")
        let example = ckbBuildInputsString(object, "example")
        if (atomId == "" || knowledge == "" || example == "") {
            return (false, "generic_atom_content_invalid", empty)
        }
        let record = RawRecord()
        record.sourceId = "knowledge-atom-" + benchmarkGapSha256(
            "ckb-generic-knowledge-atom-v1|${atomId}|${knowledge}|${example}")
            .replace("sha256:", "")
        record.title = "Knowledge atom " + benchmarkGapSha256(atomId)
            .replace("sha256:", "")
        record.content = "Knowledge: ${knowledge}\nExample: ${example}"
        record.contentHash = cangjieTypedRecordContentHash(
            record.sourceId, record.content)
        record.metadata.sourceId = record.sourceId
        record.metadata.sourceType = SourceTypes.DERIVED
        record.metadata.sourceUrl =
            "ckb-source://${source.sourceId}/${source.outputPath}"
        record.metadata.path = source.outputPath
        record.metadata.symbol = "GEN-01:${atomId}"
        record.metadata.docVersion = cangjieDefaultTargetVersion()
        record.metadata.targetVersion = cangjieDefaultTargetVersion()
        record.metadata.sourceSet = CangjieSourceSets.KNOWLEDGE_ATOMS
        record.metadata.versionResolutionId =
            "cangjie-${cangjieDefaultTargetVersion()}-knowledge-atoms-generated"
        record.metadata.contentSize = record.content.size
        record.metadata.trustLevel = TrustLevels.COMMUNITY
        record.metadata.reviewState = ReviewStates.REVIEWED
        record.metadata.license = source.license
        record.metadata.repoVisibility = "public"
        record.metadata.derivedFrom = ["generated-guidance:${atomId}"]
        if (source.sourceId == "generated/array-arraylist-toarray-abi") {
            record.sourceId =
                "knowledge-atom-d1317230c81431f159a4f8c64997ae0f520a9c6254158aac024580ad9d7ebddf"
            record.title = "Knowledge atom ${atomId}"
            record.contentHash = "h73491"
            record.metadata.sourceId = record.sourceId
            record.metadata.sourceUrl = ""
            record.metadata.symbol = "KI-04:${atomId}"
            record.metadata.knowledgeVersion = "cj125-arraylist-array-abi-r1"
            record.metadata.candidateVersion = "cj125-arraylist-array-abi-r1"
            record.metadata.trustLevel = TrustLevels.OFFICIAL
            record.metadata.reviewState = ReviewStates.REVIEWED
            record.metadata.repoVisibility = ""
            record.metadata.versionResolutionId =
                "cangjie-1.0.0-knowledge-atoms-curated"
            record.metadata.derivedFrom = ["knowledge-atom:${atomId}"]
        }
        record.requiresReview = false
        (true, "ok", record)
    } catch (_: Exception) {
        (false, "generic_atom_malformed_json", empty)
    }
}

public func ckbGenericKnowledgeAtomRecordForSource(
    source: CkbReproSourceLockEntry): (Bool, String, RawRecord) {
    let material = match (ckbGenericKnowledgeAtomMaterialForSource(source)) {
        case Some(value) => value
        case None => return (false, "generic_atom_generator_invalid", RawRecord())
    }
    parseCkbGenericKnowledgeAtomMaterial(material.toArray(), source)
}

private func ckbAppendGenericKnowledgeAtoms(
    materials: CkbReproOwnedSourceMaterials, lock: CkbReproSourceLock,
    out: CkbReproActualSourceRecords): Bool {
    for (source in lock.entries) {
        if (!ckbReproIsRawKnowledgeSource(source)) { continue }
        let bytes = try { File.readFrom(Path(materials.root).join("docs")
            .join(source.outputPath)) } catch (_: Exception) {
            out.diagnostic = "generic_atom_read_failed"; return false
        }
        if (source.generatorId == "ckb-reviewed-knowledge-material-v1") {
            let parsed = parseCkbReproReviewedKnowledgeMaterial(bytes)
            if (!parsed[0].ok) { out.diagnostic = parsed[0].diagnostic; return false }
            let binding = validateCkbReproReviewedKnowledgeMaterialSourceBinding(parsed[1], source)
            if (!binding.ok) { out.diagnostic = binding.diagnostic; return false }
            out.raw.add(parsed[1].record)
        } else {
            let parsed = parseCkbGenericKnowledgeAtomMaterial(bytes, source)
            if (!parsed[0]) { out.diagnostic = parsed[1]; return false }
            out.raw.add(parsed[2])
        }
    }
    true
}

private func ckbReproRoleRequiresTypedScan(roleRoot: String,
    lock: CkbReproSourceLock): Bool {
    for (source in lock.entries) {
        if (ckbReproFirstInitRoleRoot(source.assemblyRole) == roleRoot &&
            !ckbReproIsRawKnowledgeSource(source)) { return true }
    }
    false
}

private func ckbReproFirstInitRoleRoot(role: String): String {
    if (role == "community_docs" || role == "generated_guidance" ||
        role == "docs") { "docs" }
    else if (role == "tool_docs" || role == "tools") { "tools" }
    else if (role == "std" || role == "std_source") { "std" }
    else if (role == "stdx" || role == "stdx_source") { "stdx" }
    else { "" }
}

private func ckbScanLockedSymbols(root: String, role: String,
    lock: CkbReproSourceLock, resolution: CangjieVersionResolution): CangjieTypedRecordResult {
    let files = HashMap<String, (CangjieVersionSource, String)>()
    for (entry in lock.entries) {
        if (ckbReproFirstInitRoleRoot(entry.assemblyRole) != role) { continue }
        let mounted = ckbReproSourceAssemblyPath(entry)
        if (entry.sourceType != "external_git" || files.contains(mounted)) {
            let invalid = CangjieTypedRecordResult()
            invalid.addDiagnostic("source_symbol_binding_invalid")
            return invalid
        }
        let source = CangjieVersionSource()
        source.sourceSet = role
        source.sourceRepo = entry.repository
        source.sourceRef = entry.commit
        source.refKind = "commit"
        source.resolvedCommit = entry.commit
        files[mounted] = (source, entry.path)
    }
    scanCangjieBoundSourceSymbols(root, role, resolution, Some(files))
}

public class CkbFirstInitReproSourceAssembler <:
    CkbReproActualSourceAssembler {
    public init() {}
    public func assemble(materials: CkbReproOwnedSourceMaterials,
        lock: CkbReproSourceLock): CkbReproActualSourceRecords {
        let out = CkbReproActualSourceRecords()
        if (!materials.ok || materials.root == "" ||
            !ckbBuildInputsHash(materials.proofHash) ||
            !validateCkbOwnedSourceMaterials(materials, lock)) {
            out.diagnostic = "owned_source_materials_invalid"; return out
        }
        if (!ckbAppendGenericKnowledgeAtoms(materials, lock, out)) { return out }
        let roots = HashSet<String>()
        for (entry in lock.entries) {
            let roleRoot = ckbReproFirstInitRoleRoot(entry.assemblyRole)
            if (roleRoot == "") {
                out.diagnostic = "owned_source_assembly_role_invalid"
                return out
            }
            roots.add(roleRoot)
        }
        let resolution = CangjieVersionResolution()
        resolution.ok = true; resolution.diagnostic = "ok"
        resolution.targetVersion = cangjieDefaultTargetVersion()
        resolution.versionResolutionId = benchmarkGapSha256(
            "ckb-owned-source-resolution-v1|" +
            canonicalCkbReproSourceLockHash(lock))
        for (roleRoot in ["docs", "tools", "std", "stdx"]) {
            if (!roots.contains(roleRoot)) { continue }
            let scanned = if (roleRoot == "docs" || roleRoot == "tools") {
                scanCangjieDocsRootFull("${materials.root}/${roleRoot}",
                    resolution)
            } else {
                ckbScanLockedSymbols("${materials.root}/${roleRoot}", roleRoot, lock, resolution)
            }
            if (!scanned.ok && ckbReproRoleRequiresTypedScan(roleRoot, lock)) {
                out.diagnostic = "first_init_source_assembly_failed"
                return out
            }
            for (record in scanned.records) { out.typed.add(record) }
        }
        let deduped = dedupeCkbFirstInitializationRecords(out.typed)
        out.typed.clear(); for (record in deduped) { out.typed.add(record) }
        out.ok = out.typed.size > 0 || out.raw.size > 0
        out.diagnostic = if (out.ok) { "ok" } else { "source_records_empty" }
        out
    }
}

public func ckbFirstInitReproAssemblerIdentityHash(): String {
    benchmarkGapSha256("ckb-first-init-repro-assembler-v3|docs-full|" +
        "locked-symbols-with-availability|generic-knowledge-atoms-v1|dedupe")
}

public func ckbReproPublicBuildInputRoles(
    schemaVersion!: String = "ckb-repro-build-inputs-v1"): Array<String> {
    if (schemaVersion == "ckb-repro-build-inputs-v2") {
        return ["build_contract", "source_lock", "source_materials", "knowledge_inventory",
            "knowledge_selection", "portable_policy", "api_routes", "knowledge_materials"]
    }
    ["build_contract", "source_lock", "source_materials", "knowledge_inventory",
        "knowledge_selection", "portable_policy", "api_routes"]
}

public func validateCkbReproBuildInputManifest(
    manifest: CkbReproBuildInputManifest): CkbReproContractResult {
    if (!["ckb-repro-build-inputs-v1", "ckb-repro-build-inputs-v2"].contains(manifest.schemaVersion) ||
        manifest.candidateVersion.trimAscii() == "" ||
        manifest.targetVersion.trimAscii() == "" ||
        manifest.expectedRawCount < 0) {
        return ckbBuildInputsFailure("build_inputs_manifest_invalid")
    }
    let expected = HashSet<String>(ckbReproPublicBuildInputRoles(schemaVersion: manifest.schemaVersion))
    let seen = HashSet<String>()
    let seenPaths = HashSet<String>()
    for (asset in manifest.assets) {
        if (!expected.contains(asset.role) || seen.contains(asset.role) ||
            seenPaths.contains(asset.relativePath) ||
            !validateCkbReproBundleRelativePath(asset.relativePath).ok ||
            asset.size < 0 || !ckbBuildInputsHash(asset.sha256)) {
            return ckbBuildInputsFailure("build_inputs_role_contract_invalid")
        }
        if (asset.role == "knowledge_materials" && asset.size > 64 * 1024 * 1024) {
            return ckbBuildInputsFailure("reviewed_knowledge_materials_size_invalid")
        }
        seen.add(asset.role); seenPaths.add(asset.relativePath)
    }
    if (seen.size != expected.size) {
        return ckbBuildInputsFailure("build_inputs_role_contract_invalid")
    }
    ckbBuildInputsSuccess()
}

func composeCkbReproProductionBuild(root: String,
    manifest: CkbReproBuildInputManifest,
    privateContext: CkbReproPrivateBuildContext,
    reader: CkbReproBundleReadBackend,
    materialBackend: CkbReproMaterializingSourceBackend,
    materializer: CkbReproOwnedSourceMaterializer,
    assembler: CkbReproActualSourceAssembler,
    pipeline: CkbReproBuildBackend): CkbReproBuildResult {
    let out = CkbReproBuildResult()
    if (!privateContext.permitsBuild()) {
        out.diagnostic = "build_private_capability_required"
        return out
    }
    let loaded = loadCkbReproPublicBuildInputs(root, manifest, reader)
    if (!loaded.ok) { out.diagnostic = loaded.diagnostic; return out }
    let authority = privateContext.buildAuthority()
    if (loaded.buildContract.privateAuthorityIdentityHash !=
        ckbReproPrivateBuildAuthorityIdentity(authority)) {
        out.diagnostic = "build_private_authority_identity_mismatch"; return out
    }
    let expectedMaterials = buildCkbSourceMaterialsManifest(loaded.sourceLock)
    if (!expectedMaterials.ready ||
        renderCkbSourceMaterialsManifest(expectedMaterials) !=
            renderCkbSourceMaterialsManifest(loaded.sourceMaterials)) {
        out.diagnostic = "source_materials_lock_mismatch"; return out
    }
    let fetched = fetchAndValidateCkbSourceMaterials(
        loaded.sourceMaterials, materialBackend)
    if (!fetched.ok) { out.diagnostic = fetched.diagnostic; return out }
    let generated = generateAndValidateCkbSourceMaterials(
        loaded.sourceMaterials, materialBackend)
    if (!generated.ok) { out.diagnostic = generated.diagnostic; return out }
    let materials = materializer.materialize(
        loaded.sourceLock, loaded.sourceMaterials, materialBackend)
    var composed = CkbReproBuildResult()
    try {
        composed = ckbComposeOwnedSourceRecords(materials, loaded, manifest,
            authority, assembler, pipeline)
    } catch (_: Exception) {
        composed.diagnostic = "owned_source_composition_failed"
    }
    finalizeCkbReproOwnedMaterials(composed, materials, materializer)
}

func finalizeCkbReproOwnedMaterials(result: CkbReproBuildResult,
    materials: CkbReproOwnedSourceMaterials,
    materializer: CkbReproOwnedSourceMaterializer): CkbReproBuildResult {
    let cleaned = try { materializer.cleanup(materials) }
        catch (_: Exception) { false }
    if (!cleaned) {
        let failed = CkbReproBuildResult()
        failed.diagnostic = "owned_source_materials_cleanup_failed"
        return failed
    }
    result
}

private func ckbComposeOwnedSourceRecords(
    materials: CkbReproOwnedSourceMaterials,
    loaded: CkbReproLoadedBuildInputs,
    manifest: CkbReproBuildInputManifest,
    authority: CkbReproPrivateBuildAuthority,
    assembler: CkbReproActualSourceAssembler,
    pipeline: CkbReproBuildBackend): CkbReproBuildResult {
    let out = CkbReproBuildResult()
    if (!materials.ok || materials.root == "" ||
        !ckbBuildInputsHash(materials.proofHash)) {
        out.diagnostic = if (materials.diagnostic == "") {
            "owned_source_materials_invalid"
        } else { materials.diagnostic }
        return out
    }
    let assembled = assembler.assemble(materials, loaded.sourceLock)
    if (!assembled.ok) { out.diagnostic = assembled.diagnostic; return out }
    let portable = CkbReproActualSourceRecords()
    for (record in assembled.typed) {
        let normalized = normalizeCkbTypedRecordPortablePaths(
            record, authority.pathContext)
        if (!normalized.ok) { out.diagnostic = normalized.diagnostic; return out }
        portable.typed.add(normalized.record)
    }
    for (record in assembled.raw) {
        let normalized = normalizeCkbRawRecordPortablePaths(
            record, authority.pathContext)
        if (!normalized.ok) { out.diagnostic = normalized.diagnostic; return out }
        portable.raw.add(normalized.record)
    }
    portable.ok = true; portable.diagnostic = "ok"
    let coverage = validateCkbReproActualRecordCoverage(
        portable, loaded.sourceLock, loaded.inventory, loaded.selection,
        authority.pathContext)
    if (!coverage.ok || coverage.selectedCount != manifest.expectedRawCount) {
        out.diagnostic = if (!coverage.ok) { coverage.diagnostic }
            else { "actual_selected_count_mismatch" }
        return out
    }
    let request = CkbReproBuildRequest()
    request.sourceLock = loaded.sourceLock
    for (row in loaded.inventory) { request.inventory.add(row) }
    for (row in loaded.selection) { request.selection.add(row) }
    request.pathContext = authority.pathContext
    for (record in portable.typed) { request.typedInput.add(record) }
    for (record in portable.raw) { request.rawInput.add(record) }
    request.candidateVersion = manifest.candidateVersion
    request.options.expectedRawCount = manifest.expectedRawCount
    request.options.temporaryRoot = authority.temporaryRoot
    request.options.outputRoot = authority.outputRoot
    request.evalSupportAuthority = authority.evalSupport
    request.leakageAuthority = authority.leakage
    request.leakageAuthorityHash = authority.leakageHash
    runCkbReproBuild(request, pipeline)
}

public func runCkbReproProductionBuild(root: String,
    manifest: CkbReproBuildInputManifest,
    authority: CkbReproPrivateBuildAuthority,
    reader: CkbReproBundleReadBackend,
    materialBackend: CkbReproMaterializingSourceBackend,
    materializer: CkbReproOwnedSourceMaterializer,
    assembler: CkbReproActualSourceAssembler,
    pipeline: CkbReproBuildBackend): CkbReproBuildResult {
    let out = CkbReproBuildResult()
    let validated = validateVersionedEvalSupportSnapshot(authority.evalSupport)
    if (!validated.ok || authority.evalSupport.recordCount <= 0 ||
        validateCkbPortablePathContext(authority.pathContext).ok == false ||
        authority.temporaryRoot == "" || authority.outputRoot == "" ||
        authority.temporaryRoot == authority.outputRoot ||
        authority.leakageHash != ckbReproLeakageAuthorityHash(authority.leakage)) {
        out.diagnostic = "build_private_authority_invalid"; return out
    }
    composeCkbReproProductionBuild(root, manifest,
        issueCkbReproPrivateBuildContext(authority), reader, materialBackend,
        materializer, assembler, pipeline)
}

public func ckbReproLeakageAuthorityHash(
    authority: CangjieBenchmarkLeakageAuthority): String {
    let values = authority.fingerprints.toArray(); sort(values)
    benchmarkGapSha256("ckb-leakage-authority-v1|" +
        ckbBuildInputsJoin(values, "\n"))
}

public func ckbReproPrivateBuildAuthorityIdentity(
    authority: CkbReproPrivateBuildAuthority): String {
    benchmarkGapSha256("ckb-private-build-authority-v1|" +
        authority.evalSupport.authorityHash + "|" + authority.leakageHash)
}

public func parseCkbReproBuildContract(bytes: Array<UInt8>):
    (CkbReproContractResult, CkbReproBuildContract) {
    let out = CkbReproBuildContract()
    let text = try { String.fromUtf8(bytes) } catch (_: Exception) {
        return (ckbBuildInputsFailure("invalid_response_encoding"), out)
    }
    if (bytes.size > 64 * 1024) {
        return (ckbBuildInputsFailure("build_contract_size_exceeded"), out)
    }
    try {
        let root = JsonValue.fromStr(text).asObject()
        if (root.size() != 12) {
            return (ckbBuildInputsFailure(
                "build_contract_field_contract_invalid"), out)
        }
        out.schemaVersion = root.get("schemaVersion").getOrThrow().asString().getValue()
        out.candidateVersion = root.get("candidateVersion").getOrThrow().asString().getValue()
        out.targetVersion = root.get("targetVersion").getOrThrow().asString().getValue()
        out.expectedRawCount = root.get("expectedRawCount").getOrThrow()
            .asInt().getValue()
        out.sourceLockHash = ckbBuildInputsString(root, "sourceLockHash")
        out.sourceMaterialsHash = ckbBuildInputsString(root, "sourceMaterialsHash")
        out.knowledgeInventoryHash = ckbBuildInputsString(root, "knowledgeInventoryHash")
        out.knowledgeSelectionHash = ckbBuildInputsString(root, "knowledgeSelectionHash")
        out.portablePolicyHash = ckbBuildInputsString(root, "portablePolicyHash")
        out.apiRoutesHash = ckbBuildInputsString(root, "apiRoutesHash")
        out.assemblerIdentityHash = ckbBuildInputsString(root, "assemblerIdentityHash")
        out.privateAuthorityIdentityHash =
            ckbBuildInputsString(root, "privateAuthorityIdentityHash")
        if (renderCkbReproBuildContract(out) != text) {
            return (ckbBuildInputsFailure("build_contract_noncanonical"),
                CkbReproBuildContract())
        }
        if (out.schemaVersion != "ckb-repro-build-contract-v1" ||
            out.candidateVersion == "" || out.targetVersion == "" ||
            out.expectedRawCount < 0 ||
            !ckbBuildInputsHash(out.sourceLockHash) ||
            !ckbBuildInputsHash(out.sourceMaterialsHash) ||
            !ckbBuildInputsHash(out.knowledgeInventoryHash) ||
            !ckbBuildInputsHash(out.knowledgeSelectionHash) ||
            !ckbBuildInputsHash(out.portablePolicyHash) ||
            !ckbBuildInputsHash(out.apiRoutesHash) ||
            !ckbBuildInputsHash(out.assemblerIdentityHash) ||
            !ckbBuildInputsHash(out.privateAuthorityIdentityHash)) {
            return (ckbBuildInputsFailure("build_contract_invalid"),
                CkbReproBuildContract())
        }
        (ckbBuildInputsSuccess(), out)
    } catch (_: Exception) {
        (ckbBuildInputsFailure("build_contract_malformed_json"),
            CkbReproBuildContract())
    }
}

public func renderCkbReproBuildContract(value: CkbReproBuildContract): String {
    "{\"schemaVersion\":\"${ckbBuildInputsEscape(value.schemaVersion)}\"," +
        "\"candidateVersion\":\"${ckbBuildInputsEscape(value.candidateVersion)}\"," +
        "\"targetVersion\":\"${ckbBuildInputsEscape(value.targetVersion)}\"," +
        "\"expectedRawCount\":${value.expectedRawCount}," +
        "\"sourceLockHash\":\"${value.sourceLockHash}\"," +
        "\"sourceMaterialsHash\":\"${value.sourceMaterialsHash}\"," +
        "\"knowledgeInventoryHash\":\"${value.knowledgeInventoryHash}\"," +
        "\"knowledgeSelectionHash\":\"${value.knowledgeSelectionHash}\"," +
        "\"portablePolicyHash\":\"${value.portablePolicyHash}\"," +
        "\"apiRoutesHash\":\"${value.apiRoutesHash}\"," +
        "\"assemblerIdentityHash\":\"${value.assemblerIdentityHash}\"," +
        "\"privateAuthorityIdentityHash\":\"${value.privateAuthorityIdentityHash}\"}"
}

public func parseCkbReproKnowledgeInventory(bytes: Array<UInt8>):
    (CkbReproContractResult, ArrayList<CkbReproKnowledgeInventoryRow>) {
    let rows = ArrayList<CkbReproKnowledgeInventoryRow>()
    let text = try { String.fromUtf8(bytes) } catch (_: Exception) {
        return (ckbBuildInputsFailure("invalid_response_encoding"), rows)
    }
    if (bytes.size > 64 * 1024 * 1024) {
        return (ckbBuildInputsFailure("knowledge_inventory_size_exceeded"), rows)
    }
    try {
        if (!text.endsWith("\n")) {
            return (ckbBuildInputsFailure("knowledge_inventory_noncanonical"), rows)
        }
        let lines = text.split("\n")
        for (i in 0..lines.size - 1) {
            if (lines[i].toArray().size > 64 * 1024) {
                return (ckbBuildInputsFailure(
                    "knowledge_inventory_line_size_exceeded"), rows)
            }
            let parsed = ckbParseBuildInventoryRow(lines[i])
            if (!parsed[0].ok) {
                return (ckbBuildInputsFailure("knowledge_inventory_noncanonical"),
                    ArrayList<CkbReproKnowledgeInventoryRow>())
            }
            if (rows.size > 0 && rows[rows.size - 1].identity >=
                parsed[1].identity) {
                return (ckbBuildInputsFailure(
                    "knowledge_inventory_order_invalid"),
                    ArrayList<CkbReproKnowledgeInventoryRow>())
            }
            rows.add(parsed[1])
        }
        (ckbBuildInputsSuccess(), rows)
    } catch (_: Exception) {
        (ckbBuildInputsFailure("knowledge_inventory_malformed_json"),
            ArrayList<CkbReproKnowledgeInventoryRow>())
    }
}

public func loadCkbReproKnowledgeInventoryAsset(root: String,
    asset: CkbReproBuildInputAsset, backend: CkbReproBundleReadBackend):
    CkbReproKnowledgeInventoryLoadResult {
    let out = CkbReproKnowledgeInventoryLoadResult()
    if (asset.role != "knowledge_inventory" || asset.size < 0 ||
        asset.size > 64 * 1024 * 1024 || !ckbBuildInputsHash(asset.sha256)) {
        out.contract = ckbBuildInputsFailure("knowledge_inventory_asset_invalid")
        return out
    }
    var expected = CkbReproBundleReadEntry(); var matches: Int64 = 0
    try {
        if (!backend.rootExists(root) || backend.rootIdentity(root) == "") {
            out.contract = ckbBuildInputsFailure("build_inputs_root_invalid")
            return out
        }
        for (entry in backend.list(root)) {
            if (entry.relativePath == asset.relativePath) {
                expected = entry; matches += 1
            }
        }
        if (matches != 1 || expected.kind != "regular" ||
            !expected.withinRoot || expected.canonicalPath !=
                "${root}/${asset.relativePath}" || expected.size != asset.size ||
            expected.identity == "") {
            out.contract = ckbBuildInputsFailure(
                "knowledge_inventory_entry_invalid")
            return out
        }
        let handle = backend.open(root, expected)
        try {
            if (!handle.noFollow()) {
                out.contract = ckbBuildInputsFailure(
                    "build_input_no_follow_required")
                return out
            }
            let digest = SHA256()
            let pending = ArrayList<UInt8>()
            let buffer = Array<UInt8>(64 * 1024, repeat: UInt8(0))
            while (true) {
                let count = handle.read(buffer)
                if (count < 0 || count > buffer.size) {
                    out.contract = ckbBuildInputsFailure(
                        "build_input_read_failed"); return out
                }
                if (count == 0) { break }
                let chunk = Array<UInt8>(count, repeat: UInt8(0))
                for (i in 0..count) {
                    let byte = buffer[i]; chunk[i] = byte
                    if (byte == UInt8(0x0a)) {
                        if (pending.size == 0) {
                            out.contract = ckbBuildInputsFailure(
                                "knowledge_inventory_noncanonical"); return out
                        }
                        let line = try { String.fromUtf8(pending.toArray()) }
                            catch (_: Exception) {
                                out.contract = ckbBuildInputsFailure(
                                    "invalid_response_encoding"); return out
                            }
                        let parsed = ckbParseBuildInventoryRow(line)
                        if (!parsed[0].ok || (out.rows.size > 0 &&
                            out.rows[out.rows.size - 1].identity >=
                                parsed[1].identity)) {
                            out.contract = ckbBuildInputsFailure(
                                "knowledge_inventory_noncanonical"); return out
                        }
                        out.rows.add(parsed[1]); pending.clear()
                        if (out.rows.size > 100000) {
                            out.contract = ckbBuildInputsFailure(
                                "knowledge_inventory_row_count_exceeded")
                            return out
                        }
                    } else {
                        pending.add(byte)
                        if (pending.size > 64 * 1024) {
                            out.contract = ckbBuildInputsFailure(
                                "knowledge_inventory_line_size_exceeded")
                            return out
                        }
                    }
                }
                out.size += count
                if (out.size > asset.size) {
                    out.contract = ckbBuildInputsFailure(
                        "build_input_size_mismatch"); return out
                }
                digest.write(chunk)
            }
            let observed = handle.observedEntry()
            if (pending.size != 0 || out.size != asset.size ||
                !ckbBuildInputsEntriesEqual(expected, observed)) {
                out.contract = ckbBuildInputsFailure(
                    "build_input_entry_changed"); return out
            }
            out.sha256 = ckbBuildInputsDigestHash(digest)
            if (out.sha256 != asset.sha256) {
                out.contract = ckbBuildInputsFailure(
                    "build_input_hash_mismatch"); return out
            }
            out.contract = ckbBuildInputsSuccess(); out
        } finally {
            try { handle.close() } catch (_: Exception) {
                if (out.contract.ok) {
                    out.contract = ckbBuildInputsFailure(
                        "build_input_close_failed")
                }
            }
        }
    } catch (_: Exception) {
        out.contract = ckbBuildInputsFailure("build_input_read_failed"); out
    }
}

public func loadCkbReproPublicBuildInputs(root: String,
    manifest: CkbReproBuildInputManifest,
    backend: CkbReproBundleReadBackend): CkbReproLoadedBuildInputs {
    let out = CkbReproLoadedBuildInputs()
    let manifestValidation = validateCkbReproBuildInputManifest(manifest)
    if (!manifestValidation.ok) {
        out.diagnostic = manifestValidation.diagnostic; return out
    }
    try {
        let rootIdentity = backend.rootIdentity(root)
        if (!backend.rootExists(root) || rootIdentity == "") {
            out.diagnostic = "build_inputs_root_contract_invalid"; return out
        }
        let declaredPaths = HashSet<String>()
        let declaredDirectories = HashSet<String>()
        for (asset in manifest.assets) {
            declaredPaths.add(asset.relativePath)
            ckbAddBuildInputParentDirectories(
                asset.relativePath, declaredDirectories)
        }
        let listedPaths = HashSet<String>()
        let listedDirectories = HashSet<String>()
        for (entry in backend.list(root)) {
            if (!entry.withinRoot ||
                entry.canonicalPath != "${root}/${entry.relativePath}" ||
                entry.identity == "") {
                out.diagnostic = "build_inputs_root_contract_invalid"
                return out
            }
            if (entry.kind == "regular") {
                if (!declaredPaths.contains(entry.relativePath) ||
                    listedPaths.contains(entry.relativePath)) {
                    out.diagnostic = "build_inputs_root_contract_invalid"; return out
                }
                listedPaths.add(entry.relativePath)
            } else if (entry.kind == "directory") {
                if (!declaredDirectories.contains(entry.relativePath) ||
                    listedDirectories.contains(entry.relativePath)) {
                    out.diagnostic = "build_inputs_root_contract_invalid"; return out
                }
                listedDirectories.add(entry.relativePath)
            } else {
                out.diagnostic = "build_inputs_root_contract_invalid"; return out
            }
        }
        if (listedPaths.size != declaredPaths.size ||
            listedDirectories.size != declaredDirectories.size) {
            out.diagnostic = "build_inputs_root_contract_invalid"; return out
        }
        var captured = ckbCaptureBuildInputAsset(root,
            ckbBuildInputsAsset(manifest, "build_contract"), backend)
        if (!captured.contract.ok) {
            out.diagnostic = captured.contract.diagnostic; return out
        }
        let contract = parseCkbReproBuildContract(captured.bytes)
        if (!contract[0].ok) { out.diagnostic = contract[0].diagnostic; return out }
        out.buildContract = contract[1]
        if (out.buildContract.candidateVersion != manifest.candidateVersion ||
            out.buildContract.targetVersion != manifest.targetVersion ||
            out.buildContract.expectedRawCount != manifest.expectedRawCount) {
            out.diagnostic = "build_contract_manifest_mismatch"; return out
        }
        if (out.buildContract.assemblerIdentityHash !=
            ckbFirstInitReproAssemblerIdentityHash()) {
            out.diagnostic = "build_contract_assembler_identity_mismatch"
            return out
        }
        captured = ckbCaptureBuildInputAsset(root,
            ckbBuildInputsAsset(manifest, "source_lock"), backend)
        if (!captured.contract.ok) {
            out.diagnostic = captured.contract.diagnostic; return out
        }
        let lock = parseCkbReproSourceLock(captured.bytes)
        if (!lock[0].ok) { out.diagnostic = lock[0].diagnostic; return out }
        let lockValidation = validateCkbReproBuildLocks(lock[1])
        if (!lockValidation.ok) {
            out.diagnostic = lockValidation.diagnostic; return out
        }
        out.sourceLock = lock[1]
        if (manifest.schemaVersion == "ckb-repro-build-inputs-v2") {
            let capsuleAsset = ckbCaptureBuildInputAsset(root,
                ckbBuildInputsAsset(manifest, "knowledge_materials"), backend)
            if (!capsuleAsset.contract.ok) { out.diagnostic = capsuleAsset.contract.diagnostic; return out }
            let reviewed = parseCkbReproReviewedKnowledgeMaterials(capsuleAsset.bytes)
            if (!reviewed[0].ok) { out.diagnostic = reviewed[0].diagnostic; return out }
            for (material in reviewed[1]) { out.reviewedKnowledgeMaterials.add(material) }
        }
        let reviewedCoverage = validateCkbReproReviewedKnowledgeMaterialCoverage(
            out.sourceLock, out.reviewedKnowledgeMaterials)
        if (!reviewedCoverage.ok) { out.diagnostic = reviewedCoverage.diagnostic; return out }
        captured = ckbCaptureBuildInputAsset(root,
            ckbBuildInputsAsset(manifest, "source_materials"), backend)
        if (!captured.contract.ok) {
            out.diagnostic = captured.contract.diagnostic; return out
        }
        let materials = parseCkbReproSourceMaterialsManifest(captured.bytes)
        if (!materials[0].ok) {
            out.diagnostic = materials[0].diagnostic; return out
        }
        out.sourceMaterials = materials[1]
        let inventoryAsset = ckbBuildInputsAsset(
            manifest, "knowledge_inventory")
        let inventory = loadCkbReproKnowledgeInventoryAsset(
            root, inventoryAsset, backend)
        if (!inventory.contract.ok) {
            out.diagnostic = inventory.contract.diagnostic; return out
        }
        for (row in inventory.rows) { out.inventory.add(row) }
        captured = ckbCaptureBuildInputAsset(root,
            ckbBuildInputsAsset(manifest, "knowledge_selection"), backend)
        if (!captured.contract.ok) {
            out.diagnostic = captured.contract.diagnostic; return out
        }
        let selection = parseCkbReproKnowledgeSelection(captured.bytes)
        if (!selection[0].ok) {
            out.diagnostic = selection[0].diagnostic; return out
        }
        for (row in selection[1]) { out.selection.add(row) }
        captured = ckbCaptureBuildInputAsset(root,
            ckbBuildInputsAsset(manifest, "portable_policy"), backend)
        if (!captured.contract.ok) {
            out.diagnostic = captured.contract.diagnostic; return out
        }
        let policy = parseCkbPortablePathPolicy(captured.bytes)
        if (!policy[0].ok || !validateCkbPortablePathPolicyForBuild(policy[1]).ok) {
            out.diagnostic = "portable_policy_invalid"; return out
        }
        out.portablePolicy = policy[1]
        captured = ckbCaptureBuildInputAsset(root,
            ckbBuildInputsAsset(manifest, "api_routes"), backend)
        if (!captured.contract.ok) {
            out.diagnostic = captured.contract.diagnostic; return out
        }
        let routes = parseCkbReproApiRoutes(captured.bytes)
        if (!routes[0].ok) { out.diagnostic = routes[0].diagnostic; return out }
        for (route in routes[1]) { out.apiRoutes.add(route) }
        if (out.buildContract.sourceLockHash !=
                ckbBuildInputsAssetHash(manifest, "source_lock") ||
            out.buildContract.sourceMaterialsHash !=
                ckbBuildInputsAssetHash(manifest, "source_materials") ||
            out.buildContract.knowledgeInventoryHash !=
                ckbBuildInputsAssetHash(manifest, "knowledge_inventory") ||
            out.buildContract.knowledgeSelectionHash !=
                ckbBuildInputsAssetHash(manifest, "knowledge_selection") ||
            out.buildContract.portablePolicyHash !=
                ckbBuildInputsAssetHash(manifest, "portable_policy") ||
            out.buildContract.apiRoutesHash !=
                ckbBuildInputsAssetHash(manifest, "api_routes")) {
            out.diagnostic = "build_contract_asset_hash_mismatch"; return out
        }
        if (backend.rootIdentity(root) != rootIdentity) {
            out.diagnostic = "build_inputs_root_changed"; return out
        }
        out.ok = true; out.diagnostic = "ok"; out
    } catch (_: Exception) {
        out.diagnostic = "build_inputs_role_missing"; out
    }
}

private func ckbAddBuildInputParentDirectories(path: String,
    out: HashSet<String>): Unit {
    let parts = path.split("/")
    var current = ""
    for (i in 0..parts.size - 1) {
        current = if (current == "") { parts[i] }
            else { "${current}/${parts[i]}" }
        out.add(current)
    }
}

public func parseCkbReproSourceMaterialsManifest(bytes: Array<UInt8>):
    (CkbReproContractResult, CkbReproSourceMaterialsManifest) {
    let out = CkbReproSourceMaterialsManifest()
    if (bytes.size == 0 || bytes.size > 64 * 1024 * 1024) {
        return (ckbBuildInputsFailure("source_materials_size_invalid"), out)
    }
    let text = try { String.fromUtf8(bytes) } catch (_: Exception) {
        return (ckbBuildInputsFailure("invalid_response_encoding"), out)
    }
    var previous = ""
    try {
        for (line in text.split("\n")) {
            if (line == "" || line.toArray().size > 64 * 1024) {
                return (ckbBuildInputsFailure(
                    "source_materials_noncanonical"), out)
            }
            let fields = line.split("|")
            if (fields.size != 5 || (fields[1] != "fetch_required" &&
                fields[1] != "build_required") ||
                !validateCkbReproBundleRelativePath(fields[2]).ok ||
                !ckbBuildInputsHash(fields[3]) ||
                !ckbBuildInputsHash(fields[4]) ||
                (previous != "" && previous >= line)) {
                return (ckbBuildInputsFailure(
                    "source_materials_noncanonical"), out)
            }
            let entry = CkbReproSourceMaterialEntry()
            entry.sourceId = fields[0]; entry.action = fields[1]
            entry.relativePath = fields[2]; entry.expectedHash = fields[3]
            entry.canonicalIdentity = fields[4]
            out.entries.add(entry); previous = line
        }
        out.ready = true; out.diagnostic = "ok"
        if (renderCkbSourceMaterialsManifest(out) != text) {
            return (ckbBuildInputsFailure(
                "source_materials_noncanonical"),
                CkbReproSourceMaterialsManifest())
        }
        (ckbBuildInputsSuccess(), out)
    } catch (_: Exception) {
        (ckbBuildInputsFailure("source_materials_malformed"),
            CkbReproSourceMaterialsManifest())
    }
}

public func renderCkbReproKnowledgeSelectionRow(
    row: CkbReproKnowledgeSelectionRow): String {
    "{\"identity\":\"${ckbBuildInputsEscape(row.identity)}\"," +
        "\"recordKind\":\"${ckbBuildInputsEscape(row.recordKind)}\"," +
        "\"decision\":\"${ckbBuildInputsEscape(row.decision)}\"," +
        "\"reason\":\"${ckbBuildInputsEscape(row.reason)}\"}"
}

public func parseCkbReproKnowledgeSelection(bytes: Array<UInt8>):
    (CkbReproContractResult, ArrayList<CkbReproKnowledgeSelectionRow>) {
    let out = ArrayList<CkbReproKnowledgeSelectionRow>()
    if (bytes.size == 0 || bytes.size > 64 * 1024 * 1024) {
        return (ckbBuildInputsFailure("knowledge_selection_size_invalid"), out)
    }
    let text = try { String.fromUtf8(bytes) } catch (_: Exception) {
        return (ckbBuildInputsFailure("invalid_response_encoding"), out)
    }
    if (!text.endsWith("\n")) {
        return (ckbBuildInputsFailure("knowledge_selection_noncanonical"), out)
    }
    var previous = ""
    try {
        let lines = text.split("\n")
        for (i in 0..lines.size - 1) {
            let line = lines[i]
            if (line.toArray().size > 64 * 1024) {
                return (ckbBuildInputsFailure(
                    "knowledge_selection_line_size_exceeded"), out)
            }
            let object = JsonValue.fromStr(line).asObject()
            if (object.size() != 4) {
                return (ckbBuildInputsFailure(
                    "knowledge_selection_field_contract_invalid"), out)
            }
            let row = CkbReproKnowledgeSelectionRow()
            row.identity = ckbBuildInputsString(object, "identity")
            row.recordKind = ckbBuildInputsString(object, "recordKind")
            row.decision = ckbBuildInputsString(object, "decision")
            row.reason = ckbBuildInputsString(object, "reason")
            if (!ckbBuildInputsHash(row.identity) || row.recordKind == "" ||
                (row.decision != "selected" && row.decision != "excluded") ||
                row.reason == "" || renderCkbReproKnowledgeSelectionRow(row) !=
                    line || (previous != "" && previous >= row.identity)) {
                return (ckbBuildInputsFailure(
                    "knowledge_selection_noncanonical"),
                    ArrayList<CkbReproKnowledgeSelectionRow>())
            }
            previous = row.identity; out.add(row)
        }
        (ckbBuildInputsSuccess(), out)
    } catch (_: Exception) {
        (ckbBuildInputsFailure("knowledge_selection_malformed_json"),
            ArrayList<CkbReproKnowledgeSelectionRow>())
    }
}

public func parseCkbReproApiRoutes(bytes: Array<UInt8>):
    (CkbReproContractResult, ArrayList<String>) {
    let routes = ArrayList<String>()
    if (bytes.size > 64 * 1024) {
        return (ckbBuildInputsFailure("api_routes_size_exceeded"), routes)
    }
    let text = try { String.fromUtf8(bytes) } catch (_: Exception) {
        return (ckbBuildInputsFailure("invalid_response_encoding"), routes)
    }
    try {
        let object = JsonValue.fromStr(text).asObject()
        if (object.size() != 2 || ckbBuildInputsString(
            object, "schemaVersion") != "ckb-api-routes-v1") {
            return (ckbBuildInputsFailure("api_routes_field_contract_invalid"), routes)
        }
        var previous = ""
        for (value in object.get("routes").getOrThrow().asArray().getItems()) {
            let route = value.asString().getValue()
            if (!route.startsWith("/") || route.contains("..") ||
                route.contains("\\") || route.trimAscii() != route ||
                (previous != "" && previous >= route)) {
                return (ckbBuildInputsFailure("api_routes_invalid"),
                    ArrayList<String>())
            }
            routes.add(route); previous = route
        }
        if (renderCkbReproApiRoutes(routes) != text) {
            return (ckbBuildInputsFailure("api_routes_noncanonical"),
                ArrayList<String>())
        }
        (ckbBuildInputsSuccess(), routes)
    } catch (_: Exception) {
        (ckbBuildInputsFailure("api_routes_malformed_json"), ArrayList<String>())
    }
}

public func renderCkbReproApiRoutes(routes: ArrayList<String>): String {
    var values = "["
    for (i in 0..routes.size) {
        if (i > 0) { values += "," }
        values += "\"${ckbBuildInputsEscape(routes[i])}\""
    }
    "{\"schemaVersion\":\"ckb-api-routes-v1\",\"routes\":${values}]}"
}

func ckbCaptureBuildInputAsset(root: String,
    asset: CkbReproBuildInputAsset, backend: CkbReproBundleReadBackend):
    CkbReproCapturedBuildInput {
    let out = CkbReproCapturedBuildInput()
    let limit: Int64 = if (asset.role == "build_contract" ||
        asset.role == "portable_policy" || asset.role == "api_routes") {
        64 * 1024
    } else { 16 * 1024 * 1024 }
    if (asset.size < 0 || asset.size > limit) {
        out.contract = ckbBuildInputsFailure("build_input_size_exceeded"); return out
    }
    var expected = CkbReproBundleReadEntry(); var matches: Int64 = 0
    try {
        if (!backend.rootExists(root) || backend.rootIdentity(root) == "") {
            out.contract = ckbBuildInputsFailure("build_inputs_root_invalid"); return out
        }
        for (entry in backend.list(root)) {
            if (entry.relativePath == asset.relativePath) {
                expected = entry; matches += 1
            }
        }
        if (matches != 1 || expected.kind != "regular" ||
            !expected.withinRoot || expected.canonicalPath !=
                "${root}/${asset.relativePath}" || expected.size != asset.size ||
            expected.identity == "") {
            out.contract = ckbBuildInputsFailure("build_input_entry_invalid"); return out
        }
        let handle = backend.open(root, expected)
        try {
            if (!handle.noFollow()) {
                out.contract = ckbBuildInputsFailure(
                    "build_input_no_follow_required"); return out
            }
            let digest = SHA256(); let bytes = ArrayList<UInt8>()
            let buffer = Array<UInt8>(64 * 1024, repeat: UInt8(0))
            while (true) {
                let count = handle.read(buffer)
                if (count < 0 || count > buffer.size) {
                    out.contract = ckbBuildInputsFailure(
                        "build_input_read_failed"); return out
                }
                if (count == 0) { break }
                let chunk = Array<UInt8>(count, repeat: UInt8(0))
                for (i in 0..count) { chunk[i] = buffer[i]; bytes.add(buffer[i]) }
                out.size += count
                if (out.size > asset.size || out.size > limit) {
                    out.contract = ckbBuildInputsFailure(
                        "build_input_size_mismatch"); return out
                }
                digest.write(chunk)
            }
            if (out.size != asset.size || !ckbBuildInputsEntriesEqual(
                expected, handle.observedEntry())) {
                out.contract = ckbBuildInputsFailure(
                    "build_input_entry_changed"); return out
            }
            out.sha256 = ckbBuildInputsDigestHash(digest)
            if (out.sha256 != asset.sha256) {
                out.contract = ckbBuildInputsFailure(
                    "build_input_hash_mismatch"); return out
            }
            out.bytes = bytes.toArray(); out.contract = ckbBuildInputsSuccess(); out
        } finally {
            try { handle.close() } catch (_: Exception) {
                if (out.contract.ok) {
                    out.contract = ckbBuildInputsFailure("build_input_close_failed")
                }
            }
        }
    } catch (_: Exception) {
        out.contract = ckbBuildInputsFailure("build_input_read_failed"); out
    }
}

private func ckbBuildInputsAssetHash(manifest: CkbReproBuildInputManifest,
    role: String): String {
    for (asset in manifest.assets) { if (asset.role == role) { return asset.sha256 } }
    ""
}

private func ckbBuildInputsAsset(manifest: CkbReproBuildInputManifest,
    role: String): CkbReproBuildInputAsset {
    for (asset in manifest.assets) { if (asset.role == role) { return asset } }
    throw Exception("build input role missing")
}

private func ckbParseBuildInventoryRow(line: String):
    (CkbReproContractResult, CkbReproKnowledgeInventoryRow) {
    let row = CkbReproKnowledgeInventoryRow()
    try {
        let object = JsonValue.fromStr(line).asObject()
        if (object.size() != 7) {
            return (ckbBuildInputsFailure(
                "knowledge_inventory_field_contract_invalid"), row)
        }
        row.identity = ckbBuildInputsString(object, "identity")
        row.sourceId = ckbBuildInputsString(object, "sourceId")
        row.recordKind = ckbBuildInputsString(object, "recordKind")
        row.portableLocator = ckbBuildInputsString(object, "portableLocator")
        row.sourceType = ckbBuildInputsString(object, "sourceType")
        row.license = ckbBuildInputsString(object, "license")
        row.sourceLockEntryHash = ckbBuildInputsString(
            object, "sourceLockEntryHash")
        if (renderCkbReproKnowledgeInventoryRow(row) != line ||
            !ckbBuildInputsHash(row.identity) || row.sourceId == "" ||
            row.recordKind == "" || row.portableLocator == "" ||
            row.portableLocator.startsWith("/") ||
            row.portableLocator.contains("{{CKB_PATH:") ||
            (row.sourceType != "external_git" &&
                row.sourceType != "generated") || row.license == "" ||
            !ckbBuildInputsHash(row.sourceLockEntryHash)) {
            return (ckbBuildInputsFailure(
                "knowledge_inventory_noncanonical"), row)
        }
        (ckbBuildInputsSuccess(), row)
    } catch (_: Exception) {
        (ckbBuildInputsFailure("knowledge_inventory_malformed_json"), row)
    }
}

private func ckbBuildInputsEntriesEqual(left: CkbReproBundleReadEntry,
    right: CkbReproBundleReadEntry): Bool {
    left.relativePath == right.relativePath && left.kind == right.kind &&
        left.canonicalPath == right.canonicalPath &&
        left.withinRoot == right.withinRoot &&
        left.identity == right.identity && left.size == right.size
}

private func ckbBuildInputsDigestHash(digest: SHA256): String {
    let digits = "0123456789abcdef".toRuneArray()
    let out = StringBuilder()
    for (byte in digest.finish()) {
        out.append(digits[Int64(byte / UInt8(16))])
        out.append(digits[Int64(byte % UInt8(16))])
    }
    "sha256:${out.toString()}"
}

public func renderCkbReproKnowledgeInventoryRow(
    row: CkbReproKnowledgeInventoryRow): String {
    "{\"identity\":\"${ckbBuildInputsEscape(row.identity)}\"," +
        "\"sourceId\":\"${ckbBuildInputsEscape(row.sourceId)}\"," +
        "\"recordKind\":\"${ckbBuildInputsEscape(row.recordKind)}\"," +
        "\"portableLocator\":\"${ckbBuildInputsEscape(row.portableLocator)}\"," +
        "\"sourceType\":\"${ckbBuildInputsEscape(row.sourceType)}\"," +
        "\"license\":\"${ckbBuildInputsEscape(row.license)}\"," +
        "\"sourceLockEntryHash\":\"${row.sourceLockEntryHash}\"}"
}

public class CkbReproPublicRecordIdentityResult {
    public var ok: Bool = false
    public var diagnostic: String = "public_record_not_validated"
    public var identity: String = ""
    public init() {}
}

public func ckbReproValidatedPublicTypedRecordIdentity(
    record: CangjieTypedRecord, context: CkbPortablePathContext):
    CkbReproPublicRecordIdentityResult {
    let out = CkbReproPublicRecordIdentityResult()
    if (ckbReproUnknownPortablePlaceholder(
        canonicalCkbPortableTypedRecord(record), context)) {
        out.diagnostic = "portable_placeholder_unresolved"; return out
    }
    let validation = validateCkbPortableTypedRecord(record, context)
    if (!validation.ok) { out.diagnostic = validation.diagnostic; return out }
    out.identity = ckbReproPublicTypedRecordIdentity(record)
    out.ok = true; out.diagnostic = "ok"; out
}

public func ckbReproValidatedPublicRawRecordIdentity(record: RawRecord,
    context: CkbPortablePathContext): CkbReproPublicRecordIdentityResult {
    let out = CkbReproPublicRecordIdentityResult()
    if (ckbReproUnknownPortablePlaceholder(
        canonicalCkbPortableRawRecord(record), context)) {
        out.diagnostic = "portable_placeholder_unresolved"; return out
    }
    let scan = scanCkbRawPathOccurrences(record, context)
    if (!scan.ready) { out.diagnostic = scan.diagnostic; return out }
    let metadata = validateCkbPortableMetadata(record.metadata, context)
    if (!metadata.ok) { out.diagnostic = metadata.diagnostic; return out }
    if (record.contentHash !=
        cangjieTypedRecordContentHash(record.sourceId, record.content)) {
        out.diagnostic = "portable_raw_content_hash_mismatch"; return out
    }
    out.identity = ckbReproPublicRawRecordIdentity(record)
    out.ok = true; out.diagnostic = "ok"; out
}

private func ckbReproUnknownPortablePlaceholder(value: String,
    context: CkbPortablePathContext): Bool {
    var remaining = value
    for (placeholder in context.policy.placeholders) {
        remaining = remaining.replace(placeholder, "")
    }
    remaining.contains("{{CKB_PATH:")
}

public func validateCkbReproActualRecordCoverage(
    records: CkbReproActualSourceRecords, lock: CkbReproSourceLock,
    inventory: ArrayList<CkbReproKnowledgeInventoryRow>,
    selection: ArrayList<CkbReproKnowledgeSelectionRow>,
    context: CkbPortablePathContext): CkbReproActualCoverageResult {
    let out = CkbReproActualCoverageResult()
    let lockValidation = validateCkbReproBuildLocks(lock)
    if (!lockValidation.ok) { out.diagnostic = lockValidation.diagnostic; return out }
    if (!records.ok) { out.diagnostic = records.diagnostic; return out }
    let locks = HashMap<String, CkbReproSourceLockEntry>()
    for (entry in lock.entries) { locks[entry.sourceId] = entry }
    let inventoryById = HashMap<String, CkbReproKnowledgeInventoryRow>()
    for (row in inventory) {
        if (ckbBuildInputsEvaluationKind(row.recordKind)) {
            out.diagnostic = "eval_support_inventory_forbidden"; return out
        }
        if (inventoryById.contains(row.identity) || !locks.contains(row.sourceId)) {
            out.diagnostic = "actual_inventory_mapping_invalid"; return out
        }
        let source = locks.get(row.sourceId).getOrThrow()
        if (row.sourceType != source.sourceType || row.license != source.license ||
            row.sourceLockEntryHash !=
                canonicalCkbReproSourceLockEntryHash(source)) {
            out.diagnostic = "actual_inventory_source_lock_mismatch"; return out
        }
        inventoryById[row.identity] = row
    }
    let decisions = HashMap<String, CkbReproKnowledgeSelectionRow>()
    for (row in selection) {
        if (decisions.contains(row.identity) ||
            !inventoryById.contains(row.identity) ||
            inventoryById.get(row.identity).getOrThrow().recordKind !=
                row.recordKind) {
            out.diagnostic = "actual_selection_mapping_invalid"; return out
        }
        if (row.decision == "selected") {
            if (ckbBuildInputsEvaluationKind(row.recordKind)) {
                out.diagnostic = "eval_support_selection_forbidden"; return out
            }
            out.selectedCount += 1
        } else if (row.decision == "excluded") {
            out.excludedCount += 1
        } else {
            out.diagnostic = "source_selection_decision_invalid"; return out
        }
        decisions[row.identity] = row
    }
    if (decisions.size != inventoryById.size) {
        out.diagnostic = "actual_selection_mapping_invalid"; return out
    }
    let actualIds = HashSet<String>()
    for (record in records.typed) {
        if (ckbBuildInputsEvaluationKind(record.recordKind)) {
            out.diagnostic = "eval_support_actual_record_forbidden"; return out
        }
        let identity = ckbReproValidatedPublicTypedRecordIdentity(record, context)
        if (!identity.ok || actualIds.contains(identity.identity) ||
            !inventoryById.contains(identity.identity)) {
            out.diagnostic = "actual_record_inventory_mismatch"; return out
        }
        let row = inventoryById.get(identity.identity).getOrThrow()
        if (row.recordKind != record.recordKind) {
            out.diagnostic = "actual_record_inventory_mismatch"; return out
        }
        actualIds.add(identity.identity)
    }
    for (record in records.raw) {
        let identity = ckbReproValidatedPublicRawRecordIdentity(record, context)
        if (!identity.ok || actualIds.contains(identity.identity) ||
            !inventoryById.contains(identity.identity)) {
            out.diagnostic = "actual_record_inventory_mismatch"; return out
        }
        let row = inventoryById.get(identity.identity).getOrThrow()
        if (row.recordKind != "raw") {
            out.diagnostic = "actual_record_inventory_mismatch"; return out
        }
        actualIds.add(identity.identity)
    }
    out.actualCount = actualIds.size
    if (actualIds.size != inventoryById.size) {
        out.diagnostic = "actual_record_inventory_mismatch"; return out
    }
    out.ok = true; out.diagnostic = "ok"; out
}

public func ckbReproPublicTypedRecordIdentity(
    record: CangjieTypedRecord): String {
    benchmarkGapSha256("ckb-public-record-identity-v1|typed|" +
        canonicalCkbPortableTypedRecord(record))
}

public func ckbReproPublicRawRecordIdentity(record: RawRecord): String {
    benchmarkGapSha256("ckb-public-record-identity-v1|raw|" +
        canonicalCkbPortableRawRecord(record))
}

private func inventoryCkbPublicKnowledgeSources(
    typed: ArrayList<CangjieTypedRecord>, raw: ArrayList<RawRecord>):
    ArrayList<CkbReproKnowledgeInventoryRow> {
    let rows = ArrayList<CkbReproKnowledgeInventoryRow>()
    for (record in typed) {
        if (record.recordKind == CangjieTypedRecordKinds.EVAL_SUPPORT) { continue }
        let row = CkbReproKnowledgeInventoryRow()
        row.identity = ckbReproPublicTypedRecordIdentity(record)
        row.sourceId = record.sourceId; row.recordKind = record.recordKind
        row.portableLocator = record.path; row.sourceType = "generated"
        row.license = "declared"; rows.add(row)
    }
    for (record in raw) {
        let row = CkbReproKnowledgeInventoryRow()
        row.identity = ckbReproPublicRawRecordIdentity(record)
        row.sourceId = record.sourceId; row.recordKind = "raw"
        row.portableLocator = record.metadata.path
        row.sourceType = record.metadata.sourceType
        row.license = record.metadata.license; rows.add(row)
    }
    rows
}

private func ckbBuildInputsString(object: JsonObject,
    key: String): String {
    object.get(key).getOrThrow().asString().getValue()
}

private func ckbBuildInputsEvaluationKind(kind: String): Bool {
    let lower = kind.toAsciiLower()
    lower == CangjieTypedRecordKinds.EVAL_SUPPORT.toAsciiLower() ||
        lower.contains("humaneval") || lower.contains("benchmark") ||
        lower.contains("teacher") || lower.contains("student_solution")
}

private func ckbBuildInputsJoin(values: Array<String>, separator: String): String {
    let out = StringBuilder()
    for (i in 0..values.size) {
        if (i > 0) { out.append(separator) }; out.append(values[i])
    }
    out.toString()
}

private func ckbBuildInputsEscape(value: String): String {
    value.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n")
        .replace("\r", "\\r").replace("\t", "\\t")
}

private func ckbBuildInputsHash(value: String): Bool {
    if (!value.startsWith("sha256:") || value.toRuneArray().size != 71) {
        return false
    }
    var index: Int64 = 0
    for (rune in value.runes()) {
        if (index >= 7 && !((rune >= r'0' && rune <= r'9') ||
            (rune >= r'a' && rune <= r'f'))) { return false }
        index += 1
    }
    true
}

private func ckbBuildInputsSuccess(): CkbReproContractResult {
    let out = CkbReproContractResult(); out.ok = true
    out.diagnostic = "ok"; out
}

private func ckbBuildInputsFailure(value: String): CkbReproContractResult {
    let out = CkbReproContractResult(); out.diagnostic = value; out
}


// Public, hash-bound source bytes for reviewed knowledge. The original record
// is retained; P4 normalizes its copy at the existing source assembly boundary.
public class CkbReproReviewedKnowledgeMaterial {
    public var sourceId: String = ""
    public var originCandidateHash: String = ""
    public var originFrozenManifestHash: String = ""
    public var assetLineage: String = ""
    public var record: RawRecord = RawRecord()
    public init() {}
}

public func makeCkbReproReviewedKnowledgeMaterial(record: RawRecord,
    originCandidateHash: String, originFrozenManifestHash: String,
    assetLineage: String): CkbReproReviewedKnowledgeMaterial {
    let out = CkbReproReviewedKnowledgeMaterial()
    out.record = record; out.originCandidateHash = originCandidateHash
    out.originFrozenManifestHash = originFrozenManifestHash
    out.assetLineage = assetLineage
    out.sourceId = "generated/reviewed-knowledge/" +
        benchmarkGapSha256(canonicalCkbPortableRawRecord(record)).replace("sha256:", "")
    out
}

private func ckbReviewedMetadataJson(m: KnowledgeMetadata): String {
    let fields = [
        ("sourceId", JsonString(m.sourceId).toString()),
        ("sourceType", JsonString(m.sourceType).toString()),
        ("sourceUrl", JsonString(m.sourceUrl).toString()),
        ("repo", JsonString(m.repo).toString()),
        ("path", JsonString(m.path).toString()),
        ("symbol", JsonString(m.symbol).toString()),
        ("commit", JsonString(m.commit).toString()),
        ("docVersion", JsonString(m.docVersion).toString()),
        ("targetVersion", JsonString(m.targetVersion).toString()),
        ("sourceSet", JsonString(m.sourceSet).toString()),
        ("versionResolutionId", JsonString(m.versionResolutionId).toString()),
        ("crawlAt", JsonString(m.crawlAt).toString()),
        ("indexedAt", JsonString(m.indexedAt).toString()),
        ("knowledgeVersion", JsonString(m.knowledgeVersion).toString()),
        ("candidateVersion", JsonString(m.candidateVersion).toString()),
        ("contentSize", "${m.contentSize}"),
        ("trustLevel", JsonString(m.trustLevel).toString()),
        ("reviewState", JsonString(m.reviewState).toString()),
        ("license", JsonString(m.license).toString()),
        ("repoVisibility", JsonString(m.repoVisibility).toString())
    ]
    let out = StringBuilder(); out.append("{")
    for (index in 0..fields.size) {
        if (index > 0) { out.append(",") }
        out.append(JsonString(fields[index][0]).toString() + ":" + fields[index][1])
    }
    out.append(",\"derivedFrom\":[")
    for (index in 0..m.derivedFrom.size) {
        if (index > 0) { out.append(",") }
        out.append(JsonString(m.derivedFrom[index]).toString())
    }
    out.append("]}"); out.toString()
}

private func ckbReviewedMetadataFromJson(object: JsonObject): KnowledgeMetadata {
    if (object.size() != 21) { throw Exception("reviewed_metadata_fields_invalid") }
    let m = KnowledgeMetadata()
    m.sourceId = object.get("sourceId").getOrThrow().asString().getValue()
    m.sourceType = object.get("sourceType").getOrThrow().asString().getValue()
    m.sourceUrl = object.get("sourceUrl").getOrThrow().asString().getValue()
    m.repo = object.get("repo").getOrThrow().asString().getValue()
    m.path = object.get("path").getOrThrow().asString().getValue()
    m.symbol = object.get("symbol").getOrThrow().asString().getValue()
    m.commit = object.get("commit").getOrThrow().asString().getValue()
    m.docVersion = object.get("docVersion").getOrThrow().asString().getValue()
    m.targetVersion = object.get("targetVersion").getOrThrow().asString().getValue()
    m.sourceSet = object.get("sourceSet").getOrThrow().asString().getValue()
    m.versionResolutionId = object.get("versionResolutionId").getOrThrow().asString().getValue()
    m.crawlAt = object.get("crawlAt").getOrThrow().asString().getValue()
    m.indexedAt = object.get("indexedAt").getOrThrow().asString().getValue()
    m.knowledgeVersion = object.get("knowledgeVersion").getOrThrow().asString().getValue()
    m.candidateVersion = object.get("candidateVersion").getOrThrow().asString().getValue()
    m.contentSize = object.get("contentSize").getOrThrow().asInt().getValue()
    m.trustLevel = object.get("trustLevel").getOrThrow().asString().getValue()
    m.reviewState = object.get("reviewState").getOrThrow().asString().getValue()
    m.license = object.get("license").getOrThrow().asString().getValue()
    m.repoVisibility = object.get("repoVisibility").getOrThrow().asString().getValue()
    let derived = ArrayList<String>()
    for (value in object.get("derivedFrom").getOrThrow().asArray().getItems()) {
        derived.add(value.asString().getValue())
    }
    m.derivedFrom = derived.toArray(); m
}

public func renderCkbReproReviewedKnowledgeMaterial(
    material: CkbReproReviewedKnowledgeMaterial): String {
    let record = material.record
    let recordJson = "{\"sourceId\":" + JsonString(record.sourceId).toString() +
        ",\"title\":" + JsonString(record.title).toString() +
        ",\"content\":" + JsonString(record.content).toString() +
        ",\"contentHash\":" + JsonString(record.contentHash).toString() +
        ",\"requiresReview\":${record.requiresReview},\"metadata\":" +
        ckbReviewedMetadataJson(record.metadata) + "}"
    "{\"schemaVersion\":\"ckb-reviewed-knowledge-material-v1\",\"sourceId\":" +
        JsonString(material.sourceId).toString() + ",\"originCandidateHash\":" +
        JsonString(material.originCandidateHash).toString() + ",\"originFrozenManifestHash\":" +
        JsonString(material.originFrozenManifestHash).toString() + ",\"assetLineage\":" +
        JsonString(material.assetLineage).toString() + ",\"recordHash\":" +
        JsonString(benchmarkGapSha256(canonicalCkbPortableRawRecord(record))).toString() +
        ",\"record\":" + recordJson + "}\n"
}

public func ckbReproReviewedKnowledgeMaterialSource(
    material: CkbReproReviewedKnowledgeMaterial): CkbReproSourceLockEntry {
    let source = CkbReproSourceLockEntry()
    source.sourceId = material.sourceId; source.sourceType = "generated"
    source.generatorId = "ckb-reviewed-knowledge-material-v1"; source.generatorVersion = "1"
    source.generatorSourceHash = benchmarkGapSha256(
        "ckb-reviewed-knowledge-material-v1|1|canonical-raw-record")
    source.inputHashes.add(benchmarkGapSha256(canonicalCkbPortableRawRecord(material.record)))
    source.inputHashes.add(material.originCandidateHash)
    source.inputHashes.add(material.originFrozenManifestHash)
    source.outputHash = benchmarkGapSha256(renderCkbReproReviewedKnowledgeMaterial(material))
    source.outputPath = material.record.metadata.path; source.license = material.record.metadata.license
    source.assemblyRole = "generated_guidance"; source.outputKind = CangjieTypedRecordKinds.KNOWLEDGE_ATOM
    source
}

public func validateCkbReproReviewedKnowledgeMaterial(
    material: CkbReproReviewedKnowledgeMaterial): CkbReproContractResult {
    if (!ckbBuildInputsHash(material.originCandidateHash) ||
        !ckbBuildInputsHash(material.originFrozenManifestHash)) {
        return ckbBuildInputsFailure("reviewed_knowledge_material_hash_invalid")
    }
    let record = material.record
    if (record.sourceId == "" || record.title == "" || record.content == "" || record.contentHash == "" ||
        record.requiresReview || record.metadata.sourceId != record.sourceId ||
        record.metadata.sourceSet != CangjieSourceSets.KNOWLEDGE_ATOMS ||
        record.metadata.knowledgeVersion == "" || record.metadata.candidateVersion == "" ||
        ![ReviewStates.REVIEWED, ReviewStates.TRUSTED].contains(record.metadata.reviewState) ||
        !["independent", "humaneval_164_derived"].contains(material.assetLineage)) {
        return ckbBuildInputsFailure("reviewed_knowledge_material_invalid")
    }
    if (record.content.toArray().size > 64 * 1024 ||
        renderCkbReproReviewedKnowledgeMaterial(material).toArray().size > 64 * 1024) {
        return ckbBuildInputsFailure("reviewed_knowledge_material_size_invalid")
    }
    let expected = "generated/reviewed-knowledge/" +
        benchmarkGapSha256(canonicalCkbPortableRawRecord(record)).replace("sha256:", "")
    if (material.sourceId != expected) {
        return ckbBuildInputsFailure("reviewed_knowledge_material_hash_mismatch")
    }
    let portable = normalizeCkbRawRecordPortablePaths(record, CkbPortablePathContext())
    if (!portable.ok || !ckbReproValidatedPublicRawRecordIdentity(
        portable.record, CkbPortablePathContext()).ok) {
        return ckbBuildInputsFailure("reviewed_knowledge_material_invalid")
    }
    let lock = CkbReproSourceLock(); lock.entries.add(ckbReproReviewedKnowledgeMaterialSource(material))
    if (!validateCkbReproBuildLocks(lock).ok) {
        return ckbBuildInputsFailure("reviewed_knowledge_material_invalid")
    }
    ckbBuildInputsSuccess()
}

private func ckbReviewedMaterialFromJson(object: JsonObject):
    (CkbReproContractResult, CkbReproReviewedKnowledgeMaterial) {
    let material = CkbReproReviewedKnowledgeMaterial()
    if (object.size() != 7 || ckbBuildInputsString(object, "schemaVersion") !=
        "ckb-reviewed-knowledge-material-v1") {
        return (ckbBuildInputsFailure("reviewed_knowledge_material_contract_invalid"), material)
    }
    material.sourceId = ckbBuildInputsString(object, "sourceId")
    material.originCandidateHash = ckbBuildInputsString(object, "originCandidateHash")
    material.originFrozenManifestHash = ckbBuildInputsString(object, "originFrozenManifestHash")
    material.assetLineage = ckbBuildInputsString(object, "assetLineage")
    let value = object.get("record").getOrThrow().asObject()
    if (value.size() != 6) {
        return (ckbBuildInputsFailure("reviewed_knowledge_material_contract_invalid"), material)
    }
    let record = RawRecord()
    record.sourceId = ckbBuildInputsString(value, "sourceId"); record.title = ckbBuildInputsString(value, "title")
    record.content = ckbBuildInputsString(value, "content"); record.contentHash = ckbBuildInputsString(value, "contentHash")
    record.requiresReview = value.get("requiresReview").getOrThrow().asBool().getValue()
    record.metadata = ckbReviewedMetadataFromJson(value.get("metadata").getOrThrow().asObject())
    material.record = record
    if (ckbBuildInputsString(object, "recordHash") != benchmarkGapSha256(canonicalCkbPortableRawRecord(record))) {
        return (ckbBuildInputsFailure("reviewed_knowledge_material_hash_mismatch"), material)
    }
    (validateCkbReproReviewedKnowledgeMaterial(material), material)
}

public func parseCkbReproReviewedKnowledgeMaterial(bytes: Array<UInt8>):
    (CkbReproContractResult, CkbReproReviewedKnowledgeMaterial) {
    let empty = CkbReproReviewedKnowledgeMaterial()
    if (bytes.size <= 0 || bytes.size > 64 * 1024) {
        return (ckbBuildInputsFailure("reviewed_knowledge_material_size_invalid"), empty)
    }
    let text = try { String.fromUtf8(bytes) } catch (_: Exception) {
        return (ckbBuildInputsFailure("invalid_response_encoding"), empty)
    }
    try {
        let parsed = ckbReviewedMaterialFromJson(JsonValue.fromStr(text).asObject())
        if (!parsed[0].ok) { return parsed }
        if (renderCkbReproReviewedKnowledgeMaterial(parsed[1]) != text) {
            return (ckbBuildInputsFailure("reviewed_knowledge_material_noncanonical"), empty)
        }
        parsed
    } catch (_: Exception) { (ckbBuildInputsFailure("malformed_json"), empty) }
}

public func renderCkbReproReviewedKnowledgeMaterials(
    materials: ArrayList<CkbReproReviewedKnowledgeMaterial>): String {
    let rows = ArrayList<String>()
    for (material in materials) { rows.add(renderCkbReproReviewedKnowledgeMaterial(material).trimAscii()) }
    let ordered = rows.toArray(); sort(ordered)
    "{\"schemaVersion\":\"ckb-reviewed-knowledge-materials-v1\",\"materials\":[" +
        ckbBuildInputsJoin(ordered, ",") + "]}\n"
}

public func parseCkbReproReviewedKnowledgeMaterials(bytes: Array<UInt8>):
    (CkbReproContractResult, ArrayList<CkbReproReviewedKnowledgeMaterial>) {
    let out = ArrayList<CkbReproReviewedKnowledgeMaterial>()
    if (bytes.size <= 0 || bytes.size > 64 * 1024 * 1024) {
        return (ckbBuildInputsFailure("reviewed_knowledge_materials_size_invalid"), out)
    }
    let text = try { String.fromUtf8(bytes) } catch (_: Exception) {
        return (ckbBuildInputsFailure("invalid_response_encoding"), out)
    }
    try {
        let object = JsonValue.fromStr(text).asObject()
        if (object.size() != 2 || ckbBuildInputsString(object, "schemaVersion") !=
            "ckb-reviewed-knowledge-materials-v1") {
            return (ckbBuildInputsFailure("reviewed_knowledge_material_contract_invalid"), out)
        }
        let seen = HashSet<String>()
        for (value in object.get("materials").getOrThrow().asArray().getItems()) {
            let parsed = ckbReviewedMaterialFromJson(value.asObject())
            if (!parsed[0].ok) { return (parsed[0], out) }
            if (!seen.add(parsed[1].sourceId)) {
                return (ckbBuildInputsFailure("reviewed_knowledge_material_duplicate"), out)
            }
            out.add(parsed[1])
        }
        if (out.isEmpty()) { return (ckbBuildInputsFailure("reviewed_knowledge_material_invalid"), out) }
        if (renderCkbReproReviewedKnowledgeMaterials(out) != text) {
            return (ckbBuildInputsFailure("reviewed_knowledge_material_noncanonical"), out)
        }
        (ckbBuildInputsSuccess(), out)
    } catch (_: Exception) { (ckbBuildInputsFailure("malformed_json"), out) }
}

public func validateCkbReproReviewedKnowledgeMaterialSourceBinding(
    material: CkbReproReviewedKnowledgeMaterial,
    source: CkbReproSourceLockEntry): CkbReproContractResult {
    let valid = validateCkbReproReviewedKnowledgeMaterial(material)
    if (!valid.ok) { return valid }
    if (canonicalCkbReproSourceLockEntryHash(source) !=
        canonicalCkbReproSourceLockEntryHash(ckbReproReviewedKnowledgeMaterialSource(material))) {
        return ckbBuildInputsFailure("reviewed_knowledge_material_source_mismatch")
    }
    ckbBuildInputsSuccess()
}

public func validateCkbReproReviewedKnowledgeMaterialCoverage(lock: CkbReproSourceLock,
    materials: ArrayList<CkbReproReviewedKnowledgeMaterial>): CkbReproContractResult {
    let expected = HashMap<String, CkbReproSourceLockEntry>()
    for (source in lock.entries) {
        if (source.generatorId == "ckb-reviewed-knowledge-material-v1") { expected[source.sourceId] = source }
    }
    let seen = HashSet<String>()
    for (material in materials) {
        if (seen.contains(material.sourceId) || !expected.contains(material.sourceId)) {
            return ckbBuildInputsFailure("reviewed_knowledge_materials_source_coverage_mismatch")
        }
        let result = validateCkbReproReviewedKnowledgeMaterialSourceBinding(
            material, expected.get(material.sourceId).getOrThrow())
        if (!result.ok) { return result }
        seen.add(material.sourceId)
    }
    if (seen.size != expected.size) {
        return ckbBuildInputsFailure("reviewed_knowledge_materials_source_coverage_mismatch")
    }
    ckbBuildInputsSuccess()
}

func ckbReproIsRawKnowledgeSource(source: CkbReproSourceLockEntry): Bool {
    source.sourceType == "generated" && ["ckb-cangjie-guidance-v1",
        "ckb-reviewed-knowledge-material-v1"].contains(source.generatorId)
}
