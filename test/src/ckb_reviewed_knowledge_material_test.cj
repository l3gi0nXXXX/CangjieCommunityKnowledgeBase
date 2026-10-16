package cangjie_community_knowledge_base_test

import std.collection.*
import std.fs.*
import stdx.encoding.json.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class CkbReviewedKnowledgeMaterialTest {
    // KM-04: exercise the existing manifest API before adding the new protocol.
    @TestCase
    public func manifestV2DeclaresExactRoles(): Unit {
        let legacy = kmMaterialManifest(false)
        @Expect(validateCkbReproBuildInputManifest(legacy).ok, true)
        let current = kmMaterialManifest(true)
        @Expect(validateCkbReproBuildInputManifest(current).ok, true)
        let rendered = renderCkbReproBuildInputManifest(current)
        @Expect(rendered.contains("\"schemaVersion\":\"ckb-repro-build-inputs-v2\""), true)
        @Expect(rendered.contains("knowledge_materials"), true)
    }
    // KM-01
    @TestCase
    public func capsuleRoundTripsCompleteMetadata(): Unit {
        let material = kmReviewedMaterial("roundtrip", longText: true)
        let before = canonicalCkbPortableRawRecord(material.record)
        @Expect(validateCkbReproReviewedKnowledgeMaterial(material).ok, true)
        let bytes = renderCkbReproReviewedKnowledgeMaterial(material).toArray()
        let parsed = parseCkbReproReviewedKnowledgeMaterial(bytes)
        @Expect(parsed[0].ok, true)
        @Expect(parsed[0].diagnostic, "ok")
        @Expect(renderCkbReproReviewedKnowledgeMaterial(parsed[1]).toArray(), bytes)
        @Expect(canonicalCkbPortableRawRecord(parsed[1].record), before)
        @Expect(parsed[1].record.metadata.derivedFrom, material.record.metadata.derivedFrom)
        @Expect(parsed[1].record.contentHash, "h-origin-roundtrip")
        @Expect(parsed[1].record.metadata.knowledgeVersion, "origin-active")
        @Expect(parsed[1].record.metadata.candidateVersion, "origin-candidate")
        @Expect(parsed[1].originCandidateHash, material.originCandidateHash)
        @Expect(parsed[1].originFrozenManifestHash, material.originFrozenManifestHash)
        @Expect(canonicalCkbPortableRawRecord(material.record), before)
    }

    // KM-02
    @TestCase
    public func capsuleRejectsMalformedAndHashDrift(): Unit {
        @Expect(parseCkbReproReviewedKnowledgeMaterial([UInt8(0xff), UInt8(0xfe)])[0].diagnostic,
            "invalid_response_encoding")
        @Expect(parseCkbReproReviewedKnowledgeMaterial("{broken".toArray())[0].diagnostic, "malformed_json")
        let material = kmReviewedMaterial("hash")
        let text = renderCkbReproReviewedKnowledgeMaterial(material)
        let changed = text.replace(JsonString(material.record.title).toString(), JsonString("changed").toString())
        @Expect(parseCkbReproReviewedKnowledgeMaterial(changed.toArray())[0].diagnostic,
            "reviewed_knowledge_material_hash_mismatch")
        @Expect(parseCkbReproReviewedKnowledgeMaterial((text + "\n").toArray())[0].diagnostic,
            "reviewed_knowledge_material_noncanonical")
        for (bad in [text.replace("{\"schemaVersion\":", "{\"unknown\":true,\"schemaVersion\":"),
            text.replace("\"record\":{", "\"record\":{\"unknown\":0,"),
            text.replace("\"derivedFrom\":[", "\"derivedFrom\":[true,")]) {
            @Expect(parseCkbReproReviewedKnowledgeMaterial(bad.toArray())[0].ok, false)
        }
        let missing = text.replace("\"assetLineage\":" + JsonString(material.assetLineage).toString() + ",", "")
        @Expect(parseCkbReproReviewedKnowledgeMaterial(missing.toArray())[0].diagnostic,
            "reviewed_knowledge_material_contract_invalid")
        let duplicated = text.replace("{\"schemaVersion\":", "{\"schemaVersion\":\"duplicate\",\"schemaVersion\":")
        @Expect(parseCkbReproReviewedKnowledgeMaterial(duplicated.toArray())[0].ok, false)
        let oversized = Array<UInt8>(64 * 1024 + 1, repeat: UInt8(65))
        @Expect(parseCkbReproReviewedKnowledgeMaterial(oversized)[0].diagnostic,
            "reviewed_knowledge_material_size_invalid")
    }

    // KM-03
    @TestCase
    public func capsuleRejectsUnsafeOrUnreviewedRecord(): Unit {
        for (kind in 0..10) {
            let material = kmReviewedMaterial("invalid")
            match (kind) {
                case 0 => material.record.requiresReview = true
                case 1 => material.record.metadata.sourceSet = "eval_support"
                case 2 => material.record.metadata.reviewState = "candidate"
                case 3 => material.record.metadata.path = "/Users/synthetic-owner/private"
                case 4 => material.record.sourceId = ""
                case 5 => material.record.title = ""
                case 6 => material.record.content = ""
                case 7 => material.originCandidateHash = ""
                case 8 => material.assetLineage = "unknown"
                case _ => material.record.metadata.sourceId = "different"
            }
            if (kind == 3) {
                material.sourceId = makeCkbReproReviewedKnowledgeMaterial(material.record,
                    material.originCandidateHash, material.originFrozenManifestHash, material.assetLineage).sourceId
            }
            @Expect(validateCkbReproReviewedKnowledgeMaterial(material).ok, false)
        }
    }

    // KM-05
    @TestCase
    public func materialCollectionIsCanonicalAndUnique(): Unit {
        let first = kmReviewedMaterial("first"); let second = kmReviewedMaterial("second")
        let a = ArrayList<CkbReproReviewedKnowledgeMaterial>(); a.add(first); a.add(second)
        let b = ArrayList<CkbReproReviewedKnowledgeMaterial>(); b.add(second); b.add(first)
        let text = renderCkbReproReviewedKnowledgeMaterials(a)
        @Expect(renderCkbReproReviewedKnowledgeMaterials(b), text)
        let parsed = parseCkbReproReviewedKnowledgeMaterials(text.toArray())
        @Expect(parsed[0].ok, true); @Expect(parsed[1].size, 2)
        @Expect(renderCkbReproReviewedKnowledgeMaterials(parsed[1]), text)
        a.add(first)
        @Expect(parseCkbReproReviewedKnowledgeMaterials(renderCkbReproReviewedKnowledgeMaterials(a).toArray())[0].diagnostic,
            "reviewed_knowledge_material_duplicate")
        @Expect(parseCkbReproReviewedKnowledgeMaterials((text + " ").toArray())[0].diagnostic,
            "reviewed_knowledge_material_noncanonical")
        @Expect(parseCkbReproReviewedKnowledgeMaterials([UInt8(0xff)])[0].diagnostic, "invalid_response_encoding")
        @Expect(parseCkbReproReviewedKnowledgeMaterials("{".toArray())[0].diagnostic, "malformed_json")
        @Expect(parseCkbReproReviewedKnowledgeMaterials(renderCkbReproReviewedKnowledgeMaterials(
            ArrayList<CkbReproReviewedKnowledgeMaterial>()).toArray())[0].ok, false)
    }

    // KM-06
    @TestCase
    public func materialSourceBindsEveryField(): Unit {
        let material = kmReviewedMaterial("source-binding")
        for (kind in 0..11) {
            let source = ckbReproReviewedKnowledgeMaterialSource(material)
            @Expect(validateCkbReproReviewedKnowledgeMaterialSourceBinding(material, source).ok, true)
            match (kind) {
                case 0 => source.sourceId += "changed"
                case 1 => source.generatorId = "unknown"
                case 2 => source.generatorVersion = "2"
                case 3 => source.generatorSourceHash = benchmarkGapSha256("changed")
                case 4 => source.inputHashes.add(benchmarkGapSha256("extra"))
                case 5 => source.outputHash = benchmarkGapSha256("changed")
                case 6 => source.outputPath = "knowledge-atom/changed"
                case 7 => source.license = "changed"
                case 8 => source.outputKind = "DOC_SECTION"
                case 9 => source.assemblyRole = "tools"
                case _ => source.sourceType = "external_git"
            }
            @Expect(validateCkbReproReviewedKnowledgeMaterialSourceBinding(material, source).diagnostic,
                "reviewed_knowledge_material_source_mismatch")
        }
        let lock = CkbReproSourceLock(); lock.entries.add(ckbReproReviewedKnowledgeMaterialSource(material))
        let items = ArrayList<CkbReproReviewedKnowledgeMaterial>(); items.add(material)
        @Expect(validateCkbReproReviewedKnowledgeMaterialCoverage(lock, items).ok, true)
        @Expect(validateCkbReproReviewedKnowledgeMaterialCoverage(lock,
            ArrayList<CkbReproReviewedKnowledgeMaterial>()).ok, false)
        items.add(material)
        @Expect(validateCkbReproReviewedKnowledgeMaterialCoverage(lock, items).ok, false)
    }

    // KM-07
    @TestCase
    public func loaderRequiresMaterialCoverage(): Unit {
        let root = kmMaterialRoot("loader")
        try {
            let publicRoot = root.join("public"); let material = kmReviewedMaterial("loader")
            let manifest = kmWritePublicBundle(publicRoot, material)
            let loaded = loadCkbReproPublicBuildInputs(publicRoot.toString(), manifest, CkbReproFilesystemBundleReadBackend())
            @Expect(loaded.ok, true); @Expect(loaded.diagnostic, "ok")
            @Expect(loaded.reviewedKnowledgeMaterials.size, 1)
            @Expect(loaded.sourceLock.entries.size, 1)
            let extra = ArrayList<CkbReproReviewedKnowledgeMaterial>()
            extra.add(material); extra.add(kmReviewedMaterial("undeclared"))
            let text = renderCkbReproReviewedKnowledgeMaterials(extra)
            File.writeTo(publicRoot.join("knowledge_materials.json"), text.toArray())
            manifest.assets[7].size = text.toArray().size; manifest.assets[7].sha256 = benchmarkGapSha256(text)
            @Expect(loadCkbReproPublicBuildInputs(publicRoot.toString(), manifest,
                CkbReproFilesystemBundleReadBackend()).diagnostic, "reviewed_knowledge_materials_source_coverage_mismatch")
            File.writeTo(publicRoot.join("undeclared.txt"), "synthetic".toArray())
            @Expect(loadCkbReproPublicBuildInputs(publicRoot.toString(), manifest,
                CkbReproFilesystemBundleReadBackend()).diagnostic, "build_inputs_root_contract_invalid")
        } finally { remove(root, recursive: true) }
    }

    // KM-08
    @TestCase
    public func pinnedBackendRejectsMutationBeforeWriting(): Unit {
        let root = kmMaterialRoot("mutation")
        try {
            let material = kmReviewedMaterial("mutation")
            let lock = CkbReproSourceLock(); lock.entries.add(ckbReproReviewedKnowledgeMaterialSource(material))
            let items = ArrayList<CkbReproReviewedKnowledgeMaterial>(); items.add(material)
            let manifest = buildCkbSourceMaterialsManifest(lock)
            let command = KmNoCommand(); let cache = root.join("cache")
            let backend = CkbPinnedSourceMaterialBackend(lock, cache.toString(), command: command,
                reviewedKnowledgeMaterials: items)
            material.record.content += " changed"
            @Expect(backend.generate(manifest.entries[0]).ok, false)
            @Expect(exists(cache), false); @Expect(command.calls, 0)
        } finally { remove(root, recursive: true) }
    }

    // KM-09
    @TestCase
    public func nativeAssemblerConsumesRawOnlyAndMixedMaterial(): Unit {
        for (mixed in [false, true]) {
            let root = kmMaterialRoot(if (mixed) { "mixed" } else { "raw-only" })
            let materializer = CkbFilesystemOwnedSourceMaterializer(root.join("owned").toString())
            var owned = CkbReproOwnedSourceMaterials()
            try {
                let material = kmReviewedMaterial("assembly")
                let lock = CkbReproSourceLock(); lock.entries.add(ckbReproReviewedKnowledgeMaterialSource(material))
                if (mixed) { lock.entries.add(kmGeneratedDocSource()) }
                let items = ArrayList<CkbReproReviewedKnowledgeMaterial>(); items.add(material)
                let sourceManifest = buildCkbSourceMaterialsManifest(lock)
                let command = KmNoCommand()
                let backend = CkbPinnedSourceMaterialBackend(lock, root.join("cache").toString(), command: command,
                    reviewedKnowledgeMaterials: items)
                @Expect(generateAndValidateCkbSourceMaterials(sourceManifest, backend).ok, true)
                owned = materializer.materialize(lock, sourceManifest, backend)
                @Expect(owned.ok, true)
                let assembled = CkbFirstInitReproSourceAssembler().assemble(owned, lock)
                @Expect(assembled.ok, true); @Expect(assembled.raw.size, 1)
                if (assembled.raw.size == 1) {
                    @Expect(canonicalCkbPortableRawRecord(assembled.raw[0]), canonicalCkbPortableRawRecord(material.record))
                }
                @Expect(if (mixed) { assembled.typed.size > 0 } else { assembled.typed.size == 0 }, true)
                let portable = CkbReproActualSourceRecords()
                for (raw in assembled.raw) {
                    let normalized = normalizeCkbRawRecordPortablePaths(raw, CkbPortablePathContext())
                    @Expect(normalized.ok, true); portable.raw.add(normalized.record)
                }
                for (typed in assembled.typed) {
                    let normalized = normalizeCkbTypedRecordPortablePaths(typed, CkbPortablePathContext())
                    @Expect(normalized.ok, true); portable.typed.add(normalized.record)
                }
                portable.ok = true
                let inventory = inventoryCkbCurrentKnowledgeSources(portable.typed, portable.raw, lock)
                let selection = buildCkbKnowledgeSelectionManifest(inventory)
                @Expect(validateCkbReproActualRecordCoverage(portable, lock, inventory, selection,
                    CkbPortablePathContext()).ok, true)
                @Expect(command.calls, 0)
            } finally {
                if (owned.ok) { @Expect(materializer.cleanup(owned), true) }
                remove(root, recursive: true)
            }
        }
    }

    // KM-11: declared bundle size is checked without allocating a64MiB test payload.
    @TestCase
    public func manifestAndCapsuleByteBoundsStayExplicit(): Unit {
        let manifest = kmMaterialManifest(true)
        manifest.assets[7].size = 64 * 1024 * 1024
        @Expect(validateCkbReproBuildInputManifest(manifest).ok, true)
        manifest.assets[7].size += 1
        @Expect(validateCkbReproBuildInputManifest(manifest).diagnostic, "reviewed_knowledge_materials_size_invalid")
        let material = kmReviewedMaterial("oversized")
        material.record.content = "a"
        for (_ in 0..17) { material.record.content += material.record.content }
        @Expect(validateCkbReproReviewedKnowledgeMaterial(material).diagnostic, "reviewed_knowledge_material_size_invalid")
        let v2 = kmMaterialManifest(true); v2.candidateVersion = "\u{4ed3}\u{9889} \u{1f680} \"quote\""
        let rendered = renderCkbReproBuildInputManifest(v2)
        @Expect(parseCkbReproBuildInputManifest(rendered.toArray())[0].ok, true)
        @Expect(ckbReproPublicBuildInputRoles().size, 7)
    }

}

