package cangjie_community_knowledge_base_test

import std.collection.*
import std.unittest.testmacro.*

private func sqRequest(): CangjieTaskKnowledgeRequest {
    let request = CangjieTaskKnowledgeRequest()
    request.taskText = " Summarize entries. "
    request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.ALL)
    request
}

private func sqPlan(request: CangjieTaskKnowledgeRequest): ArrayList<CangjieQueryPlanItem> {
    let resolution = resolveCangjieVersion(request.versionSelector, defaultCangjieVersionManifest())
    buildCangjieTaskQueryPlan(request, resolution)
}

private func sqAtomQuery(request: CangjieTaskKnowledgeRequest): String {
    for (item in sqPlan(request)) {
        if (item.queryKind == "knowledge_atom_lookup") { return item.query }
    }
    throw IllegalArgumentException("synthetic_atom_query_missing")
}

private func sqDocument(id: String, text: String): CangjieServingDocument {
    let document = CangjieServingDocument()
    document.documentId = id
    document.sourceId = "knowledge-atom-${id}"
    document.title = "Anonymous semantic note"
    document.text = text
    document.recordKind = CangjieServingRecordKinds.DOC_SECTION
    document.sourceSet = CangjieSourceSets.KNOWLEDGE_ATOMS
    document.trustLevel = TrustLevels.OFFICIAL
    document.reviewState = ReviewStates.REVIEWED
    document.targetVersion = "1.0.0"
    document.versionResolutionId = "v1"
    document.contentHash = "content-${id}"
    document
}

@Test
public class CangjieTaskAtomSemanticQueryTest {
    @TestCase public func r4s01CompleteSemanticFieldsEnterOnlyAtomQuery(): Unit {
        let request = sqRequest()
        request.signature = "public func count(entries: ArrayList<Int64>): Int64"
        request.expectedKnowledgeTags.add(" ArrayList ")
        request.expectedKnowledgeTags.add("numeric")
        @Expect(sqAtomQuery(request), request.taskText + "\n" + request.signature + "\nArrayList\nnumeric")
    }

    @TestCase public func r4s02EmptyHintsPreserveExactTaskText(): Unit {
        let request = sqRequest()
        @Expect(sqAtomQuery(request), request.taskText)
        request.signature = " \t"
        request.expectedKnowledgeTags.add(" \n")
        @Expect(sqAtomQuery(request), request.taskText)
    }

    @TestCase public func r4s03IdentityAndExecutionMetadataNeverEnterAtomQuery(): Unit {
        let request = sqRequest()
        request.signature = "public func count(): Int64"
        request.expectedKnowledgeTags.add("numeric")
        let original = sqAtomQuery(request)
        request.taskId = "excluded-task-marker"
        request.benchmark = "excluded-benchmark-marker"
        request.starterCodeExcerpt = "excluded-starter-marker"
        request.compilerOutput = "excluded-compiler-marker"
        @Expect(sqAtomQuery(request), original)
    }

    @TestCase public func r4s04RestrictedSourcesDoNotGainAtomLane(): Unit {
        let request = sqRequest()
        request.signature = "public func count(): Int64"
        request.expectedKnowledgeTags.add("numeric")
        request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.DOCS)
        for (item in sqPlan(request)) {
            @Expect(item.queryKind != "knowledge_atom_lookup", true)
            @Expect(item.sourceSet, CangjieSourceSets.DOCS)
        }
    }

    @TestCase public func r4s05OtherQueryLanesKeepTheirOriginalInputs(): Unit {
        let request = sqRequest()
        request.signature = "public func count(): Int64"
        request.expectedKnowledgeTags.add(" numeric ")
        var checked: Int64 = 0
        for (item in sqPlan(request)) {
            match (item.queryKind) {
                case "task_semantic_search" => @Expect(item.query, request.taskText); checked += 1
                case "symbol_signature_lookup" => @Expect(item.query, request.signature); checked += 1
                case "required_knowledge_lookup" => @Expect(item.query, "numeric"); checked += 1
                case _ => ()
            }
        }
        @Expect(checked, 3)
    }

    @TestCase public func r4s06ChineseEmojiAndLongFieldsStayWhole(): Unit {
        let request = sqRequest()
        request.taskText = String(Array<Rune>(2048, repeat: r'中')) + "🙂"
        request.signature = "public func text(): String // 中文🙂"
        request.expectedKnowledgeTags.add(" 中文🙂 ")
        @Expect(sqAtomQuery(request), request.taskText + "\n" + request.signature + "\n中文🙂")
    }

    @TestCase public func r4s07StructuredHintReachesNativeRankerWithinBudget(): Unit {
        let request = sqRequest()
        request.expectedKnowledgeTags.add("quaternion")
        let documents = ArrayList<CangjieServingDocument>([
            sqDocument("other", "network transport sockets"),
            sqDocument("rotation", "quaternion rotations preserve spatial orientation")
        ])
        let hits = rankKnowledgeAtomHits(sqAtomQuery(request), documents, 1)
        @Expect(hits.size, 1)
        if (hits.size == 1) { @Expect(hits[0].document.documentId, "rotation") }
        @Expect(rankKnowledgeAtomHits(request.taskText, documents, 1).size, 0)
    }

    @TestCase public func r4s08EmptyTaskDoesNotCreateNewTaskOrAtomLane(): Unit {
        let request = sqRequest()
        request.taskText = " \n"
        request.signature = "public func count(): Int64"
        request.expectedKnowledgeTags.add("numeric")
        for (item in sqPlan(request)) {
            @Expect(item.queryKind != "knowledge_atom_lookup", true)
            @Expect(item.queryKind != "task_semantic_search", true)
        }
    }

    @TestCase public func r4s09SemanticHintSurvivesOfflineCapabilityPackBoundary(): Unit {
        let atom = r3AtomRecord("knowledge-atom-semantic-rotation",
            "Knowledge: A quaternion represents spatial rotation.\nExample: preserve quaternion components.")
        let kb = newOfflineKnowledgeBase()
        kb.stageCandidateRecords("semantic-query-candidate", ArrayList<NormalizedRecord>([atom]))
        _ = kb.promoteCandidateToActive("semantic-query-active")
        let request = sqRequest()
        request.taskId = "independent-semantic-query"
        request.benchmark = "independent-diagnostic"
        request.signature = "public func summary(): String"
        request.expectedKnowledgeTags.add("quaternion")
        request.budget = 2
        let pack = CangjieCapabilityService(kb).taskKnowledgePack(request)
        @Expect(pack.matchedEvidence.size, 1)
        if (pack.matchedEvidence.size == 1) {
            @Expect(pack.matchedEvidence[0].sourceId, atom.sourceId)
            @Expect(pack.matchedEvidence[0].knowledge.contains("quaternion"), true)
        }
        @Expect(pack.citations.size > 0 && pack.citations.size <= request.budget, true)
        @Expect(pack.coverage.coveragePass, true)
    }
}
