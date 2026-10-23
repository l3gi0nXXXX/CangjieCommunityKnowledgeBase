package cangjie_community_knowledge_base_test

import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

private func bm25Document(id: String, text: String): CangjieServingDocument {
    let doc = CangjieServingDocument()
    doc.documentId = id; doc.sourceId = "knowledge-atom-${id}"
    doc.title = "Anonymous guide"; doc.text = text
    doc.recordKind = CangjieServingRecordKinds.DOC_SECTION
    doc.sourceSet = CangjieSourceSets.KNOWLEDGE_ATOMS
    doc.trustLevel = TrustLevels.OFFICIAL; doc.reviewState = ReviewStates.REVIEWED
    doc.targetVersion = cangjieDefaultTargetVersion()
    doc.versionResolutionId = "v1"; doc.contentHash = "content-${id}"
    doc
}
private func bm25Corpus(): ArrayList<CangjieServingDocument> {
    let docs = ArrayList<CangjieServingDocument>()
    var padding = ""
    for (_ in 0..100) { padding += " unrelatedpadding" }
    for (i in 0..7) {
        docs.add(bm25Document("generic-${i}",
            "implement public function preserving source signature return correct result task requested please" + padding))
    }
    docs.add(bm25Document("wanted", "reversible"))
    docs
}
private func bm25Query(): String {
    "please implement public function preserving source signature return correct result task requested reversible"
}
private func bm25Specificity(hit: CangjieRankedServingHit): Float64 {
    for (stage in hit.contributions) {
        if (stage.stage == "knowledge_atom_specificity") { return stage.score }
    }
    0.0
}
private func bm25Find(hits: ArrayList<CangjieRankedServingHit>, id: String): CangjieRankedServingHit {
    for (hit in hits) { if (hit.document.documentId == id) { return hit } }
    throw IllegalArgumentException("synthetic_hit_missing")
}

