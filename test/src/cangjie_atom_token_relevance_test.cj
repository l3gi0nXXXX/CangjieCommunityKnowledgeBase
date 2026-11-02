package cangjie_community_knowledge_base_test

import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

private func tokenGateDocument(id: String, text: String): CangjieServingDocument {
    let doc = CangjieServingDocument()
    doc.documentId = id; doc.sourceId = "knowledge-atom-${id}"
    doc.title = "Anonymous guide"; doc.text = text
    doc.recordKind = CangjieServingRecordKinds.DOC_SECTION
    doc.sourceSet = CangjieSourceSets.KNOWLEDGE_ATOMS
    doc.trustLevel = TrustLevels.OFFICIAL; doc.reviewState = ReviewStates.REVIEWED
    doc.targetVersion = "1.0.0"; doc.versionResolutionId = "v1"
    doc.contentHash = "content-${id}"
    doc
}

@Test public class CangjieAtomTokenRelevanceTest {
    @TestCase public func atg01SubstringCannotReceiveMetadataOnlyScore(): Unit {
        let doc = tokenGateDocument("one", "A function describes geometry.")
        @Expect(rankKnowledgeAtomHits("func", ArrayList<CangjieServingDocument>([doc]), 1).size, 0)
    }

    @TestCase public func atg02AsciiPrefixesAreNotTermsWhileChineseSubstringsRemainValid(): Unit {
        for ((query, text) in [("str", "String"), ("quaternion", "quaternionized"),
            ("func", "中文🙂 function")]) {
            @Expect(rankKnowledgeAtomHits(query,
                ArrayList<CangjieServingDocument>([tokenGateDocument("one", text)]), 1).size, 0)
        }
        let hits = rankKnowledgeAtomHits("中文字符分类",
            ArrayList<CangjieServingDocument>([tokenGateDocument("one", "这是中文字符分类说明🙂")]), 1)
        @Expect(hits.size, 1)
    }

    @TestCase public func atg03FalseSecondFieldCannotVoteInFusion(): Unit {
        let docs = ArrayList<CangjieServingDocument>([
            tokenGateDocument("intent", "alpine quaternionized"),
            tokenGateDocument("api", "quaternion")
        ])
        let hits = rankKnowledgeAtomQueryFields("alpine", "quaternion", docs, 0)
        @Expect(hits.size, 2)
        for (hit in hits) {
            @Expect(hit.contributions.size, 1)
            @Expect(hit.score > 0.0 && hit.score < 0.5, true)
            @Expect(hit.contributions[0].stage, if (hit.document.documentId == "intent") {
                "knowledge_atom_task_field"
            } else { "knowledge_atom_semantic_field" })
        }
    }

    @TestCase public func atg04ExactTermsAndSelectorsKeepAuditableRelevance(): Unit {
        let doc = tokenGateDocument("api", "func inspect(): Unit\naliases=rotateValue")
        doc.recordKind = CangjieServingRecordKinds.SYMBOL_CARD
        doc.symbolKey = "Rotor.inspect"; doc.module = "std.rotation"
        for ((query, expected) in [("func", "knowledge_atom_specificity"),
            ("Rotor.inspect", "exact_boost"), ("rotateValue", "alias_match"),
            ("std.rotation", "module_match")]) {
            let hits = rankKnowledgeAtomHits(query, ArrayList<CangjieServingDocument>([doc]), 1)
            @Expect(hits.size, 1)
            var found = false
            for (c in hits[0].contributions) { if (c.stage == "knowledge_atom_specificity" && c.score > 0.0) { found = true } }
            @Expect(found, true)
            if (expected != "knowledge_atom_specificity") {
                let shared = rankServingHits(query, ArrayList<CangjieServingDocument>([doc]), 1)
                var selectorFound = false
                for (c in shared[0].contributions) {
                    if (c.stage == expected && c.score > 0.0) { selectorFound = true }
                }
                @Expect(selectorFound, true)
            }
        }
    }

    @TestCase public func atg05RejectedEmptyUnrelatedAndBudgetsKeepTheirContracts(): Unit {
        let docs = ArrayList<CangjieServingDocument>([
            tokenGateDocument("first", "quaternion"), tokenGateDocument("second", "quaternion")
        ])
        let before = rankKnowledgeAtomHits("quaternion", docs, 0)
        let rejected = tokenGateDocument("rejected", "quaternion quaternion")
        rejected.rejected = true; docs.add(rejected)
        for (budget in [Int64(0), 1, 2]) {
            let hits = rankKnowledgeAtomHits("quaternion", docs, budget)
            @Expect(hits.size, if (budget == 1) { 1 } else { 2 })
            for (i in 0..hits.size) {
                @Expect(hits[i].document.documentId, before[i].document.documentId)
                @Expect(hits[i].score, before[i].score)
            }
        }
        for (query in ["", "unmatched"]) { @Expect(rankKnowledgeAtomHits(query, docs, 2).size, 0) }
    }

    @TestCase public func atg06CollidingSummaryIdsRetainBothCompleteDocuments(): Unit {
        let first = tokenGateDocument("same", "alpine quaternion first")
        let second = tokenGateDocument("same", "alpine quaternion second")
        let hits = rankKnowledgeAtomQueryFields("alpine", "quaternion",
            ArrayList<CangjieServingDocument>([first, second]), 0)
        @Expect(hits.size, 2)
        @Expect(hits[0].document.text != hits[1].document.text, true)
        for (hit in hits) { @Expect(hit.contributions.size, 2) }
    }

    @TestCase public func atg07UnicodeLongAndJsonShapedTextRemainPlainCompleteText(): Unit {
        let longText = String(Array<Rune>(2048, repeat: r'中')) + "🙂"
        for (query in ["中文字符分类🙂", longText, "quaternion"]) {
            let text = "中文字符分类🙂 " + longText + " {\"quaternion\": broken"
            let hits = rankKnowledgeAtomQueryFields(query, "quaternion",
                ArrayList<CangjieServingDocument>([tokenGateDocument("one", text)]), 1)
            @Expect(hits.size, 1)
            @Expect(hits[0].document.text, text)
            @Expect(hits[0].score > 0.0 && hits[0].score - hits[0].score == 0.0, true)
        }
    }

    @TestCase public func atg08FalseLaneUsesExactSingleFieldFallback(): Unit {
        let docs = ArrayList<CangjieServingDocument>([tokenGateDocument("one", "alpine function")])
        let expected = rankKnowledgeAtomHits("alpine", docs, 1)
        let actual = rankKnowledgeAtomQueryFields("alpine", "func", docs, 1)
        @Expect(actual.size, 1)
        @Expect(actual[0].document.documentId, expected[0].document.documentId)
        @Expect(actual[0].score, expected[0].score)
        @Expect(actual[0].rankReason, expected[0].rankReason)
        @Expect(actual[0].contributions.size, expected[0].contributions.size)
    }
}
