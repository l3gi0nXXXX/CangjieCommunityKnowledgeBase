package cangjie_community_knowledge_base_test

import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*
import stdx.encoding.json.*

@Test
public class CkbStudentAtomCitationTest {
    @TestCase
    public func ac01BlankCitationAtomRemainsTaskEvidence(): Unit {
        let atom = acAtom()
        let pack = acPack(atom)
        @Expect(pack.matchedEvidence.size, 1)
        if (pack.matchedEvidence.size == 1) {
            let evidence = pack.matchedEvidence[0]
            @Expect(evidence.sourceId, atom.sourceId)
            @Expect(evidence.knowledge.contains("get(key)"), true)
            @Expect(evidence.knowledge.contains("map[key] = value"), true)
            @Expect(evidence.citation, "ckb-source://knowledge-atoms/${atom.sourceId}")
            let json = JsonValue.fromStr(cangjieTaskKnowledgePackJson(pack)).asObject()
            let items = json.get("matchedEvidence").getOrThrow().asArray().getItems()
            @Expect(items[0].asObject().get("citation").getOrThrow().asString().getValue(), evidence.citation)
        }
    }

    @TestCase
    public func ac02ExistingCitationRemainsExact(): Unit {
        let atom = acAtom()
        atom.citation = "ckb-source://reviewed/collection/hashmap"
        let records = ArrayList<NormalizedRecord>([atom])
        for (student in [false, true]) {
            let index = buildCangjieServingIndex(records, studentProjection: student)
            @Expect(index.documents[0].citation, atom.citation)
        }
        let pack = acPack(atom)
        @Expect(pack.matchedEvidence.size, 1)
        if (pack.matchedEvidence.size == 1) { @Expect(pack.matchedEvidence[0].citation, atom.citation) }
    }

    @TestCase
    public func ac03ProjectionPreservesStoredAndInternalIdentity(): Unit {
        let atom = acAtom()
        let records = ArrayList<NormalizedRecord>([atom])
        let text = atom.chunk
        let derived = atom.metadata.derivedFrom[0]
        let first = buildCangjieStudentServingProjection(records, "ac-active")
        let second = buildCangjieStudentServingProjection(records, "ac-active")
        let internal = buildCangjieServingIndex(records)
        @Expect(first.valid, true)
        @Expect(first.index.documents[0].citation, "ckb-source://knowledge-atoms/${atom.sourceId}")
        @Expect(first.index.documents[0].citation, second.index.documents[0].citation)
        @Expect(internal.documents[0].citation, "")
        @Expect(first.records[0].citation, "")
        @Expect(atom.citation, "")
        @Expect(atom.metadata.sourceUrl, "")
        @Expect(atom.metadata.derivedFrom[0], derived)
        @Expect(atom.chunk, text)
    }

    @TestCase
    public func ac04FallbackCannotPromoteOtherOrMalformedRecords(): Unit {
        let document = acAtom()
        document.recordKind = CangjieTypedRecordKinds.DOC_SECTION
        document.metadata.sourceSet = CangjieSourceSets.DOCS
        let index = buildCangjieStudentServingProjection(ArrayList<NormalizedRecord>([document]), "ac-active")
        @Expect(index.index.documents[0].citation, "")
        let polluted = acAtom()
        polluted.chunk = "Knowledge: CJ-HUMANEVAL-091 private task identity"
        let blocked = buildCangjieStudentServingProjection(ArrayList<NormalizedRecord>([polluted]), "ac-active")
        @Expect(blocked.valid, false)
        @Expect(blocked.records.size, 0)
        @Expect(blocked.index.documents.size, 0)
    }

    @TestCase
    public func ac05UnicodeEvidenceStaysBoundedAndValidJson(): Unit {
        let atom = acAtom()
        var text = "HashMap 中文🙂 get(key) map[key] = value "
        for (_ in 0..300) { text += "仓颉🙂" }
        atom.chunk = "Knowledge: ${text}\nExample: let values = HashMap<String, Int64>()"
        let pack = acPack(atom)
        @Expect(pack.matchedEvidence.size, 1)
        if (pack.matchedEvidence.size == 1) {
            let evidence = pack.matchedEvidence[0]
            @Expect(evidence.knowledge.size <= 2048, true)
            @Expect(evidence.knowledge.contains("中文🙂"), true)
            @Expect(String.fromUtf8(evidence.knowledge.toArray()), evidence.knowledge)
            let json = JsonValue.fromStr(cangjieTaskKnowledgePackJson(pack)).asObject()
            @Expect(json.get("matchedEvidence").getOrThrow().asArray().getItems().size, 1)
        }
    }
}

private func acAtom(): NormalizedRecord {
    let atom = r3AtomRecord("knowledge-atom-public-map", "Knowledge: HashMap: map[key] = value inserts a value; get(key) returns an Option.\nExample: values[\"key\"] = 3; values.get(\"key\")")
    atom.citation = ""
    atom.metadata.sourceUrl = ""
    atom
}

private func acPack(atom: NormalizedRecord): CangjieTaskKnowledgePack {
    let kb = newOfflineKnowledgeBase()
    kb.stageCandidateRecords("ac-candidate", ArrayList<NormalizedRecord>([atom]))
    _ = kb.promoteCandidateToActive("ac-active")
    let request = CangjieTaskKnowledgeRequest()
    request.taskId = "generic-map-api-probe"
    request.benchmark = "independent-diagnostic"
    request.taskText = "Use a HashMap for insertion, updating values and optional lookup."
    request.expectedKnowledgeTags.add("HashMap")
    request.budget = 10
    request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.ALL)
    CangjieCapabilityService(kb).taskKnowledgePack(request)
}
