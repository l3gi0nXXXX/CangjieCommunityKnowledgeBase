package cangjie_community_knowledge_base_test
import std.collection.*
import std.unittest.testmacro.*
import stdx.encoding.json.*
private func topupRecord(id: String, text: String, atom!: Bool = true): NormalizedRecord {
    let record = NormalizedRecord()
    record.sourceId = if (atom) { "knowledge-atom-${id}" } else { "doc-${id}" }
    record.recordKind = if (atom) { CangjieTypedRecordKinds.KNOWLEDGE_ATOM } else { CangjieTypedRecordKinds.DOC_SECTION }
    record.title = if (atom) { "Knowledge atom SAFE-NOTE" } else { "Safe reference" }
    record.chunk = if (atom) { "Knowledge: ${text}" } else { text }
    record.citation = "test:safe-${id}"
    record.metadata.sourceId = record.sourceId
    record.metadata.sourceType = SourceTypes.DERIVED
    record.metadata.sourceSet = if (atom) { CangjieSourceSets.KNOWLEDGE_ATOMS } else { CangjieSourceSets.DOCS }
    record.metadata.path = if (atom) { "knowledge-atom/KC-01/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" } else { "docs/safe.md" }
    record.metadata.symbol = "KI-02:SAFE-NOTE"
    record.metadata.derivedFrom = if (atom) { ["knowledge-atom:SAFE-NOTE"] } else { Array<String>(0, repeat: "") }
    record.metadata.targetVersion = "1.0.0"
    record.metadata.versionResolutionId = "cangjie-1.0.0-docs"
    record.metadata.trustLevel = TrustLevels.OFFICIAL
    record.metadata.reviewState = ReviewStates.TRUSTED
    record
}
private func topupRequest(text: String, budget: Int64): CangjieTaskKnowledgeRequest {
    let request = CangjieTaskKnowledgeRequest()
    request.taskId = "owned-synthetic"; request.benchmark = "owned-synthetic"
    request.taskText = text; request.budget = budget; request.responseMode = "evidence"
    request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.ALL)
    request
}
private func topupPack(records: ArrayList<NormalizedRecord>, request: CangjieTaskKnowledgeRequest): CangjieTaskKnowledgePack {
    let kb = newOfflineKnowledgeBase()
    kb.stageCandidateRecords("owned-synthetic-candidate", records)
    _ = kb.promoteCandidateToActive("owned-synthetic-active")
    buildCangjieTaskKnowledgePackFromEvidence(kb, request, defaultCangjieVersionManifest())
}

