package cangjie_community_knowledge_base_test

import std.collection.*
import std.fs.{Directory, File, Path, exists, remove}
import std.unittest.testmacro.*
import stdx.encoding.json.*

private func seDeclaration(signature!: String = "public func norm(value: Float64): Float64"): NormalizedRecord {
    let record = NormalizedRecord()
    record.sourceId = "source-symbol-owned-norm"
    record.recordKind = CangjieTypedRecordKinds.SYMBOL_CARD
    record.title = "Symbol: Quaternion.norm"
    record.chunk = "symbolKey=Quaternion.norm\nmodule=std.math\nimportLine=import std.math.*\nsignature=${signature}\nreturnType=Float64"
    record.citation = "test:owned/norm"
    record.metadata.sourceId = record.sourceId
    record.metadata.sourceType = SourceTypes.DOC
    record.metadata.sourceSet = CangjieSourceSets.STD
    record.metadata.path = "std/math/owned.cj"
    record.metadata.symbol = "Quaternion.norm"
    record.metadata.targetVersion = "1.0.0"
    record.metadata.versionResolutionId = "owned-1.0.0-std"
    record.metadata.trustLevel = TrustLevels.OFFICIAL
    record.metadata.reviewState = ReviewStates.TRUSTED
    record
}

private func seRequest(): CangjieTaskKnowledgeRequest {
    let request = CangjieTaskKnowledgeRequest()
    request.taskId = "owned-declaration-query"
    request.benchmark = "independent-api-control"
    request.taskText = "Quaternion.norm"
    request.budget = 1
    request.responseMode = "evidence"
    request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.ALL)
    request
}

private func sePack(records: ArrayList<NormalizedRecord>, request: CangjieTaskKnowledgeRequest): CangjieTaskKnowledgePack {
    let kb = newOfflineKnowledgeBase()
    kb.stageCandidateRecords("owned-declaration-candidate", records)
    _ = kb.promoteCandidateToActive("owned-declaration-active")
    CangjieCapabilityService(kb).taskKnowledgePack(request)
}

@Test public class CangjieTaskPackSymbolEvidenceTest {
    @TestCase public func se01TypedDeclarationWithoutExampleCarriesBody(): Unit {
        let record = seDeclaration()
        let pack = sePack(ArrayList<NormalizedRecord>([record]), seRequest())
        @Expect(pack.citations.size, 1)
        @Expect(pack.examples.size, 0)
        @Expect(pack.matchedEvidence.size, 1)
        if (pack.matchedEvidence.size != 1) { return }
        let evidence = pack.matchedEvidence[0]
        @Expect(evidence.sourceId, record.sourceId)
        @Expect(evidence.citation, record.citation)
        @Expect(evidence.knowledge.contains("public func norm(value: Float64): Float64"), true)
        @Expect(evidence.knowledge.contains("import std.math.*"), true)
        @Expect(evidence.provenance.contains("official"), true)
        @Expect(evidence.contentHash != "", true)
        @Expect(evidence.example, "")
        @Expect(validateCangjieTaskKnowledgeEvidence(pack).ok, true)
        _ = JsonValue.fromStr(cangjieTaskKnowledgePackJson(pack))
    }

    @TestCase public func se02BodyHashChangesWithoutChangingSelection(): Unit {
        let first = sePack(ArrayList<NormalizedRecord>([seDeclaration()]), seRequest())
        let changed = sePack(ArrayList<NormalizedRecord>([seDeclaration(signature: "public func norm(value: Int64): Float64")]), seRequest())
        @Expect(first.citations.size, 1)
        @Expect(changed.citations.size, 1)
        @Expect(changed.citations[0].sourceId, first.citations[0].sourceId)
        @Expect(first.matchedEvidence.size, 1)
        @Expect(changed.matchedEvidence.size, 1)
        @Expect(first.evidenceHash != changed.evidenceHash, true)
        let request = seRequest()
        request.expectedKnowledgeTags.add("Quaternion.norm")
        request.imports.add("std.math")
        let repeated = sePack(ArrayList<NormalizedRecord>([seDeclaration()]), request)
        @Expect(repeated.matchedEvidence.size, 1)
        @Expect(repeated.evidenceHash, first.evidenceHash)
    }

    @TestCase public func se03UnicodeBoundariesAndRedaction(): Unit {
        let record = seDeclaration(signature: "public func norm(value: Float64): Float64 // 中文🙂 {bad " +
            String(Array<Rune>(2048, repeat: r'中')))
        let pack = sePack(ArrayList<NormalizedRecord>([record]), seRequest())
        @Expect(pack.matchedEvidence.size, 1)
        if (pack.matchedEvidence.size != 1) { return }
        let text = pack.matchedEvidence[0].knowledge
        @Expect(text.toArray().size <= 2048, true)
        @Expect(text.contains("中文🙂 {bad"), true)
        @Expect(text.endsWith("中"), true)
        @Expect(String.fromUtf8(text.toArray()), text)
        @Expect(validateCangjieTaskKnowledgeEvidence(pack).ok, true)
        _ = JsonValue.fromStr(cangjieTaskKnowledgePackJson(pack))
        let invalid = extractCangjieSourceSymbolRecords("owned.cj", "{malformed json 中文🙂", CangjieSourceSets.STD, resolveCangjieVersion(cangjieVersionSelector(targetVersion: "1.0.0"), defaultCangjieVersionManifest()))
        for (item in invalid.records) { @Expect(item.recordKind != CangjieTypedRecordKinds.SYMBOL_CARD, true) }
        let secret = seDeclaration(signature: "public func norm(value: Float64): Float64 // Authorization: Bearer se_owned_secret_987")
        let secretPack = sePack(ArrayList<NormalizedRecord>([secret]), seRequest())
        @Expect(secretPack.matchedEvidence.size, 1)
        @Expect(cangjieTaskKnowledgePackJson(secretPack).contains("se_owned_secret_987"), false)
    }

