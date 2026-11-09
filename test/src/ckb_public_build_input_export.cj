package cangjie_community_knowledge_base_test

import std.collection.{ArrayList, HashMap, HashSet}
import std.fs.{Directory, File, Path, canonicalize, exists, remove, rename}
import std.sort.*
import stdx.encoding.json.*

public class CkbPublicBuildInputExportOptions {
    public var baseRoot: String = ""
    public var baseManifest: String = ""
    public var storeRoot: String = ""
    public var privateAuthorityRoot: String = ""
    public var buildTemporaryRoot: String = ""
    public var buildOutputRoot: String = ""
    public var outputRoot: String = ""
    public var manifestOutput: String = ""
    public var candidateVersion: String = ""
    public var reviewedKnowledge: Bool = false
    public var allowedRoot: String = ""
    public var studentContextRoot: String = ""
    public var frozenManifestPath: String = ""
    public var selectedAtomsPath: String = ""
    public var selectionProofPath: String = ""
    public var atomTestSummaryPath: String = ""
    public var json: Bool = false
    public var diagnostic: String = "not_parsed"
    public init() {}
}

public class CkbPublicBuildInputExportResult {
    public var ok: Bool = false
    public var diagnostic: String = "not_run"
    public var candidateVersion: String = ""
    public var expectedRawCount: Int64 = 0
    public var manifestHash: String = ""
    public init() {}
}

public func parseCkbPublicBuildInputExportOptions(args: Array<String>):
    CkbPublicBuildInputExportOptions {
    let out = CkbPublicBuildInputExportOptions()
    if (args.size == 0 || !["ckb-c125-public-build-input-export",
        "ckb-reviewed-knowledge-public-build-input-export"].contains(args[0])) {
        out.diagnostic = "public_build_input_export_command_required"; return out
    }
    out.reviewedKnowledge = args[0] == "ckb-reviewed-knowledge-public-build-input-export"
    let originFlags = ["--allowed-root", "--student-context-root",
        "--frozen-candidate-manifest", "--selected-atoms", "--selection-proof", "--atom-test-summary"]
    var i: Int64 = 1
    let seen = HashSet<String>()
    while (i < args.size) {
        let arg = args[i]
        if (arg == "--json") {
            if (seen.contains(arg)) { out.diagnostic = "duplicate_argument:${arg}"; return out }
            seen.add(arg); out.json = true; i += 1; continue
        }
        if (!["--base-root", "--base-manifest", "--store-root",
            "--private-authority-root", "--build-temporary-root",
            "--build-output-root", "--output-root", "--manifest-output",
            "--candidate-version"].contains(arg) &&
            !(out.reviewedKnowledge && originFlags.contains(arg))) {
            out.diagnostic = "unknown_argument:${arg}"; return out
        }
        if (seen.contains(arg) || i + 1 >= args.size || args[i + 1].startsWith("--")) {
            out.diagnostic = if (seen.contains(arg)) { "duplicate_argument:${arg}" }
                else { "missing_argument_value:${arg}" }
            return out
        }
        seen.add(arg); let value = args[i + 1]
        if (arg == "--base-root") { out.baseRoot = value }
        else if (arg == "--base-manifest") { out.baseManifest = value }
        else if (arg == "--store-root") { out.storeRoot = value }
        else if (arg == "--private-authority-root") {
            out.privateAuthorityRoot = value
        } else if (arg == "--build-temporary-root") {
            out.buildTemporaryRoot = value
        } else if (arg == "--build-output-root") {
            out.buildOutputRoot = value
        }
        else if (arg == "--output-root") { out.outputRoot = value }
        else if (arg == "--manifest-output") { out.manifestOutput = value }
        else if (arg == "--candidate-version") { out.candidateVersion = value }
        else if (arg == "--allowed-root") { out.allowedRoot = value }
        else if (arg == "--student-context-root") { out.studentContextRoot = value }
        else if (arg == "--frozen-candidate-manifest") { out.frozenManifestPath = value }
        else if (arg == "--selected-atoms") { out.selectedAtomsPath = value }
        else if (arg == "--selection-proof") { out.selectionProofPath = value }
        else { out.atomTestSummaryPath = value }
        i += 2
    }
    if (out.reviewedKnowledge) {
        for (pair in [(originFlags[0], out.allowedRoot), (originFlags[1], out.studentContextRoot),
            (originFlags[2], out.frozenManifestPath), (originFlags[3], out.selectedAtomsPath),
            (originFlags[4], out.selectionProofPath), (originFlags[5], out.atomTestSummaryPath)]) {
            if (pair[1] == "") { out.diagnostic = "required_argument_missing:${pair[0]}"; return out }
        }
    }
    for (pair in [("--base-root", out.baseRoot), ("--base-manifest", out.baseManifest),
        ("--store-root", out.storeRoot),
        ("--private-authority-root", out.privateAuthorityRoot),
        ("--build-temporary-root", out.buildTemporaryRoot),
        ("--build-output-root", out.buildOutputRoot),
        ("--output-root", out.outputRoot),
        ("--manifest-output", out.manifestOutput),
        ("--candidate-version", out.candidateVersion)]) {
        if (pair[1] == "") { out.diagnostic = "required_argument_missing:${pair[0]}"; return out }
    }
    out.diagnostic = "ok"; out
}

