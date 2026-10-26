package cangjie_community_knowledge_base_test

import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

private func fusionDocument(id: String, text: String): CangjieServingDocument {
    let document = CangjieServingDocument()
    document.documentId = id; document.sourceId = "knowledge-atom-${id}"
    document.title = "Anonymous guide"; document.text = text
    document.recordKind = CangjieServingRecordKinds.DOC_SECTION
    document.sourceSet = CangjieSourceSets.KNOWLEDGE_ATOMS
    document.trustLevel = TrustLevels.OFFICIAL; document.reviewState = ReviewStates.REVIEWED
    document.targetVersion = "1.0.0"; document.contentHash = "content-${id}"
    document
}

private func fusionDocuments(): ArrayList<CangjieServingDocument> {
    ArrayList<CangjieServingDocument>([
        fusionDocument("one", "alpine information"),
        fusionDocument("two", "quaternion orientation"),
        fusionDocument("three", "alpine quaternion interaction"),
        fusionDocument("four", "alpine rivers")
    ])
}

private func fusionHas(hits: ArrayList<CangjieRankedServingHit>, id: String): Bool {
    for (hit in hits) { if (hit.document.documentId == id) { return true } }
    false
}

private func fusionSame(first: ArrayList<CangjieRankedServingHit>,
    second: ArrayList<CangjieRankedServingHit>): Bool {
    if (first.size != second.size) { return false }
    for (i in 0..first.size) {
        if (first[i].document.documentId != second[i].document.documentId ||
            first[i].score != second[i].score || first[i].rankReason != second[i].rankReason ||
            first[i].contributions.size != second[i].contributions.size) { return false }
        for (j in 0..first[i].contributions.size) {
            if (first[i].contributions[j].stage != second[i].contributions[j].stage ||
                first[i].contributions[j].score != second[i].contributions[j].score) { return false }
        }
    }
    true
}

@Test public class CangjieAtomQueryFieldFusionTest {
    @TestCase public func r4fus01ConciseApiFieldSurvivesUnrelatedTaskProse(): Unit {
        let documents = fusionDocuments()
        let full = rankKnowledgeAtomHits("alpine", documents, 0)
        @Expect(fusionHas(full, "two"), false)
        let hits = rankKnowledgeAtomQueryFields("alpine", "quaternion", documents, 2)
        @Expect(hits.size, 2)
        @Expect(hits[0].document.documentId, "three")
        @Expect(fusionHas(hits, "two"), true)
    }

    @TestCase public func r4fus02NaturalLanguageIntentRemainsAnIndependentField(): Unit {
        let documents = ArrayList<CangjieServingDocument>([
            fusionDocument("intent", "alpine alpine alpine"),
            fusionDocument("api", "quaternion")
        ])
        let semantic = rankKnowledgeAtomHits("quaternion", documents, 0)
        @Expect(fusionHas(semantic, "intent"), false)
        let combined = rankKnowledgeAtomQueryFields("alpine", "quaternion", documents, 2)
        @Expect(fusionHas(combined, "intent"), true)
        @Expect(fusionHas(combined, "api"), true)
    }

    @TestCase public func r4fus03EmptySemanticFieldPreservesExactSingleQueryScores(): Unit {
        let documents = fusionDocuments()
        let expected = rankKnowledgeAtomHits("alpine", documents, 2)
        for (semantic in ["", " \n\t"]) {
            @Expect(fusionSame(rankKnowledgeAtomQueryFields("alpine", semantic, documents, 2), expected), true)
        }
    }

    @TestCase public func r4fus04IdenticalFieldsDoNotDoubleCount(): Unit {
        let documents = fusionDocuments()
        @Expect(fusionSame(rankKnowledgeAtomQueryFields("alpine", " alpine ", documents, 0),
            rankKnowledgeAtomHits("alpine", documents, 0)), true)
    }

    @TestCase public func r4fus05OneMatchingFieldFallsBackWithoutRescaling(): Unit {
        let documents = fusionDocuments()
        @Expect(fusionSame(rankKnowledgeAtomQueryFields("unmatched", "quaternion", documents, 1),
            rankKnowledgeAtomHits("quaternion", documents, 1)), true)
        @Expect(fusionSame(rankKnowledgeAtomQueryFields("alpine", "unmatched", documents, 1),
            rankKnowledgeAtomHits("alpine", documents, 1)), true)
    }

    @TestCase public func r4fus06EmptyUnrelatedAndRejectedInputsCannotCreateHits(): Unit {
        @Expect(rankKnowledgeAtomQueryFields("alpine", "quaternion", ArrayList<CangjieServingDocument>(), 5).size, 0)
        @Expect(rankKnowledgeAtomQueryFields("unmatched", "unlisted", fusionDocuments(), 5).size, 0)
        let rejected = fusionDocument("rejected", "alpine quaternion")
        rejected.rejected = true
        @Expect(rankKnowledgeAtomQueryFields("alpine", "quaternion",
            ArrayList<CangjieServingDocument>([rejected]), 5).size, 0)
    }

