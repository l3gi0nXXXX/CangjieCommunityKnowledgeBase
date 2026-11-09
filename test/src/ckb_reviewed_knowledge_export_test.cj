package cangjie_community_knowledge_base_test

import std.collection.*
import std.fs.*
import std.sort.*
import std.unittest.*
import std.unittest.testmacro.*
import stdx.encoding.json.*

@Test
public class CkbReviewedKnowledgeExportTest {
    // KME-01: the generic command must have its own complete authority inputs.
    @TestCase
    public func reviewedCommandAcceptsCompleteOriginArguments(): Unit {
        let options = parseCkbPublicBuildInputExportOptions(kmeArguments())
        @Expect(options.diagnostic, "ok")
        @Expect(options.candidateVersion, "仓颉🙂")
        @Expect(options.reviewedKnowledge, true)
        @Expect(options.selectedAtomsPath, "/selected")
        @Expect(options.studentContextRoot, "/context")
    }

    @TestCase
    public func originArgumentsCannotBeOmittedDuplicatedOrUsedByLegacyCommand(): Unit {
        for (flag in ["--allowed-root", "--student-context-root", "--frozen-candidate-manifest",
            "--selected-atoms", "--selection-proof", "--atom-test-summary"]) {
            let missing = ArrayList<String>(); let args = kmeArguments(); var i: Int64 = 0
            while (i < args.size) {
                if (args[i] == flag) { i += 2 } else { missing.add(args[i]); i += 1 }
            }
            @Expect(parseCkbPublicBuildInputExportOptions(missing.toArray()).diagnostic,
                "required_argument_missing:${flag}")
            let duplicate = ArrayList<String>(args); duplicate.add(flag); duplicate.add("/other")
            @Expect(parseCkbPublicBuildInputExportOptions(duplicate.toArray()).diagnostic, "duplicate_argument:${flag}")
        }
        let legacy = kmeArguments(); legacy[0] = "ckb-c125-public-build-input-export"
        @Expect(parseCkbPublicBuildInputExportOptions(legacy).diagnostic, "unknown_argument:--allowed-root")
        let unknown = ArrayList<String>(kmeArguments()); unknown.add("--unknown"); unknown.add("value")
        @Expect(parseCkbPublicBuildInputExportOptions(unknown.toArray()).diagnostic, "unknown_argument:--unknown")
    }

    // KME-02: managed versions are the only reconciled metadata fields.
    @TestCase
    public func originComparisonPreservesBothInputsAndCompleteUnicodeRecord(): Unit {
        let actual = kmeMaterial().record
        for (_ in 0..1200) { actual.content += "中文🙂\\\"\n" }
        let expected = kmeCopyRecord(actual)
        expected.metadata.knowledgeVersion = ""; expected.metadata.candidateVersion = ""
        let beforeActual = canonicalCkbPortableRawRecord(actual)
        let beforeExpected = canonicalCkbPortableRawRecord(expected)
        @Expect(validateCkbReviewedKnowledgeOriginRecord(actual, expected), "ok")
        @Expect(canonicalCkbPortableRawRecord(actual), beforeActual)
        @Expect(canonicalCkbPortableRawRecord(expected), beforeExpected)
    }

    @TestCase
    public func originComparisonRejectsSemanticAndReviewChanges(): Unit {
        for (field in ["title", "content", "sourceId", "symbol", "sourceUrl", "license", "derivedFrom"]) {
            let actual = kmeMaterial().record; let expected = kmeCopyRecord(actual)
            if (field == "title") { actual.title += " changed" }
            else if (field == "content") { actual.content += " changed" }
            else if (field == "sourceId") { actual.sourceId += "-changed" }
            else if (field == "symbol") { actual.metadata.symbol += "-changed" }
            else if (field == "sourceUrl") { actual.metadata.sourceUrl += "/changed" }
            else if (field == "license") { actual.metadata.license = "MIT" }
            else { actual.metadata.derivedFrom = ["changed"] }
            @Expect(validateCkbReviewedKnowledgeOriginRecord(actual, expected), "reviewed_knowledge_origin_record_mismatch")
        }
        let actual = kmeMaterial().record; let expected = kmeCopyRecord(actual)
        actual.requiresReview = true
        @Expect(validateCkbReviewedKnowledgeOriginRecord(actual, expected), "reviewed_knowledge_origin_record_invalid")
        actual.requiresReview = false; actual.metadata.reviewState = ReviewStates.CANDIDATE
        @Expect(validateCkbReviewedKnowledgeOriginRecord(actual, expected), "reviewed_knowledge_origin_record_invalid")
        actual.metadata.reviewState = ReviewStates.REVIEWED; actual.metadata.path = "/Users/private/fixture"
        @Expect(validateCkbReviewedKnowledgeOriginRecord(actual, expected), "reviewed_knowledge_origin_record_invalid")
    }