public func ckbC125GeneratedSource(): CkbReproSourceLockEntry {
    let source = CkbReproSourceLockEntry()
    source.sourceId = "generated/array-arraylist-toarray-abi"
    source.sourceType = "generated"
    source.generatorId = "ckb-cangjie-guidance-v1"
    source.generatorVersion = "1"
    source.generatorSourceHash = benchmarkGapSha256(
        "ckb-cangjie-guidance-v1|1|atomic-string-guidance")
    source.inputHashes.add(benchmarkGapSha256(
        "ckb-guidance-seed-v1|array-arraylist-toarray-abi"))
    source.outputPath =
        "knowledge-atom/KC-01/5f4520edae11be3d0ebb11844921df5e89fad290a43636e84dbf0d19049caebd"
    source.license = "unknown"
    source.assemblyRole = "generated_guidance"
    source.outputKind = CangjieTypedRecordKinds.KNOWLEDGE_ATOM
    source.outputHash = benchmarkGapSha256(
        ckbGenericKnowledgeAtomMaterialForSource(source).getOrThrow())
    source
}

private func ckbExportLines(values: Array<String>): String {
    let sorted = values.clone(); sort(sorted)
    let out = StringBuilder()
    for (value in sorted) { out.append(value); out.append("\n") }
    out.toString()
}

private func ckbExportAsset(role: String, path: String, text: String):
    CkbReproBuildInputAsset {
    let out = CkbReproBuildInputAsset(); out.role = role; out.relativePath = path
    out.size = text.toArray().size; out.sha256 = benchmarkGapSha256(text); out
}

private func ckbExportCanonicalExisting(path: String): Bool {
    if (!Path(path).isAbsolute() || !exists(Path(path))) { return false }
    try { canonicalize(Path(path)).toString() == path } catch (_: Exception) { false }
}

private func ckbExportNewPath(path: String): Bool {
    if (!Path(path).isAbsolute() || exists(Path(path))) { return false }
    try { canonicalize(Path(path).parent).toString() == Path(path).parent.toString() }
    catch (_: Exception) { false }
}

public func validateCkbPublicBuildInputBaseAuthority(snapshot: ActiveSnapshot,
    baseManifest: CkbReproBuildInputManifest): String {
    if (!snapshot.valid ||
        snapshot.activeVersion != baseManifest.candidateVersion ||
        snapshot.candidateVersion != baseManifest.candidateVersion ||
        snapshot.rawRecords.size != baseManifest.expectedRawCount) {
        "public_build_input_base_authority_invalid"
    } else { "ok" }
}

private func ckbExportPrivateAuthorityIdentity(options: CkbPublicBuildInputExportOptions,
    policy: String, routes: String): (Bool, String, String, CkbPortablePathContext) {
    let empty = CkbPortablePathContext()
    let root = Path(options.privateAuthorityRoot)
    let build = ckbReproReadSingleFileNoFollow(
        root.join("build-authority.json").toString(), 64 * 1024)
    let roots = ckbReproReadSingleFileNoFollow(
        root.join("local-roots.json").toString(), 128 * 1024)
    let path = ckbReproReadSingleFileNoFollow(
        root.join("path-context.json").toString(), 128 * 1024)
    let eval = ckbReproReadSingleFileNoFollow(
        root.join("eval-support.json").toString(), 16 * 1024 * 1024)
    let leakage = ckbReproReadSingleFileNoFollow(
        root.join("leakage.json").toString(), 16 * 1024 * 1024)
    if (!build[0] || !roots[0] || !path[0] || !eval[0] || !leakage[0]) {
        return (false, "public_build_input_private_authority_unreadable", "", empty)
    }
    let declared = parseCkbReproCliPrivateAuthority(build[1], "p4-build")
    let parsedPath = parseCkbReproCliPathContextBytes(
        policy.toArray(), roots[1], routes.toArray(), path[1])
    let parsedEval = parseCkbReproCliEvalSupportBytes(eval[1])
    let parsedLeakage = parseCkbReproCliLeakageAuthorityBytes(leakage[1])
    if (!declared[0].ok ||
        declared[1].localRootMap != "private-authority/local-roots.json" ||
        declared[1].pathContext != "private-authority/path-context.json" ||
        declared[1].evalSupport != "private-authority/eval-support.json" ||
        declared[1].leakageAuthority != "private-authority/leakage.json" ||
        !parsedPath[0].ok || !parsedEval[0].ok || !parsedLeakage[0].ok) {
        return (false, "public_build_input_private_authority_invalid", "", empty)
    }
    let composed = composeCkbReproCliPrivateBuildAuthority(parsedEval[1],
        parsedLeakage[1], parsedPath[1], options.buildTemporaryRoot,
        options.buildOutputRoot)
    if (!composed[0].ok) {
        return (false, composed[0].diagnostic, "", empty)
    }
    (true, "ok", ckbReproPrivateBuildAuthorityIdentity(composed[1]),
        composed[1].pathContext)
}