@Test
public class CangjieKnowledgeAtomBm25Test {
    @TestCase public func tkr01ConciseSemanticFactSurvivesVerboseBoilerplate(): Unit {
        let hits = rankKnowledgeAtomHits(bm25Query(), bm25Corpus(), 1)
        @Expect(hits.size, 1)
        @Expect(hits[0].document.documentId, "wanted")
    }
    @TestCase public func tkr02QueryDuplicatesAndDocumentTfRemainBounded(): Unit {
        let docs = bm25Corpus()
        let normal = rankKnowledgeAtomHits(bm25Query(), docs, 20)
        var repeated = bm25Query()
        for (_ in 0..200) { repeated += " reversible public function" }
        let duplicate = rankKnowledgeAtomHits(repeated, docs, 20)
        @Expect(duplicate.size, normal.size)
        for (i in 0..normal.size) {
            @Expect(duplicate[i].document.documentId, normal[i].document.documentId)
            @Expect(duplicate[i].score, normal[i].score)
        }
        let tfDocs = ArrayList<CangjieServingDocument>()
        tfDocs.add(bm25Document("once", "reversible"))
        var many = ""
        for (_ in 0..1000) { many += "reversible " }
        tfDocs.add(bm25Document("repeated", many))
        let tfHits = rankKnowledgeAtomHits("reversible", tfDocs, 2)
        let once = bm25Specificity(bm25Find(tfHits, "once"))
        let saturated = bm25Specificity(bm25Find(tfHits, "repeated"))
        @Expect(once > 0.0, true)
        @Expect(saturated >= once && saturated < once * 2.5, true)
    }
    @TestCase public func tkr03QualifiedApiTokenKeepsItsIdentity(): Unit {
        let docs = ArrayList<CangjieServingDocument>()
        docs.add(bm25Document("unrelated", "network sockets and streams"))
        docs.add(bm25Document("api", "Rune.isUpperCase() Unicode predicate"))
        let hits = rankKnowledgeAtomHits("Call `Rune.isUpperCase()`", docs, 1)
        @Expect(hits.size, 1)
        @Expect(hits[0].document.documentId, "api")
    }
    @TestCase public func tkr04ChineseSubstringEmojiAndLongUtf8StayWhole(): Unit {
        let docs = ArrayList<CangjieServingDocument>()
        docs.add(bm25Document("other", "这是网络连接故障说明"))
        docs.add(bm25Document("unicode", "这是一段中文字符分类示例🙂，包含中文🙂边界"))
        let chinese = rankKnowledgeAtomHits("中文字符分类", docs, 1)
        @Expect(chinese.size, 1)
        @Expect(chinese[0].document.documentId, "unicode")
        let emoji = rankKnowledgeAtomHits("中文🙂", docs, 1)
        @Expect(emoji.size, 1)
        @Expect(emoji[0].document.documentId, "unicode")
        let longText = String(Array<Rune>(2048, repeat: r'中')) + "🙂"
        let longDocs = ArrayList<CangjieServingDocument>()
        longDocs.add(bm25Document("long", "前置" + longText + "后置"))
        let longHits = rankKnowledgeAtomHits(longText, longDocs, 1)
        @Expect(longHits.size, 1)
        @Expect(longHits[0].document.documentId, "long")
        @Expect(longText.toRuneArray().size, 2049)
    }
    @TestCase public func tkr05RejectedDocumentsCannotPoisonCorpusStatistics(): Unit {
        let docs = bm25Corpus()
        let baseline = rankKnowledgeAtomHits(bm25Query(), docs, 20)
        for (i in 0..100) {
            let rejected = bm25Document("rejected-${i}", "reversible reversible reversible")
            rejected.rejected = true
            docs.add(rejected)
        }
        let observed = rankKnowledgeAtomHits(bm25Query(), docs, 20)
        @Expect(observed.size, baseline.size)
        for (i in 0..baseline.size) {
            @Expect(observed[i].document.documentId, baseline[i].document.documentId)
            @Expect(observed[i].score, baseline[i].score)
        }
    }
    @TestCase public func tkr06BudgetPrefixesAndExistingTieOrderAreStable(): Unit {
        let docs = bm25Corpus()
        let all = rankKnowledgeAtomHits(bm25Query(), docs, 20)
        let zero = rankKnowledgeAtomHits(bm25Query(), docs, 0)
        let five = rankKnowledgeAtomHits(bm25Query(), docs, 5)
        let one = rankKnowledgeAtomHits(bm25Query(), docs, 1)
        @Expect(all.size, 8); @Expect(zero.size, 8); @Expect(five.size, 5); @Expect(one.size, 1)
        @Expect(one[0].document.documentId, all[0].document.documentId)
        for (i in 0..five.size) { @Expect(five[i].document.documentId, all[i].document.documentId) }
        for (i in 0..all.size) { @Expect(zero[i].document.documentId, all[i].document.documentId) }
    }
    @TestCase public func tkr07EmptyAndUnrelatedQueriesDoNotCreateHits(): Unit {
        @Expect(rankKnowledgeAtomHits("", bm25Corpus(), 10).size, 0)
        @Expect(rankKnowledgeAtomHits("[]{}(),.;:", bm25Corpus(), 10).size, 0)
        @Expect(rankKnowledgeAtomHits("sha3 digest", ArrayList<CangjieServingDocument>(), 10).size, 0)
        let docs = ArrayList<CangjieServingDocument>()
        docs.add(bm25Document("unrelated", "network sockets"))
        @Expect(rankKnowledgeAtomHits("sha3 digest", docs, 10).size, 0)
    }
    @TestCase public func tkr08SingleDocumentScoresAreFiniteAndAuditable(): Unit {
        let docs = ArrayList<CangjieServingDocument>()
        docs.add(bm25Document("single", "reversible"))
        let hits = rankKnowledgeAtomHits("reversible", docs, 1)
        @Expect(hits.size, 1)
        @Expect(hits[0].score == hits[0].score && hits[0].score - hits[0].score == 0.0, true)
        @Expect(bm25Specificity(hits[0]) > 0.0, true)
        @Expect(hits[0].rankReason, "knowledge_atom_relevance")
    }
}
