package cangjie_community_knowledge_base

import std.collection.{ArrayList, HashMap, HashSet}
import std.fs.{Directory, File, Path, canonicalize, exists, remove, rename}
import std.sort.*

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
    if (args.size == 0 || args[0] != "ckb-c125-public-build-input-export") {
        out.diagnostic = "public_build_input_export_command_required"; return out
    }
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
            "--candidate-version"].contains(arg)) {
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
        else { out.candidateVersion = value }
        i += 2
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
    temporaryBase: String):
    (Bool, String, String, String, Int64) {
    let sourceCache = temporaryBase + ".inventory-source-cache"
    let ownedRoot = temporaryBase + ".inventory-owned-sources"
    if (exists(Path(sourceCache)) || exists(Path(ownedRoot))) {
        return (false, "public_build_input_inventory_temporary_exists", "", "", 0)
    }
    let backend = CkbPinnedSourceMaterialBackend(lock, sourceCache)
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
            if (source.generatorId == "ckb-cangjie-guidance-v1") {
                rawSources[source.outputPath] = source
            }
        }
        for (material in materials.entries) {
            let source = match (sourcesById.get(material.sourceId)) {
                case Some(value) => value
                case None => return (false,
                    "public_build_input_inventory_source_missing", "", "", 0)
            }
            if (source.generatorId != "ckb-cangjie-guidance-v1") {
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
    let result = exportCkbPublicBuildInputs(options)
    if (options.json) {
        println("{\"ok\":${result.ok},\"diagnostic\":\"${result.diagnostic}\"," +
            "\"candidateVersion\":\"${result.candidateVersion}\"," +
            "\"expectedRawCount\":${result.expectedRawCount}," +
            "\"manifestHash\":\"${result.manifestHash}\"}")
    } else if (result.ok) {
        println("CKB public build inputs exported. candidateVersion=${result.candidateVersion} expectedRawCount=${result.expectedRawCount}")
    } else {
        println("CKB public build input export failed: ${utf8SafePrefix(redactSensitive(result.diagnostic), 160)}")
    }
    if (result.ok) { 0 } else if (options.diagnostic != "ok") { 2 } else { 1 }
}