private func ckbExportRebuiltInventory(lock: CkbReproSourceLock,
    materials: CkbReproSourceMaterialsManifest, context: CkbPortablePathContext,
    temporaryBase: String,
    reviewedKnowledgeMaterials!: ArrayList<CkbReproReviewedKnowledgeMaterial> =
        ArrayList<CkbReproReviewedKnowledgeMaterial>()):
    (Bool, String, String, String, Int64) {
    let sourceCache = temporaryBase + ".inventory-source-cache"
    let ownedRoot = temporaryBase + ".inventory-owned-sources"
    if (exists(Path(sourceCache)) || exists(Path(ownedRoot))) {
        return (false, "public_build_input_inventory_temporary_exists", "", "", 0)
    }
    let backend = CkbPinnedSourceMaterialBackend(lock, sourceCache,
        reviewedKnowledgeMaterials: reviewedKnowledgeMaterials)
    let materializer = CkbFilesystemOwnedSourceMaterializer(ownedRoot)
    let owned = CkbReproOwnedSourceMaterials()
    try {
        let fetched = fetchAndValidateCkbSourceMaterials(materials, backend)
        if (!fetched.ok) { return (false, fetched.diagnostic, "", "", 0) }
        let generated = generateAndValidateCkbSourceMaterials(materials, backend)
        if (!generated.ok) { return (false, generated.diagnostic, "", "", 0) }
        let materialized = materializer.materialize(lock, materials, backend)
        if (!materialized.ok) {
            return (false, materialized.diagnostic, "", "", 0)
        }
        owned.ok = materialized.ok; owned.diagnostic = materialized.diagnostic
        owned.root = materialized.root; owned.proofHash = materialized.proofHash
        let records = CkbFirstInitReproSourceAssembler().assemble(materialized, lock)
        if (!records.ok) { return (false, records.diagnostic, "", "", 0) }
        let typedSources = HashMap<String, CkbReproSourceLockEntry>()
        let rawSources = HashMap<String, CkbReproSourceLockEntry>()
        let sourcesById = HashMap<String, CkbReproSourceLockEntry>()
        for (source in lock.entries) {
            sourcesById[source.sourceId] = source
            if (ckbReproIsRawKnowledgeSource(source)) {
                rawSources[source.outputPath] = source
            }
        }
        for (material in materials.entries) {
            let source = match (sourcesById.get(material.sourceId)) {
                case Some(value) => value
                case None => return (false,
                    "public_build_input_inventory_source_missing", "", "", 0)
            }
            if (!ckbReproIsRawKnowledgeSource(source)) {
                typedSources[material.relativePath] = source
            }
        }
        let inventory = ArrayList<String>()
        let selection = ArrayList<String>()
        let identities = HashSet<String>()
        for (record in records.typed) {
            let source = match (typedSources.get(record.path)) {
                case Some(value) => value
                case None => return (false,
                    "public_build_input_inventory_source_missing:${record.sourceSet}:${record.sourceFamily}:${record.sourceRef}:${record.path}", "", "", 0)
            }
            let normalized = normalizeCkbTypedRecordPortablePaths(record, context)
            if (!normalized.ok) {
                return (false, normalized.diagnostic, "", "", 0)
            }
            let row = CkbReproKnowledgeInventoryRow()
            row.identity = ckbReproPublicTypedRecordIdentity(normalized.record)
            row.sourceId = source.sourceId
            row.recordKind = normalized.record.recordKind
            row.portableLocator = normalized.record.path
            row.sourceType = source.sourceType
            row.license = source.license
            row.sourceLockEntryHash = canonicalCkbReproSourceLockEntryHash(source)
            if (identities.contains(row.identity)) {
                return (false, "public_build_input_inventory_duplicate", "", "", 0)
            }
            identities.add(row.identity)
            inventory.add(renderCkbReproKnowledgeInventoryRow(row))
            let decision = CkbReproKnowledgeSelectionRow()
            decision.identity = row.identity; decision.recordKind = row.recordKind
            decision.decision = "selected"; decision.reason = "knowledge_plane"
            selection.add(renderCkbReproKnowledgeSelectionRow(decision))
        }
        for (record in records.raw) {
            let source = match (rawSources.get(record.metadata.path)) {
                case Some(value) => value
                case None => return (false,
                    "public_build_input_inventory_source_missing:${record.metadata.path}", "", "", 0)
            }
            let normalized = normalizeCkbRawRecordPortablePaths(record, context)
            if (!normalized.ok) {
                return (false, normalized.diagnostic, "", "", 0)
            }
            let row = CkbReproKnowledgeInventoryRow()
            row.identity = ckbReproPublicRawRecordIdentity(normalized.record)
            row.sourceId = source.sourceId; row.recordKind = "raw"
            row.portableLocator = normalized.record.metadata.path
            row.sourceType = source.sourceType; row.license = source.license
            row.sourceLockEntryHash = canonicalCkbReproSourceLockEntryHash(source)
            if (identities.contains(row.identity)) {
                return (false, "public_build_input_inventory_duplicate", "", "", 0)
            }
            identities.add(row.identity)
            inventory.add(renderCkbReproKnowledgeInventoryRow(row))
            let decision = CkbReproKnowledgeSelectionRow()
            decision.identity = row.identity; decision.recordKind = "raw"
            decision.decision = "selected"; decision.reason = "knowledge_plane"
            selection.add(renderCkbReproKnowledgeSelectionRow(decision))
        }
        return (true, "ok", ckbExportLines(inventory.toArray()),
            ckbExportLines(selection.toArray()), identities.size)
    } finally {
        if (owned.root != "") { _ = materializer.cleanup(owned) }
        try { if (exists(Path(sourceCache))) {
            remove(Path(sourceCache), recursive: true)
        } } catch (_: Exception) {}
    }
}