    @TestCase public func se04DerivedMentionDoesNotBecomeDeclaration(): Unit {
        let mention = seDeclaration()
        mention.recordKind = CangjieTypedRecordKinds.DOC_SECTION
        mention.chunk = "A Float64 value is mentioned here."
        mention.metadata.sourceSet = CangjieSourceSets.DOCS
        let request = seRequest()
        request.taskText = "Float64"
        let pack = sePack(ArrayList<NormalizedRecord>([mention]), request)
        @Expect(pack.citations.size, 1)
        @Expect(pack.matchedEvidence.size, 0)
    }

    @TestCase public func se05SourceVersionAndLeakageStayClosed(): Unit {
        let wrong = seDeclaration()
        wrong.metadata.targetVersion = "1.1.0"
        let wrongPack = sePack(ArrayList<NormalizedRecord>([wrong]), seRequest())
        @Expect(wrongPack.matchedEvidence.size, 0)
        let restricted = seRequest()
        restricted.versionSelector.sourceSet = CangjieSourceSets.DOCS
        @Expect(sePack(ArrayList<NormalizedRecord>([seDeclaration()]), restricted).matchedEvidence.size, 0)
        let leaked = seDeclaration(signature: "public func norm(value: Float64): Float64 // CJ-HUMANEVAL-999")
        let blocked = sePack(ArrayList<NormalizedRecord>([leaked]), seRequest())
        @Expect(blocked.matchedEvidence.size, 0)
        @Expect(blocked.degraded, true)
    }

    @TestCase public func se06AtomIdentityAndExampleDeliveryRemainIndependent(): Unit {
        let record = seDeclaration()
        record.chunk += "\n```cangjie\nlet magnitude = Quaternion.norm(1.0)\n```"
        let atom = seDeclaration()
        atom.sourceId = "knowledge-atom-owned-norm"
        atom.recordKind = CangjieTypedRecordKinds.KNOWLEDGE_ATOM
        atom.title = "Knowledge atom OWNED-NORM"
        atom.chunk = "Knowledge: Quaternion.norm describes magnitude."
        atom.metadata.sourceId = atom.sourceId
        atom.metadata.sourceType = SourceTypes.DERIVED
        atom.metadata.sourceSet = CangjieSourceSets.KNOWLEDGE_ATOMS
        atom.metadata.path = "knowledge-atom/KC-01/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        atom.metadata.symbol = "KI-02:OWNED-NORM"
        atom.metadata.derivedFrom = ["knowledge-atom:OWNED-NORM"]
        let request = seRequest()
        request.expectedKnowledgeTags.add("Quaternion.norm")
        request.budget = 2
        let pack = sePack(ArrayList<NormalizedRecord>([atom, record]), request)
        @Expect(pack.citations.size, 2)
        @Expect(pack.matchedEvidence.size, 2)
        @Expect(pack.examples.size, 1)
        var atomNotes: Int64 = 0
        for (note in pack.notes) { if (note.startsWith("atom_id:")) { atomNotes += 1 } }
        @Expect(atomNotes, 1)
        @Expect(pack.notes.contains("atom_id:${record.sourceId}"), false)
        @Expect(pack.examples[0].code.contains("Quaternion.norm(1.0)"), true)
    }

    @TestCase public func se07InvalidSourceBytesStayIsolated(): Unit {
        let root = Path("target/se-owned-invalid-encoding-${SystemCkbMillisClock().nowMillis()}")
        @Expect(exists(root), false)
        if (exists(root)) { return }
        Directory.create(root.join("src/std/math"), recursive: true)
        try {
            File.writeTo(root.join("src/std/math/owned.cj"),
                "package std.math\npublic func norm(value: Float64): Float64 { value }\n".toArray())
            File.writeTo(root.join("src/std/math/binary.cj"),
                [UInt8(0xff), UInt8(0xfe), UInt8(0), UInt8(0x80)])
            let result = scanCangjieSourceSymbolsRoot(root.toString(), CangjieSourceSets.STD,
                resolveCangjieVersion(cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.STD), defaultCangjieVersionManifest()))
            @Expect(result.ok, true)
            var invalidEncoding = false
            var declarationSeen = false
            for (diagnostic in result.diagnostics) {
                if (diagnostic.startsWith("invalid_source_symbol_encoding:")) { invalidEncoding = true }
            }
            for (item in result.records) {
                if (item.recordKind == CangjieTypedRecordKinds.SYMBOL_CARD && item.symbol == "norm") { declarationSeen = true }
                @Expect(item.content.contains("binary.cj"), false)
            }
            @Expect(invalidEncoding, true)
            @Expect(declarationSeen, true)
        } finally { remove(root, recursive: true) }
        @Expect(exists(root), false)
    }
}