private func kmMaterialManifest(reviewed: Bool): CkbReproBuildInputManifest {
    let manifest = CkbReproBuildInputManifest()
    manifest.schemaVersion = if (reviewed) { "ckb-repro-build-inputs-v2" } else { "ckb-repro-build-inputs-v1" }
    manifest.candidateVersion = "reviewed-materials-v1"; manifest.targetVersion = "1.0.0"
    manifest.expectedRawCount = 1
    for (role in ["build_contract", "source_lock", "source_materials", "knowledge_inventory",
        "knowledge_selection", "portable_policy", "api_routes", "knowledge_materials"]) {
        if (role == "knowledge_materials" && !reviewed) { continue }
        let asset = CkbReproBuildInputAsset()
        asset.role = role; asset.relativePath = role + ".json"
        asset.size = 0; asset.sha256 = benchmarkGapSha256("")
        manifest.assets.add(asset)
    }
    manifest
}

private class KmNoCommand <: CkbPinnedSourceCommandExecutor {
    public var calls: Int64 = 0
    public func run(command: String, args: Array<String>, workRoot: String): (Int64, String, String) {
        this.calls += 1; (1, "unexpected_test_command", "")
    }
}

private func kmMaterialRoot(name: String): Path {
    let root = Path("target/km-reviewed-" + name)
    if (exists(root)) { remove(root, recursive: true) }
    Directory.create(root, recursive: true)
    Path(canonicalize(root).toString())
}