public func exportCkbPublicBuildInputs(options: CkbPublicBuildInputExportOptions):
    CkbPublicBuildInputExportResult {
    let out = CkbPublicBuildInputExportResult()
    if (options.diagnostic != "ok") { out.diagnostic = options.diagnostic; return out }
    if (!ckbExportCanonicalExisting(options.baseRoot) ||
        !ckbExportCanonicalExisting(options.baseManifest) ||
        !ckbExportCanonicalExisting(options.storeRoot) ||
        !ckbExportCanonicalExisting(options.privateAuthorityRoot) ||
        !ckbExportNewPath(options.buildTemporaryRoot) ||
        !ckbExportNewPath(options.buildOutputRoot) ||
        !ckbExportNewPath(options.outputRoot) ||
        !ckbExportNewPath(options.manifestOutput) ||
        options.manifestOutput.startsWith(options.outputRoot + "/")) {
        out.diagnostic = "public_build_input_export_path_invalid"; return out
    }
    let manifestBytes = try { File.readFrom(Path(options.baseManifest)) }
        catch (_: Exception) { out.diagnostic = "public_build_input_base_manifest_unreadable"; return out }
    let parsed = parseCkbReproBuildInputManifest(manifestBytes)
    if (!parsed[0].ok) { out.diagnostic = parsed[0].diagnostic; return out }
    let loaded = loadCkbReproPublicBuildInputs(options.baseRoot, parsed[1],
        CkbReproFilesystemBundleReadBackend())
    if (!loaded.ok) { out.diagnostic = loaded.diagnostic; return out }
    let store = FileKnowledgeStore(options.storeRoot)
    let snapshot = store.loadActiveSnapshot()
    let source = ckbC125GeneratedSource()
    let generated = ckbGenericKnowledgeAtomRecordForSource(source)
    if (!generated[0]) { out.diagnostic = generated[1]; return out }
    let authorityDiagnostic = validateCkbPublicBuildInputBaseAuthority(
        snapshot, parsed[1])
    if (authorityDiagnostic != "ok") {
        out.diagnostic = authorityDiagnostic; return out
    }
    loaded.sourceLock.entries.add(source)
    let lockText = renderCkbReproSourceLock(loaded.sourceLock)
    let material = buildCkbSourceMaterialsManifest(loaded.sourceLock)
    if (!validateCkbReproBuildLocks(loaded.sourceLock).ok || !material.ready) {
        out.diagnostic = "public_build_input_source_lock_invalid"; return out
    }
    let materialText = renderCkbSourceMaterialsManifest(material)
    let policyText = renderCkbPortablePathPolicy(loaded.portablePolicy)
    let routesText = renderCkbReproApiRoutes(loaded.apiRoutes)
    let privateAuthority = ckbExportPrivateAuthorityIdentity(
        options, policyText, routesText)
    if (!privateAuthority[0]) {
        out.diagnostic = privateAuthority[1]; return out
    }
    let rebuilt = ckbExportRebuiltInventory(loaded.sourceLock, material,
        privateAuthority[3], options.outputRoot)
    if (!rebuilt[0] || rebuilt[4] != parsed[1].expectedRawCount + 1) {
        out.diagnostic = if (!rebuilt[0]) { rebuilt[1] }
            else { "public_build_input_inventory_count_mismatch" }
        return out
    }
    let inventoryText = rebuilt[2]
    let selectionText = rebuilt[3]
    let contract = CkbReproBuildContract()
    contract.schemaVersion = "ckb-repro-build-contract-v1"
    contract.candidateVersion = options.candidateVersion
    contract.targetVersion = parsed[1].targetVersion
    contract.expectedRawCount = parsed[1].expectedRawCount + 1
    contract.sourceLockHash = benchmarkGapSha256(lockText)
    contract.sourceMaterialsHash = benchmarkGapSha256(materialText)
    contract.knowledgeInventoryHash = benchmarkGapSha256(inventoryText)
    contract.knowledgeSelectionHash = benchmarkGapSha256(selectionText)
    contract.portablePolicyHash = benchmarkGapSha256(policyText)
    contract.apiRoutesHash = benchmarkGapSha256(routesText)
    contract.assemblerIdentityHash = ckbFirstInitReproAssemblerIdentityHash()
    contract.privateAuthorityIdentityHash = privateAuthority[2]
    let contractText = renderCkbReproBuildContract(contract)
    let payloads = [("build_contract", "build-contract.json", contractText),
        ("source_lock", "source-lock.json", lockText),
        ("source_materials", "source-materials.txt", materialText),
        ("knowledge_inventory", "source-inventory.jsonl", inventoryText),
        ("knowledge_selection", "knowledge-selection.jsonl", selectionText),
        ("portable_policy", "portable-path-policy.json", policyText),
        ("api_routes", "api-routes.json", routesText)]
    let manifest = CkbReproBuildInputManifest()
    manifest.schemaVersion = "ckb-repro-build-inputs-v1"
    manifest.candidateVersion = options.candidateVersion
    manifest.targetVersion = parsed[1].targetVersion
    manifest.expectedRawCount = parsed[1].expectedRawCount + 1
    for (payload in payloads) { manifest.assets.add(ckbExportAsset(payload[0], payload[1], payload[2])) }
    let manifestText = renderCkbReproBuildInputManifest(manifest)
    let temporary = options.outputRoot + ".tmp"
    let manifestTemporary = options.manifestOutput + ".tmp"
    if (exists(Path(temporary)) || exists(Path(manifestTemporary))) {
        out.diagnostic = "public_build_input_export_temporary_exists"; return out
    }
    try {
        Directory.create(Path(temporary), recursive: false)
        for (payload in payloads) {
            File.writeTo(Path(temporary).join(payload[1]), payload[2].toArray())
        }
        File.writeTo(Path(manifestTemporary), manifestText.toArray())
        let verified = loadCkbReproPublicBuildInputs(temporary, manifest,
            CkbReproFilesystemBundleReadBackend())
        if (!verified.ok) { out.diagnostic = verified.diagnostic; return out }
        rename(temporary, to: options.outputRoot, overwrite: false)
        rename(manifestTemporary, to: options.manifestOutput, overwrite: false)
    } catch (_: Exception) {
        out.diagnostic = "public_build_input_export_commit_failed"; return out
    } finally {
        if (exists(Path(temporary))) { try { remove(Path(temporary), recursive: true) } catch (_: Exception) {} }
        if (exists(Path(manifestTemporary))) { try { remove(Path(manifestTemporary)) } catch (_: Exception) {} }
    }
    out.ok = true; out.diagnostic = "ok"; out.candidateVersion = options.candidateVersion
    out.expectedRawCount = parsed[1].expectedRawCount + 1
    out.manifestHash = benchmarkGapSha256(manifestText); out
}

