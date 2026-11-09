package cangjie_community_knowledge_base_test
import std.collection.*
import std.unittest.testmacro.*
private func packBudgetRecord(id: String, text: String, atom!: Bool = true): NormalizedRecord {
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
private func packBudgetRequest(text: String, budget: Int64): CangjieTaskKnowledgeRequest {
    let request = CangjieTaskKnowledgeRequest()
    request.taskId = "owned-synthetic"; request.benchmark = "owned-synthetic"
    request.taskText = text; request.budget = budget; request.responseMode = "evidence"
    request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.ALL)
    request
}
private func packBudgetPack(records: ArrayList<NormalizedRecord>, request: CangjieTaskKnowledgeRequest): CangjieTaskKnowledgePack {
    let kb = newOfflineKnowledgeBase()
    kb.stageCandidateRecords("owned-synthetic-candidate", records)
    _ = kb.promoteCandidateToActive("owned-synthetic-active")
    buildCangjieTaskKnowledgePackFromEvidence(kb, request, defaultCangjieVersionManifest())
}
@Test public class CangjieTaskPackBudgetReuseTest {
    @TestCase public func existingRequiredEvidenceStaysCoveredOnce(): Unit {
        let r = packBudgetRequest("quaternion", 2); r.expectedKnowledgeTags.add("quaternion")
        let pack = packBudgetPack(ArrayList<NormalizedRecord>([packBudgetRecord("only", "quaternion rotation")]), r)
        @Expect(pack.coverage.coveragePass, true); @Expect(pack.citations.size, 1); @Expect(pack.matchedEvidence.size, 1)
    }
    @TestCase public func duplicatePrefixDoesNotConsumeNewEvidenceSlots(): Unit {
        let rows = ArrayList<NormalizedRecord>([packBudgetRecord("north", "quaternion north"), packBudgetRecord("south", "quaternion south"), packBudgetRecord("east", "quaternion east")])
        let pack = packBudgetPack(rows, packBudgetRequest("quaternion", 3))
        @Expect(pack.coverage.coveragePass, true); @Expect(pack.citations.size, 3); @Expect(pack.matchedEvidence.size, 3)
    }
    @TestCase public func twoRequiredTagsReuseOneCitation(): Unit {
        let r = packBudgetRequest("alpine quaternion", 3); r.expectedKnowledgeTags.add("alpine"); r.expectedKnowledgeTags.add("quaternion")
        let pack = packBudgetPack(ArrayList<NormalizedRecord>([packBudgetRecord("both", "alpine quaternion rotation")]), r)
        @Expect(pack.coverage.coveragePass, true); @Expect(pack.coverage.coveredCount, 2); @Expect(pack.citations.size, 1)
    }
    @TestCase public func noAtomUsesOriginalDocumentFallback(): Unit {
        let r = packBudgetRequest("quaternion", 3); r.expectedKnowledgeTags.add("quaternion")
        let pack = packBudgetPack(ArrayList<NormalizedRecord>([packBudgetRecord("fallback", "quaternion orientation", atom: false)]), r)
        @Expect(pack.coverage.coveragePass, true); @Expect(pack.citations.size, 1); @Expect(pack.citations[0].sourceId, "doc-fallback")
    }
    @TestCase public func docsScopeNeverAddsAnonymousAtom(): Unit {
        let r = packBudgetRequest("quaternion", 4); r.expectedKnowledgeTags.add("quaternion"); r.versionSelector.sourceSet = CangjieSourceSets.DOCS
        let pack = packBudgetPack(ArrayList<NormalizedRecord>([packBudgetRecord("atom", "quaternion rotation"), packBudgetRecord("fallback", "quaternion orientation", atom: false)]), r)
        @Expect(pack.coverage.coveragePass, true); @Expect(pack.matchedEvidence.size, 0)
        for (citation in pack.citations) { @Expect(citation.sourceId.startsWith("knowledge-atom-"), false) }
    }
    @TestCase public func wrongVersionAndLeakageStayExcluded(): Unit {
        let wrong = packBudgetRecord("wrong", "quaternion rotation"); wrong.metadata.targetVersion = "1.1.0"
        let pack = packBudgetPack(ArrayList<NormalizedRecord>([packBudgetRecord("valid", "quaternion orientation"), wrong]), packBudgetRequest("quaternion", 4))
        for (item in pack.matchedEvidence) { @Expect(item.sourceId != wrong.sourceId, true) }
        let leaked = packBudgetRecord("leaked", "quaternion CJ-HUMANEVAL-999")
        let blocked = packBudgetPack(ArrayList<NormalizedRecord>([leaked]), packBudgetRequest("quaternion", 4))
        @Expect(blocked.matchedEvidence.size, 0); @Expect(blocked.degraded, true)
    }
    @TestCase public func unicodeEvidenceRemainsWhole(): Unit {
        let text = "quaternion 中文🙂 " + String(Array<Rune>(1024, repeat: r'中'))
        let pack = packBudgetPack(ArrayList<NormalizedRecord>([packBudgetRecord("unicode", text)]), packBudgetRequest("quaternion 中文🙂", 3))
        @Expect(pack.matchedEvidence.size, 1)
        let head = "quaternion 中文🙂 "
        let expected = head + String(Array<Rune>((2048 - head.toArray().size) / "中".toArray().size, repeat: r'中'))
        @Expect(pack.matchedEvidence[0].knowledge == expected, true)
        @Expect(pack.matchedEvidence[0].knowledge.toArray().size <= 2048, true)
        @Expect(pack.matchedEvidence[0].knowledge.endsWith("中"), true)
        @Expect(validateCangjieTaskKnowledgeEvidence(pack).ok, true)
    }
    @TestCase public func aggregateBudgetStaysBoundedAndSourcesUnique(): Unit {
        let rows = ArrayList<NormalizedRecord>()
        for (i in 0..7) { rows.add(packBudgetRecord("item-${i}", "quaternion orientation item")) }
        for (budget in 1..7) {
            let pack = packBudgetPack(rows, packBudgetRequest("quaternion", budget))
            @Expect(pack.citations.size <= budget, true)
            let seen = HashSet<String>()
            for (citation in pack.citations) { @Expect(seen.contains(citation.sourceId), false); seen.add(citation.sourceId) }
        }
    }
    @TestCase public func requiredAtomPrecedesGenericFallbackWithinOneSlot(): Unit {
        let r = packBudgetRequest("describe API", 1); r.expectedKnowledgeTags.add("quaternion")
        let ordinary = packBudgetRecord("fallback", "quaternion orientation", atom: false)
        ordinary.metadata.symbol = "quaternion"
        let pack = packBudgetPack(ArrayList<NormalizedRecord>([packBudgetRecord("reviewed", "quaternion rotation"), ordinary]), r)
        @Expect(pack.coverage.coveragePass, true)
        @Expect(pack.citations.size, 1)
        @Expect(pack.citations[0].sourceId, "knowledge-atom-reviewed")
        @Expect(pack.matchedEvidence.size, 1)
    }

}