private func kmReviewedMaterial(id: String, longText!: Bool = false): CkbReproReviewedKnowledgeMaterial {
    let record = RawRecord()
    record.sourceId = "knowledge-atom-synthetic-" + id
    record.title = "Atomic \u{4ed3}\u{9889} \u{1f680} " + id
    record.content = "Knowledge: synthetic reviewed fact.\nExample: \"quote\" \\slash \u{4ed3}\u{9889} \u{1f680}"
    if (longText) {
        record.content += "\u{0000}\u{0001}\u{0002}\u{0003}\u{0004}\u{0005}\u{0006}\u{0007}\u{0008}\u{0009}\u{000a}\u{000b}\u{000c}\u{000d}\u{000e}\u{000f}\u{0010}\u{0011}\u{0012}\u{0013}\u{0014}\u{0015}\u{0016}\u{0017}\u{0018}\u{0019}\u{001a}\u{001b}\u{001c}\u{001d}\u{001e}\u{001f}"
        for (_ in 0..1100) { record.content += "\u{4ed3}\u{9889} \u{1f680}" }
    }
    record.contentHash = "h-origin-" + id
    let m = record.metadata
    m.sourceId = record.sourceId; m.sourceType = SourceTypes.DERIVED
    m.sourceUrl = "https://example.test/reviewed"; m.repo = "synthetic"
    m.path = "knowledge-atom/KC-01/" + id; m.symbol = "KI-04:synthetic"
    m.commit = "commit"; m.docVersion = "docs-v1"; m.targetVersion = "1.0.0"
    m.sourceSet = CangjieSourceSets.KNOWLEDGE_ATOMS; m.versionResolutionId = "resolution"
    m.crawlAt = "crawl"; m.indexedAt = "index"; m.knowledgeVersion = "origin-active"
    m.candidateVersion = "origin-candidate"; m.contentSize = record.content.toArray().size
    m.trustLevel = TrustLevels.OFFICIAL; m.reviewState = ReviewStates.REVIEWED
    m.license = "MIT \u{4ed3}\u{9889} \u{1f680}\n\"quote\""; m.repoVisibility = "public"
    m.derivedFrom = ["source\"\\\n", "\u{4ed3}\u{9889} \u{1f680}", "source\"\\\n"]
    makeCkbReproReviewedKnowledgeMaterial(record, benchmarkGapSha256("candidate-" + id),
        benchmarkGapSha256("frozen"), "humaneval_164_derived")
}