public func runCkbPublicBuildInputExportCli(args: Array<String>): Int64 {
    let options = parseCkbPublicBuildInputExportOptions(args)
    let result = if (options.reviewedKnowledge) { exportCkbReviewedKnowledgeBuildInputs(options) }
        else { exportCkbPublicBuildInputs(options) }
    println(renderCkbPublicBuildInputExportOutput(result, options.json))
    if (result.ok) { 0 } else if (options.diagnostic != "ok") { 2 } else { 1 }
}

public func renderCkbPublicBuildInputExportOutput(result: CkbPublicBuildInputExportResult,
    json: Bool): String {
    let diagnostic = utf8SafePrefix(redactSensitive(result.diagnostic), 160)
    if (json) {
        return "{\"ok\":${result.ok},\"diagnostic\":" + JsonString(diagnostic).toString() +
            ",\"candidateVersion\":" + JsonString(result.candidateVersion).toString() +
            ",\"expectedRawCount\":${result.expectedRawCount},\"manifestHash\":" +
            JsonString(result.manifestHash).toString() + "}"
    }
    if (result.ok) {
        "CKB public build inputs exported. candidateVersion=" +
            utf8SafePrefix(redactSensitive(result.candidateVersion), 160) +
            " expectedRawCount=${result.expectedRawCount}"
    } else { "CKB public build input export failed: ${diagnostic}" }
}

// Only promotion-managed versions may differ from a freshly curated atom.
// Normalize copies so neither the frozen source nor the curatorial record changes.
public func validateCkbReviewedKnowledgeOriginRecord(actual: RawRecord,
    curated: RawRecord): String {
    if (actual.requiresReview || actual.metadata.sourceSet != CangjieSourceSets.KNOWLEDGE_ATOMS ||
        ![ReviewStates.REVIEWED, ReviewStates.TRUSTED].contains(actual.metadata.reviewState)) {
        return "reviewed_knowledge_origin_record_invalid"
    }
    let left = normalizeCkbRawRecordPortablePaths(actual, CkbPortablePathContext())
    let right = normalizeCkbRawRecordPortablePaths(curated, CkbPortablePathContext())
    if (!left.ok || !right.ok) { return "reviewed_knowledge_origin_record_invalid" }
    right.record.metadata.knowledgeVersion = left.record.metadata.knowledgeVersion
    right.record.metadata.candidateVersion = left.record.metadata.candidateVersion
    if (canonicalCkbPortableRawRecord(left.record) != canonicalCkbPortableRawRecord(right.record)) {
        "reviewed_knowledge_origin_record_mismatch"
    } else { "ok" }
}

public func loadCkbReviewedKnowledgeExportMaterial(options: CkbPublicBuildInputExportOptions,
    store: FileKnowledgeStore, work: String): (Bool, String, CkbReproReviewedKnowledgeMaterial) {
    let result = loadCkbReviewedKnowledgeExportMaterials(options, store, work)
    if (!result[0]) { return (false, result[1], CkbReproReviewedKnowledgeMaterial()) }
    if (result[2].size != 1) { return (false, "selected_atoms_invalid", CkbReproReviewedKnowledgeMaterial()) }
    (true, "ok", result[2][0])
}