private func topupAtoms(count: Int64): ArrayList<NormalizedRecord> {
    let rows = ArrayList<NormalizedRecord>()
    for (i in 0..count) { rows.add(topupRecord("item-${i}", "quaternion orientation item")) }
    rows
}
private func topupDistractor(id: String): NormalizedRecord {
    let record = topupRecord(id, "quaternion orientation reference", atom: false)
    record.metadata.symbol = "quaternion"
    record
}
@Test public class CangjieTaskPackAtomTopupTest {
    @TestCase public func a11i01RelevantAtomsFillRemainingSlotsBeforeGenericDistractors(): Unit {
        let rows = ArrayList<NormalizedRecord>()
        for (i in 0..10) {
            rows.add(topupRecord("wanted-${i}", "alpine quaternion orientation"))
            rows.add(topupRecord("distractor-${i}", "alpine mountain summit forest snow"))
        }
        let request = topupRequest("alpine mountain summit forest snow", 10)
        request.signature = "quaternion"
        let pack = topupPack(rows, request)
        @Expect(pack.coverage.coveragePass, true)
        @Expect(pack.citations.size, 10)
        @Expect(pack.matchedEvidence.size, 10)
        for (citation in pack.citations) { @Expect(citation.sourceId.startsWith("knowledge-atom-wanted-"), true) }
    }
    @TestCase public func a11i02RequiredDocumentKeepsPriorityBeforeAtomTopup(): Unit {
        let rows = ArrayList<NormalizedRecord>()
        for (i in 0..10) {
            rows.add(topupRecord("wanted-${i}", "alpine quaternion orientation"))
            rows.add(topupRecord("distractor-${i}", "alpine mountain summit forest snow"))
        }
        let required = topupRecord("required", "nebula reference", atom: false)
        required.metadata.symbol = "nebula"; rows.add(required)
        let request = topupRequest("alpine mountain summit forest snow", 10)
        request.signature = "quaternion"
        request.expectedKnowledgeTags.add("nebula")
        let pack = topupPack(rows, request)
        @Expect(pack.coverage.coveragePass, true)
        @Expect(pack.citations.size, 10)
        @Expect(pack.matchedEvidence.size, 9)
        var requiredSeen = false
        for (citation in pack.citations) { if (citation.sourceId == required.sourceId) { requiredSeen = true } }
        @Expect(requiredSeen, true)
        @Expect(pack.citations[5].sourceId, required.sourceId)
        for (evidence in pack.matchedEvidence) { @Expect(evidence.sourceId.startsWith("knowledge-atom-wanted-"), true) }
    }
    @TestCase public func a11i03ExhaustedOrAbsentAtomsKeepDocumentFallback(): Unit {
        for (count in [Int64(0), 2]) {
            let rows = topupAtoms(count); rows.add(topupDistractor("fallback"))
            let pack = topupPack(rows, topupRequest("quaternion orientation", 10))
            @Expect(pack.coverage.coveragePass, true)
            @Expect(pack.citations.size, count + 1)
            @Expect(pack.matchedEvidence.size, count)
            var fallbackSeen = false
            for (citation in pack.citations) { if (citation.sourceId == "doc-fallback") { fallbackSeen = true } }
            @Expect(fallbackSeen, true)
        }
    }
    @TestCase public func a11i04RestrictedScopeCannotAcquireAtoms(): Unit {
        let rows = topupAtoms(10); rows.add(topupDistractor("fallback"))
        let request = topupRequest("quaternion orientation", 10)
        request.versionSelector.sourceSet = CangjieSourceSets.DOCS
        let pack = topupPack(rows, request)
        @Expect(pack.coverage.coveragePass, true)
        @Expect(pack.matchedEvidence.size, 0)
        @Expect(pack.citations.size, 1)
        @Expect(pack.citations[0].sourceId, "doc-fallback")
    }
    @TestCase public func a11i05TopupCannotBypassVersionAndLeakageGuards(): Unit {
        let rows = topupAtoms(10)
        let wrong = topupRecord("wrong", "quaternion orientation")
        wrong.metadata.targetVersion = "1.1.0"; rows.add(wrong)
        let pack = topupPack(rows, topupRequest("quaternion orientation", 10))
        for (citation in pack.citations) { @Expect(citation.sourceId != wrong.sourceId, true) }
        let leaked = topupRecord("leaked", "quaternion CJ-HUMANEVAL-999")
        let blocked = topupPack(ArrayList<NormalizedRecord>([leaked]), topupRequest("quaternion", 10))
        @Expect(blocked.degraded, true)
        @Expect(blocked.matchedEvidence.size, 0)
    }
    @TestCase public func a11i06UnicodeAndJsonShapedTextRemainSafeEvidence(): Unit {
        let text = "quaternion 中文🙂 {bad " + String(Array<Rune>(2048, repeat: r'中'))
        let rows = topupAtoms(5); rows.add(topupRecord("unicode", text))
        let pack = topupPack(rows, topupRequest("quaternion 中文🙂", 10))
        @Expect(pack.coverage.coveragePass, true)
        var found = false
        for (evidence in pack.matchedEvidence) {
            if (evidence.sourceId == "knowledge-atom-unicode") {
                found = true
                @Expect(evidence.knowledge.startsWith("quaternion 中文🙂 {bad "), true)
                @Expect(evidence.knowledge.toArray().size <= 2048, true)
                @Expect(evidence.knowledge.endsWith("中"), true)
            }
        }
        @Expect(found, true)
        @Expect(validateCangjieTaskKnowledgeEvidence(pack).ok, true)
        _ = JsonValue.fromStr(cangjieTaskKnowledgePackJson(pack))
    }
    @TestCase public func a11i07AggregateBudgetAndPrimaryOrderRemainFixed(): Unit {
        let rows = topupAtoms(12)
        for (i in 0..10) { rows.add(topupDistractor("generic-${i}")) }
        let projection = buildCangjieStudentServingProjection(rows, "owned-synthetic-active")
        let documents = ArrayList<CangjieServingDocument>()
        for (doc in projection.index.documents) {
            if (doc.sourceSet == CangjieSourceSets.KNOWLEDGE_ATOMS) { documents.add(doc) }
        }
        let ranked = rankKnowledgeAtomQueryFields("quaternion orientation", "", documents, 0)
        for (budget in 1..11) {
            let pack = topupPack(rows, topupRequest("quaternion orientation", budget))
            @Expect(pack.citations.size, budget)
            let seen = HashSet<String>()
            for (citation in pack.citations) { @Expect(seen.contains(citation.sourceId), false); seen.add(citation.sourceId) }
            for (i in 0..(budget / 2)) { @Expect(pack.citations[i].sourceId, ranked[i].document.sourceId) }
        }
    }
    @TestCase public func a11i08IdentityCannotChooseOrReorderKnowledge(): Unit {
        let rows = topupAtoms(10)
        let request = topupRequest("quaternion orientation", 10)
        let before = topupPack(rows, request)
        request.taskId = "different-owned-identity"; request.benchmark = "different-owned-benchmark"
        let after = topupPack(rows, request)
        @Expect(before.citations.size, after.citations.size)
        for (i in 0..before.citations.size) { @Expect(before.citations[i].sourceId, after.citations[i].sourceId) }
        for (i in 0..before.matchedEvidence.size) { @Expect(before.matchedEvidence[i].knowledge, after.matchedEvidence[i].knowledge) }
    }
}
