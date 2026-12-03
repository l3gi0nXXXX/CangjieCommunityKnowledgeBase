package cangjie_community_knowledge_base_test

import std.collection.*
import std.env.getTempDirectory
import std.fs.*
import std.unicode.*
import std.unittest.*
import std.unittest.testmacro.*

private func apiCatalogSource(id: String): CkbReproSourceLockEntry {
    let source = CkbReproSourceLockEntry()
    source.sourceId = "generated/${id}"; source.sourceType = "generated"
    source.generatorId = "ckb-cangjie-guidance-v1"
    source.generatorVersion = "1"
    source.generatorSourceHash = benchmarkGapSha256(
        "ckb-cangjie-guidance-v1|1|atomic-string-guidance")
    source.inputHashes.add(benchmarkGapSha256("ckb-guidance-seed-v1|${id}"))
    let category = if (id == "explicit-exception-no-predefined-panic") { "KC-01" } else { "KC-02" }
    source.outputPath = "knowledge-atom/${category}/${id}.json"
    source.license = "Apache-2.0"
    if (id == "array-arraylist-toarray-abi") {
        source.outputPath = "knowledge-atom/KC-01/5f4520edae11be3d0ebb11844921df5e89fad290a43636e84dbf0d19049caebd"
        source.license = "unknown"
    }
    source.assemblyRole = "generated_guidance"
    source.outputKind = CangjieTypedRecordKinds.KNOWLEDGE_ATOM
    source.outputHash = benchmarkGapSha256(
        ckbGenericKnowledgeAtomMaterialForSource(source).getOrThrow())
    source
}

private func apiCatalogRejected(source: CkbReproSourceLockEntry): Bool {
    match (ckbGenericKnowledgeAtomMaterialForSource(source)) {
        case Some(_) => false
        case None => true
    }
}

@Test
public class CkbApiFactSourceCatalogTest {
    @TestCase
    public func cat01RuneResultAndUnicode(): Unit {
        let source = apiCatalogSource("rune-lowercase-result-type")
        let parsed = ckbGenericKnowledgeAtomRecordForSource(source)
        @Expect(parsed[0], true)
        @Expect(parsed[2].content.contains("Rune.toLowerCase() returns Rune"), true)
        let seen = HashSet<Rune>()
        let lower: Rune = r'Ä'.toLowerCase()
        seen.add(lower); seen.add(r'ä')
        @Expect(seen.size, 1)
        @Expect(r'中'.toLowerCase(), r'中')
        @Expect(r'😀'.toLowerCase(), r'😀')
    }

    @TestCase
    public func cat02StringOrderAndBoundaries(): Unit {
        let parsed = ckbGenericKnowledgeAtomRecordForSource(
            apiCatalogSource("string-relational-order"))
        @Expect(parsed[0], true)
        @Expect(parsed[2].content.contains("String does not declare compareTo"), true)
        @Expect("" < "a", true); @Expect("ab" < "abc", true)
        @Expect("中" < "文", true); @Expect("😀" > "中", true)
        @Expect("same" <= "same", true); @Expect("b" >= "a", true)
    }

    @TestCase
    public func cat03ExplicitThrowAndUnicodeMessage(): Unit {
        let parsed = ckbGenericKnowledgeAtomRecordForSource(
            apiCatalogSource("explicit-exception-no-predefined-panic"))
        @Expect(parsed[0], true)
        @Expect(parsed[2].content.contains("panic is not a predefined callable"), true)
        var caught = false
        try { throw IllegalArgumentException("中文😀") }
        catch (e: IllegalArgumentException) { caught = e.message == "中文😀" }
        @Expect(caught, true)
    }

    @TestCase
    public func cat04PinsRejectDrift(): Unit {
        for (mode in ["id", "seed", "path", "descriptor", "version", "kind"]) {
            let source = apiCatalogSource("rune-lowercase-result-type")
            if (mode == "id") { source.sourceId = "generated/unregistered" }
            if (mode == "seed") { source.inputHashes[0] = benchmarkGapSha256("changed") }
            if (mode == "path") { source.outputPath = "knowledge-atom/other.json" }
            if (mode == "descriptor") { source.generatorSourceHash = benchmarkGapSha256("changed") }
            if (mode == "version") { source.generatorVersion = "2" }
            if (mode == "kind") { source.outputKind = CangjieTypedRecordKinds.DOC_SECTION }
            @Expect(apiCatalogRejected(source), true)
        }
    }

    @TestCase
    public func cat05PinnedSourceAssembly(): Unit {
        let root = Directory.createTemp(getTempDirectory())
        try {
            let lock = CkbReproSourceLock()
            for (id in ["rune-lowercase-result-type", "string-relational-order", "explicit-exception-no-predefined-panic"]) {
                lock.entries.add(apiCatalogSource(id))
            }
            let manifest = buildCkbSourceMaterialsManifest(lock)
            let backend = CkbPinnedSourceMaterialBackend(lock, root.join("cache").toString())
            @Expect(generateAndValidateCkbSourceMaterials(manifest, backend).ok, true)
            let materializer = CkbFilesystemOwnedSourceMaterializer(root.join("owned").toString())
            let materials = materializer.materialize(lock, manifest, backend)
            @Expect(materials.ok, true)
            let assembled = CkbFirstInitReproSourceAssembler().assemble(materials, lock)
            @Expect(assembled.ok, true); @Expect(assembled.raw.size, 3)
            for (record in assembled.raw) {
                @Expect(record.metadata.sourceSet, CangjieSourceSets.KNOWLEDGE_ATOMS)
                @Expect(record.metadata.reviewState, ReviewStates.REVIEWED)
                @Expect(record.content.toAsciiLower().contains("humaneval"), false)
                @Expect(record.content.toAsciiLower().contains("hidden_test"), false)
                @Expect(record.content.toAsciiLower().contains("compiler output:"), false)
            }
            @Expect(materializer.cleanup(materials), true)
        } finally {
            if (exists(root)) { remove(root, recursive: true) }
        }
    }

    @TestCase
    public func cat06LegacyOutputBytesRemainPinned(): Unit {
        for ((id, hash) in [("string-built-in", "sha256:e7489fb466dbb04d81c7412e002a51d1187060714fb584932bf528442f251bce"),
            ("string-runes", "sha256:6c15b8177274da4afc07b1ae892db729158dc3b3b4cf7681a279cd31d9dbae6e"),
            ("array-arraylist-toarray-abi", "sha256:889d6b97eb276229f54099b0000a9be306d64a3b9bc07dec81962498f970fdba")]) {
            let text = ckbGenericKnowledgeAtomMaterialForSource(apiCatalogSource(id)).getOrThrow()
            @Expect(benchmarkGapSha256(text), hash)
        }
    }
}