    // KME-06: the published unit contains both manifest and complete assets.
    @TestCase
    public func completeEnvelopePublishesAndLoadsWithExactHashes(): Unit {
        let root = kmeRoot("publish")
        try {
            let fixture = kmePayloads(); let output = root.join("artifact")
            let manifestPath = output.join("public-build-input-manifest.json")
            let result = publishCkbReviewedBuildInputEnvelope(output.toString(), manifestPath.toString(), fixture[0], fixture[1])
            @Expect(result.ok, true); @Expect(result.expectedRawCount, 1)
            @Expect(exists(root.join("artifact.tmp")), false)
            let parsed = parseCkbReproBuildInputManifest(File.readFrom(manifestPath))
            @Expect(parsed[0].ok, true)
            let loaded = loadCkbReproPublicBuildInputs(output.join("public-build-inputs").toString(), parsed[1],
                CkbReproFilesystemBundleReadBackend())
            @Expect(loaded.ok, true); @Expect(loaded.reviewedKnowledgeMaterials.size, 1)
            @Expect(result.manifestHash, ckbReproBundleHash(File.readFrom(manifestPath)))
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func existingDestinationAndStageMarkersRemainUntouched(): Unit {
        for (suffix in ["", ".tmp"]) {
            let root = kmeRoot("existing" + if (suffix == "") { "output" } else { "stage" })
            try {
                let output = root.join("artifact"); let occupied = Path(output.toString() + suffix)
                Directory.create(occupied); File.writeTo(occupied.join("marker"), "keep中文🙂".toArray())
                let fixture = kmePayloads()
                let result = publishCkbReviewedBuildInputEnvelope(output.toString(), output.join("public-build-input-manifest.json").toString(), fixture[0], fixture[1])
                @Expect(result.ok, false)
                @Expect(File.readFrom(occupied.join("marker")), "keep中文🙂".toArray())
                @Expect(Directory.readFrom(occupied).size, 1)
            } finally { remove(root, recursive: true) }
        }
    }

    @TestCase
    public func invalidPayloadAndCanonicalContractLeaveNoPublication(): Unit {
        for (mismatch in [true, false]) {
            let root = kmeRoot(if (mismatch) { "hash" } else { "json" })
            try {
                let fixture = kmePayloads(); let output = root.join("artifact")
                let old = fixture[1][7]; let changed = "{malformed 中文🙂"
                fixture[1][7] = (old[0], old[1], changed)
                if (!mismatch) {
                    fixture[0].assets[7].sha256 = benchmarkGapSha256(changed)
                    fixture[0].assets[7].size = changed.toArray().size
                }
                let result = publishCkbReviewedBuildInputEnvelope(output.toString(), output.join("public-build-input-manifest.json").toString(), fixture[0], fixture[1])
                @Expect(result.ok, false)
                @Expect(result.diagnostic, if (mismatch) { "public_build_input_export_payload_invalid" } else { "malformed_json" })
                @Expect(exists(output), false); @Expect(exists(root.join("artifact.tmp")), false)
            } finally { remove(root, recursive: true) }
        }
    }

    @TestCase
    public func collisionDuringValidationKeepsTheOtherPublishersFiles(): Unit {
        let root = kmeRoot("collision")
        try {
            let fixture = kmePayloads(); let output = root.join("artifact")
            let reader = KmeCommitRaceReader(output.toString(), false)
            let result = publishCkbReviewedBuildInputEnvelope(output.toString(), output.join("public-build-input-manifest.json").toString(), fixture[0], fixture[1], reader: reader)
            @Expect(reader.injected, true); @Expect(result.ok, false)
            @Expect(File.readFrom(output.join("marker")), "other-owner中文🙂".toArray())
            @Expect(Directory.readFrom(output).size, 1); @Expect(exists(root.join("artifact.tmp")), false)
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func replacedStageIsNeverDeletedByFailureCleanup(): Unit {
        let root = kmeRoot("replacement")
        try {
            let fixture = kmePayloads(); let output = root.join("artifact")
            let reader = KmeCommitRaceReader(output.toString(), true)
            let result = publishCkbReviewedBuildInputEnvelope(output.toString(), output.join("public-build-input-manifest.json").toString(), fixture[0], fixture[1], reader: reader)
            @Expect(reader.injected, true); @Expect(result.ok, false)
            @Expect(result.diagnostic.contains("cleanup_failed"), true)
            @Expect(File.readFrom(root.join("artifact.tmp/marker")), "other-owner中文🙂".toArray())
            @Expect(exists(output), false)
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func humanOutputIsReadableAndExplicitJsonEscapesUnicodeAndControls(): Unit {
        let result = CkbPublicBuildInputExportResult(); result.ok = true
        result.candidateVersion = "仓颉🙂 \"quoted\"\nversion"; result.expectedRawCount = 1
        result.manifestHash = benchmarkGapSha256("manifest"); result.diagnostic = "ok"
        let human = renderCkbPublicBuildInputExportOutput(result, false)
        @Expect(human.startsWith("CKB public build inputs exported."), true)
        @Expect(human.contains("\"ok\""), false); @Expect(human.contains("\"result\""), false)
        let machine = JsonValue.fromStr(renderCkbPublicBuildInputExportOutput(result, true)).asObject()
        @Expect(machine.get("candidateVersion").getOrThrow().asString().getValue(), result.candidateVersion)
        result.ok = false; result.diagnostic = "诊断🙂 Authorization: Bearer fixture-secret "
        for (_ in 0..200) { result.diagnostic += "中文🙂" }
        let error = renderCkbPublicBuildInputExportOutput(result, false)
        @Expect(error.contains("fixture-secret"), false); @Expect(error.contains("诊断🙂"), true)
        @Expect(error.toArray().size < 800, true)
        @Expect(JsonValue.fromStr(renderCkbPublicBuildInputExportOutput(result, true)).asObject().size(), 5)
    }

    // KME-04: no production authority verifier is replaced by a trusted fake.
    @TestCase
    public func nativeOriginBindsFrozenSourceContextProofAndSdkEvidence(): Unit {
        for (mode in ["valid", "proof", "sdk", "context", "manifest", "pointer", "binary"]) {
            let fixture = kmeOriginAuthorityFixture(mode)
            try {
                let options = fixture.options
                if (mode == "proof") {
                    let disk = try { String.fromUtf8(File.readFrom(Path(options.selectionProofPath))) }
                        catch (_: Exception) { throw Exception("fixture_encoding_invalid") }
                    File.writeTo(Path(options.selectionProofPath), disk.replace("\"selected\":1", "\"selected\":2").toArray())
                } else if (mode == "sdk") {
                    let disk = try { String.fromUtf8(File.readFrom(Path(options.atomTestSummaryPath))) }
                        catch (_: Exception) { throw Exception("fixture_encoding_invalid") }
                    File.writeTo(Path(options.atomTestSummaryPath), disk.replace("\"failed\":0", "\"failed\":1").toArray())
                } else if (mode == "context") {
                    File.writeTo(Path(options.studentContextRoot).join("knowledge-reference.json"), [UInt8(0xff), UInt8(0xfe)])
                } else if (mode == "manifest") {
                    let disk = try { String.fromUtf8(File.readFrom(Path(options.frozenManifestPath))) }
                        catch (_: Exception) { throw Exception("fixture_encoding_invalid") }
                    File.writeTo(Path(options.frozenManifestPath), disk.replace("\"modelHash\":", "\"extra\":true,\"modelHash\":").toArray())
                } else if (mode == "pointer") {
                    File.writeTo(Path(options.storeRoot).join("metadata/active-snapshot.manifest"),
                        "schema=ckb-active-pointer-v2\ntxId=stale\nactive=stale-version\n".toArray())
                } else if (mode == "binary") {
                    File.writeTo(Path(options.selectedAtomsPath), [UInt8(0xff), UInt8(0xfe)])
                }
                let store = FileKnowledgeStore(options.storeRoot)
                let actual = loadCkbReviewedKnowledgeExportMaterial(options, store, fixture.workRoot.toString())
                if (mode == "valid") {
                    @Expect(actual[0], true)
                    @Expect(canonicalCkbPortableRawRecord(actual[2].record), canonicalCkbPortableRawRecord(store.loadActiveSnapshot().rawRecords[0]))
                    @Expect(validateCkbReproReviewedKnowledgeMaterial(actual[2]).ok, true)
                } else {
                    @Expect(actual[0], false)
                    let expected = if (mode == "proof") { "selected_atoms_proof_invalid" }
                        else if (mode == "sdk") { "atom_test_summary_invalid" }
                        else if (mode == "context") { "reviewed_knowledge_origin_context_invalid" }
                        else if (mode == "binary") { "invalid_response_encoding" }
                        else { "reviewed_knowledge_origin_reference_invalid" }
                    @Expect(actual[1], expected)
                    @Expect(exists(fixture.workRoot.join("origin-reference.json")), false)
                }
            } finally {
                remove(fixture.baseRoot, recursive: true); remove(fixture.sourceRoot, recursive: true)
            }
        }
    }

    @TestCase
    public func exporterRejectsDuplicateSourceVersionAndInputPathOverlapBeforeAcquisition(): Unit {
        let fixture = kmeOriginAuthorityFixture("export-guards")
        try {
            let options = fixture.options; let store = FileKnowledgeStore(options.storeRoot)
            let origin = loadCkbReviewedKnowledgeExportMaterial(options, store, fixture.workRoot.toString())
            @Expect(origin[0], true)
            let payloads = kmePayloads(material: origin[2]); let base = fixture.baseRoot.join("public-inputs")
            Directory.create(base)
            for (payload in payloads[1]) { File.writeTo(base.join(payload[1]), payload[2].toArray()) }
            let manifest = fixture.baseRoot.join("base-manifest.json")
            File.writeTo(manifest, renderCkbReproBuildInputManifest(payloads[0]).toArray())
            let authority = fixture.baseRoot.join("private-authority"); Directory.create(authority)
            for (name in ["build-authority.json", "local-roots.json", "path-context.json", "eval-support.json", "leakage.json"]) {
                File.writeTo(authority.join(name), "{}".toArray())
            }
            options.baseRoot = base.toString(); options.baseManifest = manifest.toString()
            options.privateAuthorityRoot = authority.toString(); options.outputRoot = fixture.baseRoot.join("export").toString()
            options.manifestOutput = Path(options.outputRoot).join("public-build-input-manifest.json").toString()
            options.buildTemporaryRoot = fixture.baseRoot.join("p4-work").toString()
            options.buildOutputRoot = fixture.baseRoot.join("p4-output").toString()
            options.candidateVersion = "new-candidate"
            let before = File.readFrom(Path(options.frozenManifestPath))
            @Expect(exportCkbReviewedKnowledgeBuildInputs(options).diagnostic, "reviewed_knowledge_source_already_declared")
            @Expect(exists(Path(options.outputRoot + ".work")), false)
            options.candidateVersion = payloads[0].candidateVersion
            @Expect(exportCkbReviewedKnowledgeBuildInputs(options).diagnostic, "reviewed_knowledge_new_candidate_version_required")
            options.candidateVersion = "new-candidate"
            options.buildTemporaryRoot = Path(options.storeRoot).join("forbidden-work").toString()
            @Expect(exportCkbReviewedKnowledgeBuildInputs(options).diagnostic, "public_build_input_export_path_invalid")
            @Expect(exists(Path(options.buildTemporaryRoot)), false)
            for (suffix in ["", ".tmp", ".work", ".inventory-source-cache", ".inventory-owned-sources"]) {
                @Expect(exists(Path(options.outputRoot + suffix)), false)
            }
            @Expect(File.readFrom(Path(options.frozenManifestPath)), before)
            @Expect(ckbFrozenCandidateManifestDiagnostic(store, try { String.fromUtf8(before) }
                catch (_: Exception) { throw Exception("fixture_encoding_invalid") }), "ok")
        } finally { remove(fixture.baseRoot, recursive: true); remove(fixture.sourceRoot, recursive: true) }
    }

    // KMEC-01: invoke the production staging command with native authority.
    @TestCase
    public func productionCompositionStagesReviewedEightAssetBundle(): Unit {
        let fixture = kmeConsumerFixture("composition")
        try {
            let staged = runCkbReproCompositionStageCli(fixture.stageArgs)
            @Expect(staged.ok, true)
            @Expect(staged.diagnostic, "ok")
            if (staged.ok) {
                let stagedRoot = fixture.root.join("stage/public-build-inputs")
                @Expect(Directory.readFrom(stagedRoot).size, 8)
                for (asset in fixture.manifest.assets) {
                    @Expect(File.readFrom(stagedRoot.join(asset.relativePath)),
                        File.readFrom(fixture.publicRoot.join(asset.relativePath)))
                }
                @Expect(loadCkbReproPublicBuildInputs(stagedRoot.toString(), fixture.manifest,
                    CkbReproFilesystemBundleReadBackend()).ok, true)
            }
        } finally { remove(fixture.root, recursive: true) }
    }

    // KMEC-04: the actual P8-created backend must consume the captured capsule.
    @TestCase
    public func productionP8FactoryReconstructsReviewedMaterialWithoutServices(): Unit {
        let fixture = kmeConsumerFixture("p8")
        try {
            let stages = kmeP8Stages(fixture)
            let lock = parseCkbReproSourceLock(File.readFrom(fixture.publicRoot.join("source-lock.json")))
            @Expect(lock[0].ok, true)
            @Expect(stages.ok, true); @Expect(stages.diagnostic, "ok")
            if (stages.ok) {
                let backend = stages.rebuild.materialBackend.getOrThrow()
                let materials = buildCkbSourceMaterialsManifest(lock[1])
                let generated = generateAndValidateCkbSourceMaterials(materials, backend)
                @Expect(generated.ok, true)
                if (generated.ok) {
                    let materializer = CkbFilesystemOwnedSourceMaterializer(fixture.root.join("p8-owned").toString())
                    let owned = materializer.materialize(lock[1], materials, backend)
                    @Expect(owned.ok, true)
                    try {
                        let assembled = CkbFirstInitReproSourceAssembler().assemble(owned, lock[1])
                        @Expect(assembled.ok, true); @Expect(assembled.raw.size, 1)
                        if (assembled.raw.size == 1) {
                            @Expect(canonicalCkbPortableRawRecord(assembled.raw[0]), canonicalCkbPortableRawRecord(kmeMaterial().record))
                        }
                    } finally { if (owned.ok) { @Expect(materializer.cleanup(owned), true) } }
                }
            }
        } finally { remove(fixture.root, recursive: true) }
    }

    @TestCase
    public func productionCompositionPreservesLegacySevenAssetContract(): Unit {
        let fixture = kmeConsumerFixture("legacy", reviewed: false)
        try {
            let staged = runCkbReproCompositionStageCli(fixture.stageArgs)
            @Expect(staged.ok, true); @Expect(staged.diagnostic, "ok")
            if (staged.ok) {
                let published = fixture.root.join("stage/public-build-inputs")
                @Expect(Directory.readFrom(published).size, 7)
                @Expect(exists(published.join("knowledge-materials.json")), false)
                for (asset in fixture.manifest.assets) {
                    @Expect(File.readFrom(published.join(asset.relativePath)),
                        File.readFrom(fixture.publicRoot.join(asset.relativePath)))
                }
            }
        } finally { remove(fixture.root, recursive: true) }
    }

    @TestCase
    public func productionCompositionRejectsMissingExtraMalformedAndBinaryMaterials(): Unit {
        for (mode in ["missing", "extra", "malformed", "binary"]) {
            let fixture = kmeConsumerFixture("invalid-" + mode)
            try {
                let path = fixture.publicRoot.join("knowledge-materials.json")
                if (mode == "missing") { remove(path) }
                else if (mode == "extra") { File.writeTo(fixture.publicRoot.join("marker"), "keep中文🙂".toArray()) }
                else {
                    let bytes = if (mode == "binary") { [UInt8(0xff), UInt8(0xfe)] } else { "{malformed 中文🙂".toArray() }
                    File.writeTo(path, bytes); fixture.manifest.assets[7].size = bytes.size
                    fixture.manifest.assets[7].sha256 = ckbReproBundleHash(bytes)
                    File.writeTo(fixture.root.join("public-manifest.json"), renderCkbReproBuildInputManifest(fixture.manifest).toArray())
                }
                let sourceLock = File.readFrom(fixture.publicRoot.join("source-lock.json"))
                let staged = runCkbReproCompositionStageCli(fixture.stageArgs)
                @Expect(staged.ok, false)
                let expected = if (mode == "binary") { "invalid_response_encoding" }
                    else if (mode == "malformed") { "malformed_json" } else { "composition_stage_public_inputs_invalid" }
                @Expect(staged.diagnostic, expected)
                @Expect(exists(fixture.root.join("stage")), false)
                @Expect(File.readFrom(fixture.publicRoot.join("source-lock.json")), sourceLock)
                if (mode == "extra") { @Expect(File.readFrom(fixture.publicRoot.join("marker")), "keep中文🙂".toArray()) }
            } finally { remove(fixture.root, recursive: true) }
        }
    }

    @TestCase
    public func productionP8FactoryRejectsMaterialAndSourceProofDriftBeforeBackendCreation(): Unit {
        for (mode in ["missing", "binary", "proof"]) {
            let fixture = kmeConsumerFixture("p8-invalid-" + mode)
            try {
                if (mode == "missing") { remove(fixture.publicRoot.join("knowledge-materials.json")) }
                else if (mode == "binary") {
                    let bytes = [UInt8(0xff), UInt8(0xfe)]
                    File.writeTo(fixture.publicRoot.join("knowledge-materials.json"), bytes)
                    fixture.manifest.assets[7].size = bytes.size; fixture.manifest.assets[7].sha256 = ckbReproBundleHash(bytes)
                }
                let stages = kmeP8Stages(fixture, mismatchedProof: mode == "proof")
                @Expect(stages.ok, false); @Expect(stages.lifecycle.isNone(), true)
                if (mode == "proof") { @Expect(stages.diagnostic, "p8_build_source_identity_mismatch") }
                if (mode == "binary") { @Expect(stages.diagnostic, "invalid_response_encoding") }
                @Expect(exists(fixture.root.join("p8-sources")), false)
            } finally { remove(fixture.root, recursive: true) }
        }
    }
}

@Test public class CkbMultiAtomReviewedExportTest {
    @TestCase public func mp01NativeReviewedContextBindsAllThreeOrigins(): Unit {
        let fixture = kmeOriginAuthorityFixture("multi-three",atomCount:3)
        try {
            let result = loadCkbReviewedKnowledgeExportMaterials(fixture.options,
                FileKnowledgeStore(fixture.options.storeRoot),fixture.workRoot.toString())
            @Expect(result[0],true); @Expect(result[1],"ok"); @Expect(result[2].size,3)
            if (result[0]) {
                let first = result[2][0]
                for (item in result[2]) {
                    @Expect(item.originCandidateHash,first.originCandidateHash)
                    @Expect(item.originFrozenManifestHash,first.originFrozenManifestHash)
                    @Expect(validateCkbReproReviewedKnowledgeMaterial(item).ok,true)
                }
                @Expect(result[2][0].sourceId == result[2][2].sourceId,false)
            }
        } finally { remove(fixture.baseRoot,recursive:true); remove(fixture.sourceRoot,recursive:true) }
    }
    @TestCase public func mp02SingularInterfaceRetainsOneItemAndRejectsMultiple(): Unit {
        for (count in [Int64(1),Int64(3)]) {
            let fixture = kmeOriginAuthorityFixture("multi-singular-${count}",atomCount:count)
            try {
                let result = loadCkbReviewedKnowledgeExportMaterial(fixture.options,
                    FileKnowledgeStore(fixture.options.storeRoot),fixture.workRoot.toString())
                @Expect(result[0],count==1)
                @Expect(result[1],if(count==1){"ok"}else{"selected_atoms_invalid"})
            } finally { remove(fixture.baseRoot,recursive:true); remove(fixture.sourceRoot,recursive:true) }
        }
    }
    @TestCase public func mp03LaterInputTamperPublishesNoOriginReference(): Unit {
        let fixture = kmeOriginAuthorityFixture("multi-tamper",atomCount:3)
        try {
            let path = Path(fixture.options.selectedAtomsPath)
            let text = try { String.fromUtf8(File.readFrom(path)) }
                catch (_: Exception) { throw Exception("fixture_encoding_invalid") }
            let third = parseBenchmarkGapInputsJsonl(text).inputs[2]
            File.writeTo(path,text.replace(third.candidateHash,benchmarkGapSha256("changed-third")).toArray())
            let result = loadCkbReviewedKnowledgeExportMaterials(fixture.options,
                FileKnowledgeStore(fixture.options.storeRoot),fixture.workRoot.toString())
            @Expect(result[0],false); @Expect(result[2].isEmpty(),true)
            @Expect(exists(fixture.workRoot.join("origin-reference.json")),false)
        } finally { remove(fixture.baseRoot,recursive:true); remove(fixture.sourceRoot,recursive:true) }
    }
    @TestCase public func mp04CompleteThreeMaterialEnvelopeLoadsEverySource(): Unit {
        let fixture = kmeOriginAuthorityFixture("multi-envelope",atomCount:3)
        try {
            let origin = loadCkbReviewedKnowledgeExportMaterials(fixture.options,
                FileKnowledgeStore(fixture.options.storeRoot),fixture.workRoot.toString())
            @Expect(origin[0],true)
            if (!origin[0]) { return }
            let payloads = kmePayloads(allMaterials:origin[2])
            let output = fixture.workRoot.join("artifact")
            let result = publishCkbReviewedBuildInputEnvelope(output.toString(),
                output.join("public-build-input-manifest.json").toString(),payloads[0],payloads[1])
            @Expect(result.diagnostic,"ok")
            @Expect(result.ok,true); @Expect(result.expectedRawCount,3)
            if (result.ok) {
                let loaded = loadCkbReproPublicBuildInputs(output.join("public-build-inputs").toString(),
                    payloads[0],CkbReproFilesystemBundleReadBackend())
                @Expect(loaded.ok,true); @Expect(loaded.reviewedKnowledgeMaterials.size,3)
                for (expected in origin[2]) {
                    var matched = false
                    for (actual in loaded.reviewedKnowledgeMaterials) {
                        if (actual.sourceId == expected.sourceId) {
                            matched = true
                            @Expect(renderCkbReproReviewedKnowledgeMaterial(actual),
                                renderCkbReproReviewedKnowledgeMaterial(expected))
                        }
                    }
                    @Expect(matched,true)
                }
            }
        } finally { remove(fixture.baseRoot,recursive:true); remove(fixture.sourceRoot,recursive:true) }
    }
    @TestCase public func mp05DamagedThreeMaterialEnvelopeLeavesNoPartialPublication(): Unit {
        let fixture = kmeOriginAuthorityFixture("multi-binary-envelope",atomCount:3)
        try {
            let origin = loadCkbReviewedKnowledgeExportMaterials(fixture.options,
                FileKnowledgeStore(fixture.options.storeRoot),fixture.workRoot.toString())
            @Expect(origin[0],true)
            if (!origin[0]) { return }
            let payloads = kmePayloads(allMaterials:origin[2])
            let old = payloads[1][7]
            payloads[1][7] = (old[0],old[1],"{malformed 中文🙂")
            let output = fixture.workRoot.join("rejected")
            let result = publishCkbReviewedBuildInputEnvelope(output.toString(),
                output.join("public-build-input-manifest.json").toString(),payloads[0],payloads[1])
            @Expect(result.ok,false); @Expect(exists(output),false)
            @Expect(exists(Path(output.toString()+".tmp")),false)
        } finally { remove(fixture.baseRoot,recursive:true); remove(fixture.sourceRoot,recursive:true) }
    }
}

private func kmeArguments(): Array<String> {
    ["ckb-reviewed-knowledge-public-build-input-export",
        "--base-root", "/base", "--base-manifest", "/base-manifest",
        "--store-root", "/store", "--private-authority-root", "/authority",
        "--build-temporary-root", "/build-work", "--build-output-root", "/build-output",
        "--output-root", "/artifact", "--manifest-output", "/artifact/public-build-input-manifest.json",
        "--candidate-version", "仓颉🙂", "--allowed-root", "/allowed",
        "--student-context-root", "/context", "--frozen-candidate-manifest", "/frozen",
        "--selected-atoms", "/selected", "--selection-proof", "/proof",
        "--atom-test-summary", "/sdk-summary"]
}

private func kmeRoot(name: String): Path {
    let root = Path("target/kme-" + name)
    if (exists(root)) { remove(root, recursive: true) }
    Directory.create(root, recursive: true); canonicalize(root)
}

private func kmeMaterial(): CkbReproReviewedKnowledgeMaterial {
    let raw = RawRecord(); raw.sourceId = "knowledge-atom-synthetic-kme"
    raw.title = "Synthetic knowledge 中文🙂"; raw.content = "Knowledge: public synthetic fact.\nExample: 中文🙂"
    raw.contentHash = "legacy-origin-hash"
    let m = raw.metadata; m.sourceId = raw.sourceId; m.sourceType = SourceTypes.DERIVED
    m.sourceUrl = "https://example.test/reviewed"; m.path = "knowledge-atom/KC-01/kme"
    m.targetVersion = "1.0.0"; m.sourceSet = CangjieSourceSets.KNOWLEDGE_ATOMS
    m.knowledgeVersion = "origin"; m.candidateVersion = "origin-candidate"
    m.trustLevel = TrustLevels.OFFICIAL; m.reviewState = ReviewStates.REVIEWED
    m.contentSize = raw.content.size; m.license = "Apache-2.0"; m.derivedFrom = ["synthetic-source"]
    makeCkbReproReviewedKnowledgeMaterial(raw, benchmarkGapSha256("atom"), benchmarkGapSha256("frozen"), "humaneval_164_derived")
}

private func kmeCopyRecord(raw: RawRecord): RawRecord {
    let copy = RawRecord(); copy.sourceId = raw.sourceId; copy.title = raw.title
    copy.content = raw.content; copy.contentHash = raw.contentHash; copy.requiresReview = raw.requiresReview
    copy.metadata = cangjieCopyKnowledgeMetadata(raw.metadata); copy
}

private func kmePayloads(material!: CkbReproReviewedKnowledgeMaterial = kmeMaterial(),
    allMaterials!: ArrayList<CkbReproReviewedKnowledgeMaterial> = ArrayList<CkbReproReviewedKnowledgeMaterial>(),
    reviewed!: Bool = true, privateAuthorityIdentityHash!: String = benchmarkGapSha256("synthetic-private-authority")):
    (CkbReproBuildInputManifest, Array<(String, String, String)>) {
    let lock = CkbReproSourceLock()
    let items = ArrayList<CkbReproReviewedKnowledgeMaterial>()
    let raws = ArrayList<RawRecord>()
    if (reviewed) {
        if (allMaterials.isEmpty()) { items.add(material) } else { items.add(all: allMaterials) }
        for (item in items) {
            lock.entries.add(ckbReproReviewedKnowledgeMaterialSource(item))
            raws.add(normalizeCkbRawRecordPortablePaths(item.record, CkbPortablePathContext()).record)
        }
    } else {
        let source = ckbC125GeneratedSource(); lock.entries.add(source)
        raws.add(normalizeCkbRawRecordPortablePaths(ckbGenericKnowledgeAtomRecordForSource(source)[2], CkbPortablePathContext()).record)
    }
    let inventory = inventoryCkbCurrentKnowledgeSources(ArrayList<CangjieTypedRecord>(), raws, lock)
    let selection = buildCkbKnowledgeSelectionManifest(inventory)
    let policyInput = parseCkbPortablePathPolicy(File.readFrom(Path("../reproducibility/manifests/portable-path-policy.json")))
    if (!policyInput[0].ok) { throw Exception("fixture_policy_invalid") }
    let policy = renderCkbPortablePathPolicy(policyInput[1])
    let inventoryLines = inventory.toArray().map({row => renderCkbReproKnowledgeInventoryRow(row)})
    let selectionLines = selection.toArray().map({row => renderCkbReproKnowledgeSelectionRow(row)})
    sort(inventoryLines); sort(selectionLines)
    let inventoryText = StringBuilder(); let selectionText = StringBuilder()
    for (line in inventoryLines) { inventoryText.append(line+"\n") }
    for (line in selectionLines) { selectionText.append(line+"\n") }
    let rows = ArrayList<(String, String, String)>([("build_contract", "build-contract.json", ""),
        ("source_lock", "source-lock.json", renderCkbReproSourceLock(lock)),
        ("source_materials", "source-materials.txt", renderCkbSourceMaterialsManifest(buildCkbSourceMaterialsManifest(lock))),
        ("knowledge_inventory", "source-inventory.jsonl", inventoryText.toString()),
        ("knowledge_selection", "knowledge-selection.jsonl", selectionText.toString()),
        ("portable_policy", "portable-path-policy.json", policy),
        ("api_routes", "api-routes.json", renderCkbReproApiRoutes(ArrayList<String>()))])
    if (reviewed) { rows.add(("knowledge_materials", "knowledge-materials.json", renderCkbReproReviewedKnowledgeMaterials(items))) }
    let payloads = rows.toArray()
    let manifest = CkbReproBuildInputManifest()
    manifest.schemaVersion = if (reviewed) { "ckb-repro-build-inputs-v2" } else { "ckb-repro-build-inputs-v1" }
    manifest.candidateVersion = if (reviewed) { "仓颉🙂 \"quoted\"" } else { "仓颉🙂" }
    manifest.targetVersion = if (reviewed) { items[0].record.metadata.targetVersion } else { "1.0.0" }; manifest.expectedRawCount = raws.size
    for (payload in payloads) {
        let asset = CkbReproBuildInputAsset(); asset.role = payload[0]; asset.relativePath = payload[1]
        asset.size = payload[2].toArray().size; asset.sha256 = benchmarkGapSha256(payload[2]); manifest.assets.add(asset)
    }
    let contract = CkbReproBuildContract(); contract.schemaVersion = "ckb-repro-build-contract-v1"
    contract.candidateVersion = manifest.candidateVersion; contract.targetVersion = manifest.targetVersion; contract.expectedRawCount = raws.size
    contract.sourceLockHash = manifest.assets[1].sha256; contract.sourceMaterialsHash = manifest.assets[2].sha256
    contract.knowledgeInventoryHash = manifest.assets[3].sha256; contract.knowledgeSelectionHash = manifest.assets[4].sha256
    contract.portablePolicyHash = manifest.assets[5].sha256; contract.apiRoutesHash = manifest.assets[6].sha256
    contract.assemblerIdentityHash = ckbFirstInitReproAssemblerIdentityHash()
    contract.privateAuthorityIdentityHash = privateAuthorityIdentityHash
    let text = renderCkbReproBuildContract(contract); payloads[0] = (payloads[0][0], payloads[0][1], text)
    manifest.assets[0].size = text.toArray().size; manifest.assets[0].sha256 = benchmarkGapSha256(text)
    (manifest, payloads)
}

private class KmeConsumerFixture {
    public let root: Path
    public let publicRoot: Path
    public let manifest: CkbReproBuildInputManifest
    public let stageArgs: Array<String>
    public let path: CkbReproCliPathContextAsset
    public let evalSupport: CangjieEvalSupportSnapshot
    public let leakage: CangjieBenchmarkLeakageAuthority
    public init(root: Path, publicRoot: Path, manifest: CkbReproBuildInputManifest, stageArgs: Array<String>,
        path: CkbReproCliPathContextAsset, evalSupport: CangjieEvalSupportSnapshot, leakage: CangjieBenchmarkLeakageAuthority) {
        this.root = root; this.publicRoot = publicRoot; this.manifest = manifest; this.stageArgs = stageArgs
        this.path = path; this.evalSupport = evalSupport; this.leakage = leakage
    }
}

private func kmeP8Stages(fixture: KmeConsumerFixture, mismatchedProof!: Bool = false): CkbReproP8ProductionStages {
    let prepared = CkbReproProductionCliComposition(); prepared.loaded.root = fixture.root.toString()
    let shared = CkbReproP8SharedComposition(); shared.path = fixture.path
    let lock = parseCkbReproSourceLock(File.readFrom(fixture.publicRoot.join("source-lock.json")))
    if (!lock[0].ok) { throw Exception("fixture_lock_invalid") }
    shared.buildProof.sourceLockHash = if (mismatchedProof) { benchmarkGapSha256("wrong") }
        else { canonicalCkbReproSourceLockHash(lock[1]) }
    shared.environment.qdrantImageDigest = benchmarkGapSha256("synthetic-image")
    let transport = CkbP8OwnedLocalRuntimeAuthority(); transport.qdrantImageId = shared.environment.qdrantImageDigest
    // Authority data only: neither lifecycle nor network operations are invoked.
    transport.qdrantEndpoint = "http://127.0.0.1:1"; transport.timeoutMillis = 100
    let options = CkbReproVerifyOptions()
    options.workRoot = fixture.root.join("p8-work").toString(); Directory.create(Path(options.workRoot))
    options.runtimeRoot = fixture.root.join("p8-runtime").toString()
    options.sourceRoot = fixture.root.join("p8-sources").toString()
    buildCkbReproP8ProductionStages(prepared, shared, options, transport, fixture.manifest, fixture.evalSupport, fixture.leakage)
}

private func kmeConsumerFixture(name: String, reviewed!: Bool = true): KmeConsumerFixture {
    let root = kmeRoot("consumer-" + name)
    try {
        let dataset = root.join("dataset"); let caseRoot = dataset.join("CJ-HUMANEVAL-000")
        Directory.create(caseRoot.join("starter/src"), recursive: true); Directory.create(caseRoot.join("tests"))
        File.writeTo(caseRoot.join("prompt.md"), "# Synthetic task\nA deliberately synthetic public task with independent fixture words for the authority boundary.\n".toArray())
        File.writeTo(caseRoot.join("metadata.json"), "{\"task\":\"synthetic consumer authority 中文🙂\"}\n".toArray())
        File.writeTo(caseRoot.join("starter/src/eval_support.cj"), "public enum SyntheticValue { Number(Int64) }\n".toArray())
        File.writeTo(caseRoot.join("tests/TestMain.cj"), "public func syntheticVisibleHelper(): Int64 { 123456 }\n".toArray())
        let store = FileKnowledgeStore(root.join("authority").toString())
        let snapshot = buildVersionedEvalSupportSnapshot(dataset.toString(), "synthetic-consumer-v1")
        if (!snapshot.ok || !persistVersionedEvalSupportSnapshot(store, snapshot)) { throw Exception("fixture_authority_invalid") }
        let leakage = ckbLoadBenchmarkLeakageAuthority(store)
        if (!leakage.ok) { throw Exception("fixture_leakage_invalid") }
        let authority = CkbReproPrivateBuildAuthority(); authority.evalSupport = snapshot; authority.leakage = leakage.authority
        authority.leakageHash = ckbReproLeakageAuthorityHash(leakage.authority)
        let payloads = kmePayloads(reviewed: reviewed, privateAuthorityIdentityHash: ckbReproPrivateBuildAuthorityIdentity(authority))
        let publicRoot = root.join("public-build-inputs"); Directory.create(publicRoot)
        for (payload in payloads[1]) { File.writeTo(publicRoot.join(payload[1]), payload[2].toArray()) }
        let manifestPath = root.join("public-manifest.json")
        let manifestBytes = renderCkbReproBuildInputManifest(payloads[0]).toArray()
        if (!parseCkbReproBuildInputManifest(manifestBytes)[0].ok) { throw Exception("fixture_manifest_invalid") }
        File.writeTo(manifestPath, manifestBytes)
        let worktree = root.join("worktree"); let production = root.join("production"); let user = root.join("user")
        for (path in [worktree, production, user]) { Directory.create(path) }
        let roots = CkbPortableLocalRootMap(); roots.schemaVersion = "ckb-portable-local-root-map-v1"
        for ((id, kind, path) in [("production-store", "BUILD_ROOT", production), ("repository", "PROJECT_ROOT", worktree)]) {
            let item = CkbPortableLocalRoot(); item.sourceId = id; item.kind = kind; item.localRoot = path.toString(); roots.roots.add(item)
        }
        let policy = publicRoot.join("portable-path-policy.json"); let routes = publicRoot.join("api-routes.json")
        let context = buildAndRenderCkbReproCliPathContext(File.readFrom(policy), renderCkbReproCliLocalRootMap(roots).toArray(),
            File.readFrom(routes), worktree.toString(), production.toString(), user.toString())
        if (!context[0].ok) { throw Exception("fixture_path_invalid:" + context[0].diagnostic) }
        let parsed = parseCkbReproCliPathContextBytes(File.readFrom(policy), renderCkbReproCliLocalRootMap(roots).toArray(),
            File.readFrom(routes), context[1].toArray())
        if (!parsed[0].ok) { throw Exception("fixture_path_invalid") }
        let args = ArrayList<String>(["ckb-repro-composition-stage", "--prepare-only", "--json",
            "--root", root.join("stage").toString(), "--mode", "p4-build", "--authority-store", store.rootPath(),
            "--public-input-root", publicRoot.toString(), "--worktree-root", worktree.toString(),
            "--production-store-root", production.toString(), "--user-config-root", user.toString(),
            "--temporary-root", root.join("build-temporary").toString(), "--output-root", root.join("build-output").toString(),
            "--environment-plan", canonicalize(Path("../reproducibility/manifests/environment-lock.json")).toString(),
            "--input", "public_build_input_manifest=${manifestPath}", "--input", "path_policy=${policy}",
            "--input", "api_routes=${routes}", "--input", "runtime_config=" + canonicalize(Path("../assets/repro-runtime-config.json")).toString()])
        for (item in roots.roots) { args.add("--local-root"); args.add("${item.sourceId}|${item.kind}|${item.localRoot}") }
        KmeConsumerFixture(root, publicRoot, payloads[0], args.toArray(), parsed[1], snapshot, leakage.authority)
    } catch (error: Exception) { remove(root, recursive: true); throw error }
}

private class KmeCommitRaceReader <: CkbReproBundleReadBackend {
    private let native = CkbReproFilesystemBundleReadBackend()
    private let output: String
    private let replaceStage: Bool
    private var identityCalls: Int64 = 0
    public var injected: Bool = false
    public init(output: String, replaceStage: Bool) { this.output = output; this.replaceStage = replaceStage }
    public func rootExists(root: String): Bool { this.native.rootExists(root) }
    public func rootIdentity(root: String): String {
        this.identityCalls += 1
        if (this.identityCalls == 2) {
            let destination = if (this.replaceStage) { this.output + ".tmp" } else { this.output }
            if (this.replaceStage) { rename(destination, to: destination + ".held", overwrite: false) }
            Directory.create(Path(destination)); File.writeTo(Path(destination).join("marker"), "other-owner中文🙂".toArray())
            this.injected = true
        }
        this.native.rootIdentity(root)
    }
    public func list(root: String): ArrayList<CkbReproBundleReadEntry> { this.native.list(root) }
    public func open(root: String, expected: CkbReproBundleReadEntry): CkbReproBundleReadHandle {
        this.native.open(root, expected)
    }
}