    @TestCase public func r4fus07BudgetsArePrefixesOfTheCompleteFusion(): Unit {
        let documents = fusionDocuments()
        let all = rankKnowledgeAtomQueryFields("alpine", "quaternion", documents, 0)
        @Expect(all.size, 4)
        for (budget in [Int64(-1), 0, 1, 2]) {
            let hits = rankKnowledgeAtomQueryFields("alpine", "quaternion", documents, budget)
            @Expect(hits.size, if (budget <= 0) { all.size } else { budget })
            for (i in 0..hits.size) { @Expect(hits[i].document.documentId, all[i].document.documentId) }
        }
    }

    @TestCase public func r4fus08MergedScoreIsTheSumOfAuditableBoundedContributions(): Unit {
        let documents = ArrayList<CangjieServingDocument>([fusionDocument("both", "alpine quaternion")])
        let a = rankKnowledgeAtomHits("alpine", documents, 1)[0].score
        let b = rankKnowledgeAtomHits("quaternion", documents, 1)[0].score
        let hits = rankKnowledgeAtomQueryFields("alpine", "quaternion", documents, 0)
        @Expect(hits.size, 1)
        @Expect(hits[0].score, 0.5 * a / (1.0 + a) + 0.5 * b / (1.0 + b))
        @Expect(hits[0].score > 0.0 && hits[0].score < 1.0, true)
        @Expect(hits[0].contributions.size, 2)
        @Expect(hits[0].contributions[0].stage, "knowledge_atom_task_field")
        @Expect(hits[0].contributions[1].stage, "knowledge_atom_semantic_field")
        @Expect(hits[0].score, hits[0].contributions[0].score + hits[0].contributions[1].score)
        @Expect(hits[0].rankReason, "knowledge_atom_field_fusion")
    }

    @TestCase public func r4fus09SharedSourceIdentityDoesNotOverwriteDistinctDocuments(): Unit {
        let first = fusionDocument("one", "alpine quaternion")
        let second = fusionDocument("two", "alpine quaternion")
        let third = fusionDocument("", "alpine quaternion overload one")
        let fourth = fusionDocument("", "alpine quaternion overload two")
        for (document in [first, second, third, fourth]) { document.sourceId = "shared-source" }
        third.contentHash = ""; fourth.contentHash = ""
        let hits = rankKnowledgeAtomQueryFields("alpine", "quaternion",
            ArrayList<CangjieServingDocument>([first, second, third, fourth]), 0)
        @Expect(hits.size, 4)
    }

    @TestCase public func r4fus10EqualScoresKeepStableOriginalOrder(): Unit {
        let documents = ArrayList<CangjieServingDocument>([
            fusionDocument("one", "alpine quaternion"), fusionDocument("two", "alpine quaternion")
        ])
        let first = rankKnowledgeAtomQueryFields("alpine", "quaternion", documents, 0)
        let second = rankKnowledgeAtomQueryFields("alpine", "quaternion", documents, 0)
        @Expect(first[0].score, first[1].score)
        @Expect(first[0].document.documentId, "one")
        @Expect(first[1].document.documentId, "two")
        @Expect(fusionSame(first, second), true)
    }

    @TestCase public func r4fus11ChineseEmojiAndLongQueriesStayWhole(): Unit {
        let longText = String(Array<Rune>(4096, repeat: r'中')) + "🙂"
        let documents = ArrayList<CangjieServingDocument>([
            fusionDocument("wanted", "quaternion 中文字符分类🙂 " + longText),
            fusionDocument("other", "network transport")
        ])
        for (query in ["中文字符分类🙂", longText]) {
            let hits = rankKnowledgeAtomQueryFields(query, "quaternion", documents, 1)
            @Expect(hits.size, 1)
            @Expect(hits[0].document.documentId, "wanted")
            @Expect(hits[0].document.text.endsWith(longText), true)
            @Expect(hits[0].score > 0.0 && hits[0].score < 1.0, true)
        }
    }

    @TestCase public func r4fus12SemanticFieldContainsOnlyCompletePublicApiHints(): Unit {
        let request = CangjieTaskKnowledgeRequest()
        request.taskText = "excluded task marker"; request.taskId = "excluded identity"
        request.benchmark = "excluded benchmark"; request.compilerOutput = "excluded compiler"
        request.starterCodeExcerpt = "excluded starter"
        request.signature = " public func inspect(): String // 中文🙂 "
        request.expectedKnowledgeTags.add(" ArrayList ")
        request.expectedKnowledgeTags.add(" \n")
        request.expectedKnowledgeTags.add(" 中文🙂 ")
        @Expect(cangjieTaskAtomSemanticQuery(request), request.signature + "\nArrayList\n中文🙂")
        request.signature = " \t"; request.expectedKnowledgeTags.clear()
        @Expect(cangjieTaskAtomSemanticQuery(request), "")
    }