private func kmGeneratedDocSource(): CkbReproSourceLockEntry {
    let source = CkbReproSourceLockEntry()
    source.sourceId = "generated/mixed-guide"; source.sourceType = "generated"
    source.generatorId = "ckb-hash-manifest-v1"; source.generatorVersion = "1"
    source.generatorSourceHash = benchmarkGapSha256("ckb-hash-manifest-v1|1|sorted-input-hashes")
    let input = benchmarkGapSha256("synthetic"); source.inputHashes.add(input)
    source.outputHash = benchmarkGapSha256("# CKB pinned input hashes\n" + input + "\n")
    source.outputPath = "mixed-guide.md"; source.license = "MIT"
    source.assemblyRole = "community_docs"; source.outputKind = CangjieTypedRecordKinds.DOC_SECTION
    source
}

private func kmWritePublicBundle(root: Path, material: CkbReproReviewedKnowledgeMaterial): CkbReproBuildInputManifest {
    Directory.create(root, recursive: false)
    let lock = CkbReproSourceLock(); lock.entries.add(ckbReproReviewedKnowledgeMaterialSource(material))
    let items = ArrayList<CkbReproReviewedKnowledgeMaterial>(); items.add(material)
    let raw = normalizeCkbRawRecordPortablePaths(material.record, CkbPortablePathContext()).record
    let raws = ArrayList<RawRecord>(); raws.add(raw)
    let inventory = inventoryCkbCurrentKnowledgeSources(ArrayList<CangjieTypedRecord>(), raws, lock)
    let selection = buildCkbKnowledgeSelectionManifest(inventory)
    let policy = try { String.fromUtf8(File.readFrom(Path("../reproducibility/manifests/portable-path-policy.json"))) }
        catch (_: Exception) { throw Exception("test_policy_encoding_invalid") }
    let payloads = ["", renderCkbReproSourceLock(lock),
        renderCkbSourceMaterialsManifest(buildCkbSourceMaterialsManifest(lock)),
        renderCkbReproKnowledgeInventoryRow(inventory[0]) + "\n",
        renderCkbReproKnowledgeSelectionRow(selection[0]) + "\n", policy,
        renderCkbReproApiRoutes(ArrayList<String>()), renderCkbReproReviewedKnowledgeMaterials(items)]
    let manifest = kmMaterialManifest(true)
    for (index in 0..manifest.assets.size) {
        manifest.assets[index].size = payloads[index].toArray().size
        manifest.assets[index].sha256 = benchmarkGapSha256(payloads[index])
    }
    let contract = CkbReproBuildContract()
    contract.schemaVersion = "ckb-repro-build-contract-v1"; contract.candidateVersion = manifest.candidateVersion
    contract.targetVersion = manifest.targetVersion; contract.expectedRawCount = 1
    contract.sourceLockHash = manifest.assets[1].sha256; contract.sourceMaterialsHash = manifest.assets[2].sha256
    contract.knowledgeInventoryHash = manifest.assets[3].sha256; contract.knowledgeSelectionHash = manifest.assets[4].sha256
    contract.portablePolicyHash = manifest.assets[5].sha256; contract.apiRoutesHash = manifest.assets[6].sha256
    contract.assemblerIdentityHash = ckbFirstInitReproAssemblerIdentityHash()
    contract.privateAuthorityIdentityHash = benchmarkGapSha256("synthetic-private-authority")
    payloads[0] = renderCkbReproBuildContract(contract)
    manifest.assets[0].size = payloads[0].toArray().size; manifest.assets[0].sha256 = benchmarkGapSha256(payloads[0])
    for (index in 0..manifest.assets.size) {
        File.writeTo(root.join(manifest.assets[index].relativePath), payloads[index].toArray())
    }
    manifest
}