public func loadCkbReviewedKnowledgeExportMaterials(options: CkbPublicBuildInputExportOptions,
    store: FileKnowledgeStore, work: String):
    (Bool, String, ArrayList<CkbReproReviewedKnowledgeMaterial>) {
    let empty = ArrayList<CkbReproReviewedKnowledgeMaterial>()
    let context = readStudentContextBundleV2(options.studentContextRoot)
    if (!context.ok || context.validationLevel != "student_validated") {
        return (false, "reviewed_knowledge_origin_context_invalid", empty)
    }
    if (validateFrozenStudentKnowledgeReference(options.allowedRoot, context.knowledgeReference,
        options.frozenManifestPath, store) != "ok") {
        return (false, "reviewed_knowledge_origin_reference_invalid", empty)
    }
    let write = CkbFrozenKnowledgeReferenceWriteOptions()
    write.allowedRoot = options.allowedRoot; write.selectedAtomsPath = options.selectedAtomsPath
    write.selectionProofPath = options.selectionProofPath; write.atomTestSummaryPath = options.atomTestSummaryPath
    write.frozenManifestPath = options.frozenManifestPath
    write.outputPath = Path(work).join("origin-reference.json").toString()
    let reference = ckbWriteDerivedFrozenKnowledgeReference(store, write)
    if (!reference.ok) { return (false, reference.diagnostic, empty) }
    if (reference.referenceJson + "\n" != context.knowledgeReference ||
        reference.knowledgeCandidateHash != context.knowledgeHash) {
        return (false, "reviewed_knowledge_origin_reference_mismatch", empty)
    }
    let selected = ckbReproReadSingleFileNoFollow(options.selectedAtomsPath, 16 * 1024 * 1024)
    let frozen = ckbReproReadSingleFileNoFollow(options.frozenManifestPath, 64 * 1024)
    if (!selected[0] || !frozen[0]) { return (false, "reviewed_knowledge_origin_unreadable", empty) }
    let selectedText = try { String.fromUtf8(selected[1]) } catch (_: Exception) {
        return (false, "invalid_response_encoding", empty)
    }
    let parsed = parseBenchmarkGapInputsJsonl(selectedText)
    if (!parsed.ok || parsed.inputs.isEmpty()) { return (false, "selected_atoms_invalid", empty) }
    let curated = curateBenchmarkGapRecords(parsed.inputs)
    if (!curated.ok || curated.records.size != parsed.inputs.size) { return (false, "selected_atoms_invalid", empty) }
    let snapshot = store.loadActiveSnapshot()
    if (!snapshot.valid) { return (false, "reviewed_knowledge_origin_snapshot_invalid", empty) }
    let materials = ArrayList<CkbReproReviewedKnowledgeMaterial>()
    for (value in curated.records) {
        let expected = RawRecord()
        expected.sourceId = value.sourceId; expected.title = value.title; expected.content = value.chunk
        expected.metadata = cangjieCopyKnowledgeMetadata(value.metadata); expected.requiresReview = value.requiresReview
        expected.contentHash = cangjieTypedRecordContentHash(expected.sourceId, expected.content)
        var count: Int64 = 0; var actual = RawRecord()
        for (record in snapshot.rawRecords) {
            if (record.sourceId == expected.sourceId) { count += 1; actual = record }
        }
        if (count != 1) { return (false, "reviewed_knowledge_origin_record_not_unique", empty) }
        let semantic = validateCkbReviewedKnowledgeOriginRecord(actual, expected)
        if (semantic != "ok") { return (false, semantic, empty) }
        let material = makeCkbReproReviewedKnowledgeMaterial(actual, reference.knowledgeCandidateHash,
            ckbReproBundleHash(frozen[1]), context.knowledgeLineage)
        let valid = validateCkbReproReviewedKnowledgeMaterial(material)
        if (!valid.ok) { return (false, valid.diagnostic, empty) }
        materials.add(material)
    }
    (true, "ok", materials)
}

private func ckbReviewedExportPathsValid(options: CkbPublicBuildInputExportOptions): Bool {
    let protectedRoots = [options.baseRoot, options.storeRoot, options.privateAuthorityRoot,
        options.studentContextRoot]
    for (path in [options.allowedRoot, options.baseManifest, options.frozenManifestPath,
        options.selectedAtomsPath, options.selectionProofPath, options.atomTestSummaryPath]) {
        if (!ckbExportCanonicalExisting(path)) { return false }
    }
    for (path in protectedRoots) { if (!ckbExportCanonicalExisting(path)) { return false } }
    if (options.manifestOutput != Path(options.outputRoot).join("public-build-input-manifest.json").toString()) {
        return false
    }
    let outputs = [options.outputRoot, options.outputRoot + ".tmp", options.outputRoot + ".work",
        options.outputRoot + ".inventory-source-cache", options.outputRoot + ".inventory-owned-sources",
        options.buildTemporaryRoot, options.buildOutputRoot]
    for (i in 0..outputs.size) {
        if (!ckbExportNewPath(outputs[i])) { return false }
        for (root in protectedRoots) {
            if (outputs[i] == root || outputs[i].startsWith(root + "/") || root.startsWith(outputs[i] + "/")) {
                return false
            }
        }
        for (j in 0..i) {
            if (outputs[i] == outputs[j] || outputs[i].startsWith(outputs[j] + "/") ||
                outputs[j].startsWith(outputs[i] + "/")) { return false }
        }
    }
    true
}

private func ckbReviewedExportInputHashes(options: CkbPublicBuildInputExportOptions):
    (Bool, HashMap<String, String>) {
    let paths = ArrayList<String>()
    for (path in [options.baseManifest, options.frozenManifestPath, options.selectedAtomsPath,
        options.selectionProofPath, options.atomTestSummaryPath]) { paths.add(path) }
    for (name in ["student-context-manifest.json", "student-agents-rules.json", "AGENTS.md",
        "student-skills.json", "student-skills.prompt.md", "knowledge-reference.json", "combination-audit.json"]) {
        paths.add(Path(options.studentContextRoot).join(name).toString())
    }
    for (name in ["build-authority.json", "local-roots.json", "path-context.json", "eval-support.json", "leakage.json"]) {
        paths.add(Path(options.privateAuthorityRoot).join(name).toString())
    }
    let hashes = HashMap<String, String>()
    for (path in paths) {
        let captured = ckbReproReadSingleFileNoFollow(path, 64 * 1024 * 1024)
        if (!captured[0]) { return (false, hashes) }
        hashes[path] = ckbReproBundleHash(captured[1])
    }
    (true, hashes)
}

