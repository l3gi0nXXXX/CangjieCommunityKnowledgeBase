package cangjie_community_knowledge_base_test

import std.collection.*
import std.fs.*
import std.unittest.testmacro.*

private func oiResolution(): CangjieVersionResolution {
    resolveCangjieVersion(cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.STD), defaultCangjieVersionManifest())
}

private func oiSource(): String {
    "package std.math\npublic func measure(x: Float16): Float16 { x }\npublic func measure(x: Float32): Float32 { x }\npublic func measure(x: Float64): Float64 { x }\n"
}

private func oiExtracted(): ArrayList<CangjieTypedRecord> {
    extractCangjieSourceSymbolRecords("owned/measure.cj", oiSource(), CangjieSourceSets.STD, oiResolution()).records
}

private func oiSymbols(records: ArrayList<CangjieTypedRecord>): ArrayList<CangjieTypedRecord> {
    let symbols = ArrayList<CangjieTypedRecord>()
    for (record in records) {
        if (record.recordKind == CangjieTypedRecordKinds.SYMBOL_CARD && record.symbol == "measure") { symbols.add(record) }
    }
    symbols
}

private func oiTextRecord(content: String): CangjieTypedRecord {
    let record = CangjieTypedRecord()
    record.sourceId = "owned-content"
    record.recordKind = CangjieTypedRecordKinds.DOC_SECTION
    record.content = content
    record.contentHash = cangjieTypedRecordContentHash(record.sourceId, content)
    record
}

@Test
public class CangjieFirstInitCollisionSafetyTest {
    @TestCase public func oi01SameLengthOverloadsRemainDistinct(): Unit {
        let records = oiExtracted()
        let symbols = oiSymbols(records)
        @Expect(symbols.size, 3)
        if (symbols.size == 3) {
            @Expect(symbols[0].sourceId, symbols[1].sourceId)
            @Expect(symbols[0].contentHash, symbols[1].contentHash)
            @Expect(symbols[0].contentHash, symbols[2].contentHash)
            @Expect(symbols[0].content == symbols[1].content, false)
            @Expect(symbols[1].content == symbols[2].content, false)
        }
        @Expect(oiSymbols(dedupeCkbFirstInitializationRecords(records)).size, 3)
    }

    @TestCase public func oi02ExactDuplicatesKeepFirstOrder(): Unit {
        let symbols = oiSymbols(oiExtracted())
        @Expect(symbols.size, 3)
        if (symbols.size != 3) { return }
        let records = ArrayList<CangjieTypedRecord>([symbols[1], symbols[0], symbols[1], symbols[2], symbols[0]])
        let deduped = dedupeCkbFirstInitializationRecords(records)
        @Expect(deduped.size, 3)
        if (deduped.size == 3) {
            for ((index, original) in [(Int64(0), 1), (Int64(1), 0), (Int64(2), 2)]) {
                @Expect(deduped[index].content, symbols[original].content)
                @Expect(deduped[index].contentHash, symbols[original].contentHash)
            }
        }
    }

    @TestCase public func oi03SourceAndKindBoundariesRemainIndependent(): Unit {
        let first = oiTextRecord("same")
        let otherSource = oiTextRecord("same"); otherSource.sourceId = "owned-other"
        let otherKind = oiTextRecord("same"); otherKind.recordKind = CangjieTypedRecordKinds.TOOL_MANUAL
        let deduped = dedupeCkbFirstInitializationRecords(ArrayList<CangjieTypedRecord>([first, otherSource, otherKind, first]))
        @Expect(deduped.size, 3)
    }

    @TestCase public func oi04UnicodeLongAndMalformedJsonContentIsOpaque(): Unit {
        let prefix = "中文🙂 " + String(Array<Rune>(3000, repeat: r'中'))
        let first = oiTextRecord(prefix + "甲")
        let second = oiTextRecord(prefix + "乙")
        let malformedA = oiTextRecord("{\"result\":1")
        let malformedB = oiTextRecord("{\"result\":2")
        @Expect(first.contentHash, second.contentHash)
        @Expect(malformedA.contentHash, malformedB.contentHash)
        let deduped = dedupeCkbFirstInitializationRecords(ArrayList<CangjieTypedRecord>([first, second, malformedA, malformedB, first, malformedA]))
        @Expect(deduped.size, 4)
        if (deduped.size == 4) {
            @Expect(deduped[0].content, prefix + "甲")
            @Expect(deduped[1].content, prefix + "乙")
            @Expect(deduped[2].content, "{\"result\":1")
            @Expect(deduped[3].content, "{\"result\":2")
        }
    }

    @TestCase public func oi05RecoveredOverloadsReachLookupAndPack(): Unit {
        let kb = newOfflineKnowledgeBase()
        _ = kb.loadFirstInitializationTypedRecords(dedupeCkbFirstInitializationRecords(oiExtracted()), "owned-overload-candidate")
        @Expect(kb.promoteFirstInitializationCandidate("owned-overload-active"), true)
        let projection = kb.prepareStudentServingProjection()
        @Expect(projection.valid, true)
        let exact = lookupExactSymbol(projection.index, "measure", sourceSet: CangjieSourceSets.STD, targetVersion: "1.0.0", budget: 10)
        @Expect(exact.hits.size, 3)
        let request = CangjieTaskKnowledgeRequest()
        request.taskId = "owned-overload-control"; request.benchmark = "independent-api-control"
        request.taskText = "Which declared Float64 overload is available for measure?"
        request.signature = "measure"; request.expectedKnowledgeTags.add("Float64")
        request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.STD)
        request.budget = 10
        let pack = buildCangjieTaskKnowledgePackFromEvidence(kb, request, defaultCangjieVersionManifest())
        @Expect(pack.coverage.coveragePass, true)
        @Expect(pack.citations.size > 0 && pack.citations.size <= request.budget, true)
        var delivered = false
        for (evidence in pack.matchedEvidence) {
            if (evidence.knowledge.startsWith("public func measure(x: Float64): Float64")) { delivered = true }
        }
        @Expect(delivered, true)
    }

    @TestCase public func oi06InvalidSourceBytesDoNotEraseValidOverloads(): Unit {
        let root = Path("target/oi-owned-invalid-encoding-${SystemCkbMillisClock().nowMillis()}")
        @Expect(exists(root), false)
        if (exists(root)) { return }
        Directory.create(root, recursive: true)
        try {
            File.writeTo(root.join("owned.cj"), (oiSource() + "// 中文🙂 {bad\n").toArray())
            File.writeTo(root.join("binary.cj"), [UInt8(0xff), UInt8(0xfe), UInt8(0), UInt8(0x80)])
            let result = scanCangjieSourceSymbolsRoot(root.toString(), CangjieSourceSets.STD, oiResolution())
            @Expect(result.ok, true)
            var invalidEncoding = false
            for (diagnostic in result.diagnostics) {
                if (diagnostic.startsWith("invalid_source_symbol_encoding:")) { invalidEncoding = true }
            }
            @Expect(invalidEncoding, true)
            @Expect(oiSymbols(dedupeCkbFirstInitializationRecords(result.records)).size, 3)
        } finally { remove(root, recursive: true) }
        @Expect(exists(root), false)
    }
}