    @TestCase public func r4fus13ActualPackKeepsBudgetsCoverageAndVersionFiltering(): Unit {
        let wanted = r3AtomRecord("knowledge-atom-rotation-note",
            "Knowledge: A quaternion represents spatial rotation.\nExample: preserve quaternion components.")
        let wrong = r3AtomRecord("knowledge-atom-other-version",
            "Knowledge: A quaternion has different version-specific behavior.")
        wrong.metadata.targetVersion = "1.1.0"
        let kb = newOfflineKnowledgeBase()
        kb.stageCandidateRecords("field-fusion-candidate", ArrayList<NormalizedRecord>([wanted, wrong]))
        _ = kb.promoteCandidateToActive("field-fusion-active")
        let request = CangjieTaskKnowledgeRequest()
        request.taskId = "independent-field-fusion"; request.benchmark = "independent-diagnostic"
        request.taskText = "Describe spatial orientation."
        request.signature = "public func inspect(): String"
        request.expectedKnowledgeTags.add("quaternion")
        request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.ALL)
        request.budget = 4
        let pack = CangjieCapabilityService(kb).taskKnowledgePack(request)
        @Expect(pack.coverage.coveragePass, true)
        @Expect(pack.citations.size > 0 && pack.citations.size <= request.budget, true)
        @Expect(pack.matchedEvidence.size, 1)
        if (pack.matchedEvidence.size == 1) { @Expect(pack.matchedEvidence[0].sourceId, wanted.sourceId) }
        @Expect(pack.targetVersion, "1.0.0")
    }

    @TestCase public func r4fus14FusionDoesNotCreateAnAtomLaneOutsideOriginalScope(): Unit {
        let request = CangjieTaskKnowledgeRequest()
        request.signature = "public func inspect(): String"
        request.expectedKnowledgeTags.add("quaternion")
        for ((task, source) in [("", CangjieSourceSets.ALL), ("Describe orientation.", CangjieSourceSets.DOCS)]) {
            request.taskText = task
            request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: source)
            let resolution = resolveCangjieVersion(request.versionSelector, defaultCangjieVersionManifest())
            for (item in buildCangjieTaskQueryPlan(request, resolution)) {
                @Expect(item.queryKind != "knowledge_atom_lookup", true)
                if (item.queryKind == "symbol_signature_lookup") { @Expect(item.query, request.signature) }
            }
        }
    }
    @TestCase public func r4fus15CollidingNonemptyDocumentIdsKeepDistinctFacts(): Unit {
        let first = fusionDocument("one", "alpine quaternion")
        let second = fusionDocument("two", "alpine quaternion")
        first.documentId = "same-native-id"; second.documentId = "same-native-id"
        first.contentHash = "same-summary"; second.contentHash = "same-summary"
        let hits = rankKnowledgeAtomQueryFields("alpine", "quaternion",
            ArrayList<CangjieServingDocument>([first, second]), 0)
        @Expect(hits.size, 2)
        if (hits.size == 2) {
            @Expect(hits[0].document.sourceId, "knowledge-atom-one")
            @Expect(hits[1].document.sourceId, "knowledge-atom-two")
            for (hit in hits) { @Expect(hit.contributions.size, 2) }
        }
    }

    @TestCase public func r4fus16NativeProjectionSummaryCollisionCannotDiscardSources(): Unit {
        let first = r3AtomRecord("knowledge-atom-one",
            "Knowledge: alpine quaternion components.\nExample: preserve orientation.")
        let second = r3AtomRecord("knowledge-atom-two",
            "Knowledge: alpine quaternion components.\nExample: preserve orientation.")
        let projection = buildCangjieStudentServingProjection(
            ArrayList<NormalizedRecord>([first, second]), "native-collision-version")
        @Expect(projection.valid, true)
        let documents = ArrayList<CangjieServingDocument>()
        for (doc in projection.index.documents) {
            if (doc.sourceSet == CangjieSourceSets.KNOWLEDGE_ATOMS &&
                doc.recordKind == CangjieServingRecordKinds.DOC_SECTION) { documents.add(doc) }
        }
        @Expect(documents.size, 2)
        if (documents.size == 2) {
            @Expect(documents[0].documentId, documents[1].documentId)
            @Expect(documents[0].sourceId != documents[1].sourceId, true)
            let hits = rankKnowledgeAtomQueryFields("alpine", "quaternion", documents, 0)
            @Expect(hits.size, 2)
            if (hits.size == 2) {
                @Expect(hits[0].document.sourceId != hits[1].document.sourceId, true)
            }
        }
    }

}