// One envelope rename commits the manifest and all source assets together.
// The read-backend seam is the same one used by the native public-input loader.
public func publishCkbReviewedBuildInputEnvelope(outputRoot: String, manifestOutput: String,
    manifest: CkbReproBuildInputManifest, payloads: Array<(String, String, String)>,
    reader!: CkbReproBundleReadBackend = CkbReproFilesystemBundleReadBackend()): CkbPublicBuildInputExportResult {
    let out = CkbPublicBuildInputExportResult()
    let stage = outputRoot + ".tmp"; let bundle = Path(stage).join("public-build-inputs")
    let manifestName = "public-build-input-manifest.json"
    if (!ckbExportNewPath(outputRoot) || !ckbExportNewPath(stage) ||
        manifestOutput != Path(outputRoot).join(manifestName).toString()) {
        out.diagnostic = "public_build_input_export_path_invalid"; return out
    }
    if (manifest.schemaVersion != "ckb-repro-build-inputs-v2" ||
        !validateCkbReproBuildInputManifest(manifest).ok || payloads.size != manifest.assets.size) {
        out.diagnostic = "public_build_input_export_payload_invalid"; return out
    }
    let names = ArrayList<String>(); let roles = HashSet<String>()
    for (payload in payloads) {
        var matched = false
        for (asset in manifest.assets) {
            if (asset.role == payload[0] && asset.relativePath == payload[1] &&
                asset.size == payload[2].toArray().size && asset.sha256 == benchmarkGapSha256(payload[2])) {
                matched = true
            }
        }
        if (!matched || payload[1].contains("/") || !roles.add(payload[0])) {
            out.diagnostic = "public_build_input_export_payload_invalid"; return out
        }
        names.add(payload[1])
    }
    let manifestText = renderCkbReproBuildInputManifest(manifest)
    var stageIdentity = ""; var bundleIdentity = ""
    try {
        Directory.create(Path(stage), recursive: false)
        stageIdentity = ckbReproDirectoryOwnershipIdentity(stage)
        Directory.create(bundle, recursive: false)
        bundleIdentity = ckbReproDirectoryOwnershipIdentity(bundle.toString())
        if (stageIdentity == "" || bundleIdentity == "") {
            out.diagnostic = "public_build_input_export_ownership_invalid"; return out
        }
        for (payload in payloads) { File.writeTo(bundle.join(payload[1]), payload[2].toArray()) }
        File.writeTo(Path(stage).join(manifestName), manifestText.toArray())
        let verified = loadCkbReproPublicBuildInputs(bundle.toString(), manifest, reader)
        if (!verified.ok) { out.diagnostic = verified.diagnostic; return out }
        let capturedManifest = ckbReproReadSingleFileNoFollow(Path(stage).join(manifestName).toString(), 128 * 1024)
        if (!capturedManifest[0] || capturedManifest[1] != manifestText.toArray() ||
            ckbReproDirectoryOwnershipIdentity(stage) != stageIdentity ||
            ckbReproDirectoryOwnershipIdentity(bundle.toString()) != bundleIdentity) {
            out.diagnostic = "public_build_input_export_readback_failed"; return out
        }
        rename(stage, to: outputRoot, overwrite: false)
        if (ckbReproDirectoryOwnershipIdentity(outputRoot) != stageIdentity) {
            out.diagnostic = "public_build_input_export_ownership_changed"; return out
        }
        out.ok = true; out.diagnostic = "ok"; out.candidateVersion = manifest.candidateVersion
        out.expectedRawCount = manifest.expectedRawCount; out.manifestHash = benchmarkGapSha256(manifestText)
    } catch (_: Exception) { out.diagnostic = "public_build_input_export_commit_failed" }
    finally {
        if (stageIdentity != "" && exists(Path(stage))) {
            let childClean = if (bundleIdentity == "") { true } else {
                ckbReproCleanupOwnedDirectory(bundle.toString(), bundleIdentity, names.toArray())
            }
            if (!childClean || !ckbReproCleanupOwnedDirectory(stage, stageIdentity, [manifestName])) {
                out.diagnostic += ":cleanup_failed"
            }
        }
    }
    out
}

public func exportCkbReviewedKnowledgeBuildInputs(options: CkbPublicBuildInputExportOptions):
    CkbPublicBuildInputExportResult {
    var out = CkbPublicBuildInputExportResult()
    if (options.diagnostic != "ok") { out.diagnostic = options.diagnostic; return out }
    if (!options.reviewedKnowledge || !ckbReviewedExportPathsValid(options)) {
        out.diagnostic = "public_build_input_export_path_invalid"; return out
    }
    let before = ckbReviewedExportInputHashes(options)
    if (!before[0]) { out.diagnostic = "reviewed_knowledge_origin_unreadable"; return out }
    let disk = ckbReproReadSingleFileNoFollow(options.baseManifest, 128 * 1024)
    if (!disk[0]) { out.diagnostic = "public_build_input_base_manifest_unreadable"; return out }
    let parsed = parseCkbReproBuildInputManifest(disk[1])
    if (!parsed[0].ok) { out.diagnostic = parsed[0].diagnostic; return out }
    let loaded = loadCkbReproPublicBuildInputs(options.baseRoot, parsed[1], CkbReproFilesystemBundleReadBackend())
    if (!loaded.ok) { out.diagnostic = loaded.diagnostic; return out }
    if (options.candidateVersion == parsed[1].candidateVersion) {
        out.diagnostic = "reviewed_knowledge_new_candidate_version_required"; return out
    }
    let work = options.outputRoot + ".work"; var workIdentity = ""
    try {
        Directory.create(Path(work), recursive: false); workIdentity = ckbReproDirectoryOwnershipIdentity(work)
        if (workIdentity == "") { out.diagnostic = "public_build_input_export_ownership_invalid"; return out }
        let store = FileKnowledgeStore(options.storeRoot)
        let origin = loadCkbReviewedKnowledgeExportMaterials(options, store, work)
        if (!origin[0]) { out.diagnostic = origin[1]; return out }
        for (material in origin[2]) {
            let source = ckbReproReviewedKnowledgeMaterialSource(material)
            for (existing in loaded.sourceLock.entries) {
                if (existing.sourceId == source.sourceId || existing.outputPath == source.outputPath) {
                    out.diagnostic = "reviewed_knowledge_source_already_declared"; return out
                }
            }
            loaded.sourceLock.entries.add(source); loaded.reviewedKnowledgeMaterials.add(material)
        }
        let materials = buildCkbSourceMaterialsManifest(loaded.sourceLock)
        if (!validateCkbReproBuildLocks(loaded.sourceLock).ok || !materials.ready) {
            out.diagnostic = "public_build_input_source_lock_invalid"; return out
        }
        let lockText = renderCkbReproSourceLock(loaded.sourceLock)
        let materialsText = renderCkbSourceMaterialsManifest(materials)
        let policy = renderCkbPortablePathPolicy(loaded.portablePolicy)
        let routes = renderCkbReproApiRoutes(loaded.apiRoutes)
        let authority = ckbExportPrivateAuthorityIdentity(options, policy, routes)
        if (!authority[0]) { out.diagnostic = authority[1]; return out }
        let rebuilt = ckbExportRebuiltInventory(loaded.sourceLock, materials, authority[3], options.outputRoot,
            reviewedKnowledgeMaterials: loaded.reviewedKnowledgeMaterials)
        if (!rebuilt[0] || rebuilt[4] != parsed[1].expectedRawCount + origin[2].size) {
            out.diagnostic = if (!rebuilt[0]) { rebuilt[1] } else { "public_build_input_inventory_count_mismatch" }
            return out
        }
        let contract = CkbReproBuildContract()
        contract.schemaVersion = "ckb-repro-build-contract-v1"; contract.candidateVersion = options.candidateVersion
        contract.targetVersion = parsed[1].targetVersion; contract.expectedRawCount = rebuilt[4]
        contract.sourceLockHash = benchmarkGapSha256(lockText); contract.sourceMaterialsHash = benchmarkGapSha256(materialsText)
        contract.knowledgeInventoryHash = benchmarkGapSha256(rebuilt[2]); contract.knowledgeSelectionHash = benchmarkGapSha256(rebuilt[3])
        contract.portablePolicyHash = benchmarkGapSha256(policy); contract.apiRoutesHash = benchmarkGapSha256(routes)
        contract.assemblerIdentityHash = ckbFirstInitReproAssemblerIdentityHash(); contract.privateAuthorityIdentityHash = authority[2]
        let payloads = [("build_contract", "build-contract.json", renderCkbReproBuildContract(contract)),
            ("source_lock", "source-lock.json", lockText), ("source_materials", "source-materials.txt", materialsText),
            ("knowledge_inventory", "source-inventory.jsonl", rebuilt[2]),
            ("knowledge_selection", "knowledge-selection.jsonl", rebuilt[3]),
            ("portable_policy", "portable-path-policy.json", policy), ("api_routes", "api-routes.json", routes),
            ("knowledge_materials", "knowledge-materials.json", renderCkbReproReviewedKnowledgeMaterials(loaded.reviewedKnowledgeMaterials))]
        let manifest = CkbReproBuildInputManifest()
        manifest.schemaVersion = "ckb-repro-build-inputs-v2"; manifest.candidateVersion = options.candidateVersion
        manifest.targetVersion = parsed[1].targetVersion; manifest.expectedRawCount = rebuilt[4]
        for (payload in payloads) { manifest.assets.add(ckbExportAsset(payload[0], payload[1], payload[2])) }
        let after = ckbReviewedExportInputHashes(options)
        var hashesEqual = before[1].size == after[1].size
        for ((path, hash) in before[1]) {
            if (after[1].get(path) != Some(hash)) { hashesEqual = false }
        }
        let sourceContext = readStudentContextBundleV2(options.studentContextRoot)
        let sourceManifest = ckbReproReadSingleFileNoFollow(options.frozenManifestPath, 64 * 1024)
        let baseAgain = loadCkbReproPublicBuildInputs(options.baseRoot, parsed[1], CkbReproFilesystemBundleReadBackend())
        var originManifestUnchanged = sourceManifest[0]
        if (sourceManifest[0]) {
            for (material in origin[2]) {
                if (ckbReproBundleHash(sourceManifest[1]) != material.originFrozenManifestHash) {
                    originManifestUnchanged = false
                }
            }
        }
        if (!after[0] || !hashesEqual || !baseAgain.ok || !sourceContext.ok || !originManifestUnchanged ||
            validateFrozenStudentKnowledgeReference(options.allowedRoot, sourceContext.knowledgeReference,
                options.frozenManifestPath, store) != "ok") {
            out.diagnostic = "reviewed_knowledge_origin_changed"; return out
        }
        out = publishCkbReviewedBuildInputEnvelope(options.outputRoot, options.manifestOutput, manifest, payloads)
        out
    } catch (_: Exception) { out.diagnostic = "public_build_input_export_failed"; out }
    finally {
        if (workIdentity != "" && !ckbReproCleanupOwnedDirectory(work, workIdentity, ["origin-reference.json"])) {
            out.ok = false
            out.diagnostic += ":cleanup_failed"
        }
    }
}
