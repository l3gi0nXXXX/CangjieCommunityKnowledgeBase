package cangjie_community_knowledge_base_test

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import stdx.encoding.json.*

@Test
public class CangjieCapabilityContractTest {
    private func service(name: String): CkbCommandLoopService {
        CkbCommandLoopService(CkbRuntimeConfig(), FileKnowledgeStore("target/${name}"))
    }

    private func request(): CangjieTaskKnowledgeRequest {
        let req = CangjieTaskKnowledgeRequest()
        req.taskId = "CJ-HUMANEVAL-000"
        req.benchmark = "Cangjie-HumanEval"
        req.taskText = "Implement an ArrayList helper."
        req.signature = "func solve(xs: ArrayList<Int64>): Int64"
        req.imports.add("std.collection.ArrayList")
        req.expectedKnowledgeTags.add("ArrayList")
        req.expectedKnowledgeTags.add("symbol")
        req.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: "stdx", sourceRef: "release-1.0.0", versionPolicy: "exact")
        req
    }

    @TestCase
    public func p1Pos001TaskKnowledgePackDoesNotPretendCoverageWithoutEvidence(): Unit {
        let pack = this.service("p1-pos-001").cangjieTaskKnowledgePack(this.request())

        @Expect(pack.versionResolution.ok, true)
        @Expect(pack.versionResolution.versionPolicy, "exact")
        @Expect(pack.queryPlan.size > 0, true)
        @Expect(pack.coverage.requiredCount, 2)
        @Expect(pack.coverage.coveragePass, false)
        @Expect(pack.degraded, true)
        @Expect(pack.notes.contains("task_knowledge_contract_skeleton"), false)
    }

    @TestCase
    public func f3Ut001TaskKnowledgePackUsesEvidenceAndCoversRequiredKnowledge(): Unit {
        let service = CangjieCapabilityService(f3EvidenceKnowledgeBase())
        let pack = service.taskKnowledgePack(f3EvidenceRequest())

        @Expect(pack.coverage.requiredCount, 3)
        @Expect(pack.coverage.coveredCount, 3)
        @Expect(pack.coverage.coveragePass, true)
        @Expect(pack.requiredKnowledge[0].status, "covered")
        @Expect(pack.citations.size > 0, true)
        @Expect(pack.evidenceHash != "", true)
        @Expect(pack.negativeRules.size > 0, true)
        @Expect(pack.notes.contains("task_knowledge_contract_skeleton"), false)
    }

    @TestCase
    public func f3Bnd001UnknownExpectedKnowledgeTagIsMissingNotPlanned(): Unit {
        let service = CangjieCapabilityService(f3EvidenceKnowledgeBase())
        let req = f3EvidenceRequest()
        req.expectedKnowledgeTags = ArrayList<String>()
        req.expectedKnowledgeTags.add("unknown-metaprogramming-tag")

        let coverage = service.knowledgeCoverage(req)

        @Expect(coverage.requiredCount, 1)
        @Expect(coverage.required[0].status, "missing")
        @Expect(coverage.required[0].status == "planned", false)
        @Expect(coverage.coveragePass, false)
    }

    @TestCase
    public func f3Pos001CompileDiagnoseMapsCompilerOutputToEvidence(): Unit {
        let service = CangjieCapabilityService(f3EvidenceKnowledgeBase())
        let pack = service.compileDiagnoseV2("main() {\n    let xs = ArrayList<Int64>()\n    xs.append(1)\n}", "error: import std.collection not found; unresolved symbol append", context: "ArrayList add", targetVersion: "1.0.0", budget: 5)

        @Expect(pack.coverage.coveragePass, true)
        @Expect(pack.coverage.coveredCount >= 3, true)
        @Expect(pack.negativeRules.size > 0, true)
        @Expect(f3HasOfficialCitation(pack), true)
    }

    @TestCase
    public func f3Neg001VersionMismatchReturnsDegradedTaskPack(): Unit {
        let service = CangjieCapabilityService(f3VersionMismatchKnowledgeBase())
        let pack = service.taskKnowledgePack(f3EvidenceRequest())

        @Expect(pack.degraded, true)
        @Expect(pack.coverage.coveragePass, false)
        @Expect(pack.diagnostics.contains("target_version_evidence_missing"), true)
        @Expect(pack.evidenceHash, "")
    }

    @TestCase
    public func p1Neg001EmptyTaskAndSignatureIsRejectedByValidator(): Unit {
        let req = CangjieTaskKnowledgeRequest()

        @Expect(validateCangjieTaskKnowledgeRequest(req), "task_or_signature_required")
    }

    @TestCase
    public func p1Neg002MissingExactRefDegradesTaskPack(): Unit {
        let req = this.request()
        req.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: "stdx", sourceRef: "missing-release", versionPolicy: "exact")
        let pack = this.service("p1-neg-002").cangjieTaskKnowledgePack(req)

        @Expect(pack.versionResolution.ok, false)
        @Expect(pack.versionResolution.diagnostic, "exact_source_ref_not_resolved")
        @Expect(pack.degraded, true)
        @Expect(pack.coverage.coveragePass, false)
        @Expect(pack.diagnostics.contains("exact_source_ref_not_resolved"), true)
    }

    @TestCase
    public func p1Bnd001OversizedStarterCodeIsTruncatedDiagnosticOnly(): Unit {
        let req = this.request()
        var text = ""
        for (_ in 0..(CangjieCapabilityLimits.MAX_TEXT_CHARS + 8)) {
            text += "x"
        }
        req.starterCodeExcerpt = text
        let pack = this.service("p1-bnd-001").cangjieTaskKnowledgePack(req)

        @Expect(pack.truncated, true)
        @Expect(pack.diagnostics.contains("starter_code_excerpt_truncated"), true)
        @Expect(pack.versionResolution.ok, true)
    }

    @TestCase
    public func p1Pos002LegacyKnowledgePackStillCallableButMarkedDegraded(): Unit {
        let pack = this.service("p1-pos-002").cangjieKnowledgePack("ArrayList usage", targetVersion: "1.0.0", budget: 1)

        @Expect(pack.queryId.startsWith("cangjie-"), true)
        @Expect(pack.notes.contains("legacy_endpoint_degraded"), true)
        @Expect(pack.degraded, true)
    }

    @TestCase
    public func p6Ut001ExactSymbolHelperReturnsHitAndExactMiss(): Unit {
        let kb = p6ExactLookupKnowledgeBase()

        let hit = cangjieExactSymbolLookup(kb, "ArrayList.add", sourceSet: CangjieSourceSets.STD, targetVersion: "1.0.0")
        let miss = cangjieExactSymbolLookup(kb, "ArrayList.removeAll", sourceSet: CangjieSourceSets.STD, targetVersion: "1.0.0")

        @Expect(hit.degraded, false)
        @Expect(hit.records.size, 1)
        @Expect(hit.records[0].metadata.symbol, "ArrayList.add")
        @Expect(miss.degraded, true)
        @Expect(miss.records.size, 0)
        @Expect(miss.fallbackReason, "exact_miss")
    }

    @TestCase
    public func p6Bnd001ExactSymbolDoesNotCrossTargetVersionOrSourceSet(): Unit {
        let kb = p6ExactLookupKnowledgeBase()

        let std10 = cangjieExactSymbolLookup(kb, "ArrayList.add", sourceSet: CangjieSourceSets.STD, targetVersion: "1.0.0")
        let stdx20 = cangjieExactSymbolLookup(kb, "ArrayList.add", sourceSet: CangjieSourceSets.STDX, targetVersion: "2.0.0")
        let wrongVersion = cangjieExactSymbolLookup(kb, "ArrayList.add", sourceSet: CangjieSourceSets.STD, targetVersion: "2.0.0")

        @Expect(std10.records.size, 1)
        @Expect(std10.records[0].metadata.sourceSet, CangjieSourceSets.STD)
        @Expect(std10.records[0].metadata.targetVersion, "1.0.0")
        @Expect(stdx20.records.size, 1)
        @Expect(stdx20.records[0].metadata.sourceSet, CangjieSourceSets.STDX)
        @Expect(stdx20.records[0].metadata.targetVersion, "2.0.0")
        @Expect(wrongVersion.degraded, true)
        @Expect(wrongVersion.records.size, 0)
    }

    @TestCase
    public func p6Pos001CapabilityEndpointsReturnExactNonDegradedPacks(): Unit {
        let service = CangjieCapabilityService(p6ExactLookupKnowledgeBase())

        let symbol = service.symbolLookup("ArrayList.add", sourceSet: CangjieSourceSets.STD, targetVersion: "1.0.0")
        let section = service.docSection("docs/dev-guide/arrays.md#0-array-section", targetVersion: "1.0.0")
        let tool = service.toolManual("cjpm", command: "test", targetVersion: "1.0.0")

        @Expect(symbol.degraded, false)
        @Expect(symbol.notes.contains("exact_symbol_lookup_endpoint"), true)
        @Expect(symbol.notes.contains("exact_hit"), true)
        @Expect(symbol.apiItems.size, 1)
        @Expect(symbol.apiItems[0].symbol, "ArrayList.add")
        @Expect(section.degraded, false)
        @Expect(section.notes.contains("exact_doc_section_endpoint"), true)
        @Expect(section.items.size, 1)
        @Expect(section.items[0].kind, "doc_section")
        @Expect(tool.degraded, false)
        @Expect(tool.notes.contains("exact_tool_manual_endpoint"), true)
        @Expect(tool.items.size, 1)
        @Expect(tool.items[0].content.contains("cjpm test"), true)
    }

    @TestCase
    public func p6Neg001UnknownToolCommandReturnsMissWithoutUnrelatedDocs(): Unit {
        let service = CangjieCapabilityService(p6ExactLookupKnowledgeBase())

        let pack = service.toolManual("cjpm", command: "publish", targetVersion: "1.0.0")

        @Expect(pack.degraded, true)
        @Expect(pack.notes.contains("exact_miss"), true)
        @Expect(pack.items.size, 0)
        @Expect(pack.apiItems.size, 0)
        @Expect(pack.citations.size, 0)
    }

    @TestCase
    public func f7E2e001TaskKnowledgePackUsesAnonymousKnowledgeAtom(): Unit {
        let atom = r3AtomRecord("knowledge-atom-arraylist", "Knowledge: ArrayList.add appends one value.\nExample: values.add(1)")
        atom.metadata.symbol = "KI-02:G-ARRAYLIST"
        let service = CangjieCapabilityService(c145pKnowledgeBase([atom]))
        let request = CangjieTaskKnowledgeRequest()
        request.taskId = "CJ-HUMANEVAL-777"
        request.benchmark = "Cangjie-HumanEval"
        request.taskText = "Implement ArrayList helper."
        request.compilerOutput = "compile_error"
        request.expectedKnowledgeTags.add("G-ARRAYLIST")
        request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.ALL)

        let pack = service.taskKnowledgePack(request)

        @Expect(f7HasQueryKind(pack, "benchmark_gap_lookup"), false)
        @Expect(pack.coverage.coveragePass, true)
        @Expect(pack.requiredKnowledge[0].status, "covered")
        @Expect(pack.requiredKnowledge[0].reason, "evidence_hit")
        @Expect(pack.citations.size > 0, true)
        @Expect(pack.notes.contains("benchmark_gap_evidence_hit"), false)
        @Expect(pack.matchedEvidence.size, 1)
        @Expect(pack.matchedEvidence[0].sourceId.startsWith("knowledge-atom-"), true)
    }

    @TestCase
    public func multilineAtomPreservesKnowledgeAndExampleInJson(): Unit {
        let knowledge = "排序🙂 sort\n保留 Knowledge: 字样"
        let example = "import std.collection.*\nimport std.sort.*\n\nmain() {\n    // Example: 中文🙂\n    let xs = ArrayList<Int64>([2, 1])\n    sort(xs)\n}"
        let chunk = "Knowledge: ${knowledge}\nExample: ${example}".replace("\n", "\r\n")
        let atom = r3AtomRecord("knowledge-atom-sort", chunk)
        @Expect(cangjieStudentRecordDiagnostic(atom).ok, true)
        let pack = c145pGapPack([atom], "generic", "sorting", 1, taskText: "sort ArrayList")
        let matched = JsonValue.fromStr(cangjieTaskKnowledgePackJson(pack)).asObject()
            .get("matchedEvidence").getOrThrow().asArray().getItems()
        @Assert(matched.size, 1)
        let evidence = matched[0].asObject()
        @Expect(evidence.get("knowledge").getOrThrow().asString().getValue(), knowledge)
        @Expect(evidence.get("example").getOrThrow().asString().getValue(), example)
    }

    @TestCase
    public func multilineAtomRejectsAmbiguousOrUnsafeContinuation(): Unit {
        let longText = c145pRepeat("中文🙂", 1400)
        for (chunk in ["Example: early\nKnowledge: later", "Knowledge: a\nKnowledge: b",
            "Knowledge: a\nExample: b\n  Example: c", "Knowledge: a\nExample: b\n${longText}",
            "Knowledge: a\nExample: b\nhidden_test", "Knowledge: a\ncanonical_solution\nExample: b"]) {
            @Expect(cangjieStudentRecordDiagnostic(r3AtomRecord("knowledge-atom-invalid", chunk)).ok, false)
        }
    }

    // R3: anonymous atoms are selected by semantic evidence, not benchmark identity.
    @TestCase
    public func c145pAnonymousAtomIsStableFirstAndModelReadable(): Unit {
        let atom = r3AtomRecord("knowledge-atom-digit-rune", "Knowledge: 累加每个数的十进制各位绝对值🙂；负号不参与求和。\nExample: 输入 -12，结果为 3。")
        atom.metadata.symbol = "KI-02:G-DIGIT-RUNE"
        let first = c145pGapPack([atom], "Cangjie-HumanEval", "CJ-HUMANEVAL-145", 1, taskText: "十进制各位绝对值")
        let reversed = c145pGapPack([atom], "Other-Benchmark", "CJ-HUMANEVAL-014", 1, taskText: "十进制各位绝对值")

        @Expect(first.coverage.coveragePass, true)
        @Expect(first.citations.size, 1)
        @Expect(first.citations[0].sourceId, "knowledge-atom-digit-rune")
        @Expect(reversed.citations[0].sourceId, first.citations[0].sourceId)
        let json = cangjieTaskKnowledgePackJson(first)
        let matched = JsonValue.fromStr(json).asObject().get("matchedEvidence").getOrThrow().asArray().getItems()
        @Expect(matched.size, 1)
        @Expect(matched[0].asObject().get("knowledge").getOrThrow().asString().getValue().contains("十进制各位绝对值🙂"), true)
        @Expect(first.examples.size, 0)
    }

    @TestCase
    public func c145pTaskIdentityDoesNotSelectEvidenceAndBodyBindsHash(): Unit {
        let firstAtom = r3AtomRecord("knowledge-atom-body", "Knowledge: body-v1 general rune guidance")
        let changedAtom = r3AtomRecord("knowledge-atom-body", "Knowledge: body-v2 general rune guidance")
        let exactPack = c145pGapPack([firstAtom], "Cangjie-HumanEval", "CJ-HUMANEVAL-145", 1, taskText: "general rune guidance")
        let changedPack = c145pGapPack([changedAtom], "Cangjie-HumanEval", "CJ-HUMANEVAL-145", 1, taskText: "general rune guidance")
        let case14 = c145pGapPack([firstAtom], "Cangjie-HumanEval", "CJ-HUMANEVAL-014", 1, taskText: "general rune guidance")
        let wrongBenchmark = c145pGapPack([firstAtom], "Other-Benchmark", "CJ-HUMANEVAL-145", 1, taskText: "general rune guidance")

        @Expect(exactPack.evidenceHash != changedPack.evidenceHash, true)
        @Expect(case14.evidenceHash, exactPack.evidenceHash)
        @Expect(wrongBenchmark.evidenceHash, exactPack.evidenceHash)
        @Expect(case14.citations[0].sourceId, exactPack.citations[0].sourceId)
        @Expect(wrongBenchmark.citations[0].sourceId, exactPack.citations[0].sourceId)
    }

    @TestCase
    public func c145pAnonymousAtomUtf8BoundedJsonPreservesLegacyExamples(): Unit {
        let longText = c145pRepeat("中文🙂", 1000)
        let atom = r3AtomRecord("knowledge-atom-long-rune", "Knowledge: ${longText}")
        let pack = c145pGapPack([atom], "Cangjie-HumanEval", "CJ-HUMANEVAL-145", 1, taskText: "中文 Rune")
        let json = cangjieTaskKnowledgePackJson(pack)
        let matched = JsonValue.fromStr(json).asObject().get("matchedEvidence").getOrThrow().asArray().getItems()[0].asObject()
        let knowledge = matched.get("knowledge").getOrThrow().asString().getValue()
        @Expect(pack.coverage.coveragePass, true)
        @Expect(pack.citations[0].citation.startsWith("teacher-empirical://candidate/"), true)
        @Expect(knowledge.toRuneArray().size < longText.toRuneArray().size, true)
        @Expect(knowledge.contains("中文🙂"), true)

        let historical = CangjieCapabilityService(f3EvidenceKnowledgeBase()).examples("ArrayList.add", targetVersion: "1.0.0")
        @Expect(historical.examples.size > 0, true)
        @Expect(historical.examples[0].code != "", true)
    }

    @TestCase
    public func r7Pos002TaskPackRetrievesRelevantAtomAfterTenGenericDocuments(): Unit {
        let records = ArrayList<NormalizedRecord>()
        for (i in 0..10) {
            records.add(r7CrowdingDocRecord("r7-generic-${i}",
                "md5 string option helper documentation"))
        }
        let atom = r3AtomRecord("knowledge-atom-md5-uint32",
            "Knowledge: md5 UInt32 wrap and rotate use modulo 4294967296.\nExample: rotate the wrapped UInt32 value.")
        records.add(atom)

        let pack = c145pGapPack(records.toArray(), "Synthetic-Digest", "TASK-001", 10,
            taskText: "Compute an md5 string digest and return an Option.")

        @Expect(pack.matchedEvidence.size, 1)
        if (pack.matchedEvidence.size > 0) {
            @Expect(pack.matchedEvidence[0].sourceId, atom.sourceId)
            @Expect(pack.matchedEvidence[0].knowledge.contains("UInt32 wrap"), true)
        }
    }

    @TestCase
    public func r7Neg003RestrictedDocsRequestDoesNotReadKnowledgeAtomLane(): Unit {
        let records = ArrayList<NormalizedRecord>()
        records.add(r7CrowdingDocRecord("r7-doc-only", "md5 string option documentation"))
        records.add(r3AtomRecord("knowledge-atom-md5-private-lane",
            "Knowledge: md5 UInt32 wrap and rotate."))
        let kb = c145pKnowledgeBase(records.toArray())
        let request = CangjieTaskKnowledgeRequest()
        request.taskId = "TASK-002"
        request.benchmark = "Synthetic-Digest"
        request.taskText = "Compute an md5 string digest."
        request.budget = 10
        request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0",
            sourceSet: CangjieSourceSets.DOCS)

        let pack = CangjieCapabilityService(kb).taskKnowledgePack(request)

        @Expect(pack.citations.size > 0, true)
        @Expect(pack.matchedEvidence.size, 0)
    }

    @TestCase
    public func r7Bnd002KnowledgeAtomLaneDoesNotCrossTargetVersion(): Unit {
        let records = ArrayList<NormalizedRecord>()
        records.add(r7CrowdingDocRecord("r7-target-doc", "md5 digest documentation"))
        let otherVersion = r3AtomRecord("knowledge-atom-md5-v2",
            "Knowledge: md5 digest UInt32 rotate.")
        otherVersion.metadata.targetVersion = "2.0.0"
        records.add(otherVersion)

        let pack = c145pGapPack(records.toArray(), "Synthetic-Digest", "TASK-003", 10,
            taskText: "Compute an md5 digest.")

        @Expect(pack.citations.size > 0, true)
        @Expect(pack.matchedEvidence.size, 0)
    }

    // T-R7-PACK-UT/BND/POS: budget applies to the aggregated task pack, atom
    // notes identify atoms only, and a model-facing response stays inline-sized.
    @TestCase
    public func r7TaskPackGlobalBudgetPreservesAtomAndRequiredEvidence(): Unit {
        let records = ArrayList<NormalizedRecord>()
        let longExample = "```cangjie\n" + c145pRepeat("let 文本🙂 = \"value\"\n", 80) + "```"
        for (i in 0..10) {
            records.add(r7CrowdingDocRecord("r7-budget-doc-${i}",
                "String Option digest documentation ${longExample}"))
        }
        records.add(r3AtomRecord("knowledge-atom-r7-budget",
            "Knowledge: String.toArray returns UTF-8 bytes for digest input.\nExample: let bytes = text.toArray()"))
        let request = CangjieTaskKnowledgeRequest()
        request.taskId = "TASK-BUDGET"
        request.benchmark = "Synthetic-Digest"
        request.taskText = "Compute a String digest and return an Option."
        request.expectedKnowledgeTags.add("String")
        request.expectedKnowledgeTags.add("Option")
        request.budget = 10
        request.responseMode = "evidence"
        request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0",
            sourceSet: CangjieSourceSets.ALL)

        let pack = CangjieCapabilityService(c145pKnowledgeBase(records.toArray())).taskKnowledgePack(request)
        let json = cangjieTaskKnowledgePackJson(pack)
        var atomNotes: Int64 = 0
        for (note in pack.notes) {
            if (note.startsWith("atom_id:")) { atomNotes += 1 }
        }

        @Expect(pack.coverage.coveragePass, true)
        @Expect(pack.citations.size <= request.budget, true)
        @Expect(pack.examples.size <= CangjieCapabilityLimits.DEFAULT_EXAMPLE_LIMIT, true)
        @Expect(pack.matchedEvidence.size > 0, true)
        @Expect(atomNotes, pack.matchedEvidence.size)
        @Expect(json.size < 30000, true)
    }

    // T-R7-PACK-NEG: an exhausted aggregate budget must not claim that
    // undelivered required evidence was covered.
    @TestCase
    public func r7TaskPackBudgetExhaustionFailsCoverageClosed(): Unit {
        let records = ArrayList<NormalizedRecord>()
        records.add(r7CrowdingDocRecord("r7-budget-one", "String documentation"))
        records.add(r7CrowdingDocRecord("r7-budget-two", "Option documentation"))
        let request = CangjieTaskKnowledgeRequest()
        request.taskId = "TASK-BUDGET-NEG"
        request.taskText = "Use String and Option."
        request.expectedKnowledgeTags.add("String")
        request.expectedKnowledgeTags.add("Option")
        request.budget = 1
        request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0",
            sourceSet: CangjieSourceSets.ALL)

        let pack = CangjieCapabilityService(c145pKnowledgeBase(records.toArray())).taskKnowledgePack(request)

        @Expect(pack.citations.size, 1)
        @Expect(pack.coverage.coveragePass, false)
        @Expect(pack.coverage.missingCount > 0, true)
        @Expect(pack.degraded, true)
    }

    @TestCase
    public func f3Ut002ExamplesExposeUnknownCompileStatusAndProvenance(): Unit {
        let service = CangjieCapabilityService(f3EvidenceKnowledgeBase())

        let pack = service.examples("ArrayList.add", targetVersion: "1.0.0")

        @Expect(pack.examples.size > 0, true)
        @Expect(pack.examples[0].compileStatus, "unknown")
        @Expect(pack.examples[0].provenance != "", true)
        @Expect(pack.degraded, true)
    }

    @TestCase
    public func r3Neg004CapabilityRenderingCannotReturnAuthorityRecord(): Unit {
        let leaked = c145pGapRecord("Cangjie-HumanEval", "CJ-HUMANEVAL-145", "authority", "Task: private benchmark fragment\nVisible tests: sample")
        let service = CangjieCapabilityService(c145pKnowledgeBase([leaked]))

        let pack = service.syntaxQuery("private benchmark fragment", targetVersion: "1.0.0", budget: 3)

        @Expect(pack.items.size, 0)
        @Expect(pack.apiItems.size, 0)
        @Expect(pack.examples.size, 0)
        @Expect(pack.citations.size, 0)
    }
}

public func f3EvidenceRequest(): CangjieTaskKnowledgeRequest {
    let req = CangjieTaskKnowledgeRequest()
    req.taskId = "F3-UT-01"
    req.benchmark = "Cangjie-HumanEval"
    req.taskText = "Use ArrayList.add, String.contains, and avoid append antipatterns."
    req.signature = "func solve(xs: ArrayList<String>, needle: String): Bool"
    req.imports.add("std.collection.ArrayList")
    req.expectedKnowledgeTags.add("ArrayList.add")
    req.expectedKnowledgeTags.add("String.contains")
    req.expectedKnowledgeTags.add("negative rule")
    req.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.ALL, sourceRef: "release-1.0.0", versionPolicy: "exact")
    req
}

public func f3EvidenceKnowledgeBase(): KnowledgeBase {
    let kb = newOfflineKnowledgeBase()
    let records = ArrayList<CangjieTypedRecord>()
    records.add(f3SymbolRecord("f3-arraylist-add", "ArrayList.add", "std.collection", "import std.collection.*", "public func add(value: T): Unit"))
    records.add(f3SymbolRecord("f3-string-contains", "String.contains", "std.core", "", "public func contains(pattern: String): Bool"))
    records.add(f3DocRecord())
    kb.loadFirstInitializationTypedRecords(records, "f3-evidence-candidate")
    _ = kb.promoteFirstInitializationCandidate("f3-evidence-active")
    kb
}

public func f3VersionMismatchKnowledgeBase(): KnowledgeBase {
    let kb = newOfflineKnowledgeBase()
    let records = ArrayList<CangjieTypedRecord>()
    let record = f3SymbolRecord("f3-arraylist-add-v2", "ArrayList.add", "std.collection", "import std.collection.*", "public func add(value: T): Unit")
    record.targetVersion = "2.0.0"
    record.sourceRef = "release-2.0.0"
    record.versionResolutionId = "cangjie-2.0.0-std-release-2.0.0"
    records.add(record)
    kb.loadFirstInitializationTypedRecords(records, "f3-version-mismatch-candidate")
    _ = kb.promoteFirstInitializationCandidate("f3-version-mismatch-active")
    kb
}

private func f3SymbolRecord(sourceId: String, symbol: String, module: String, importLine: String, signature: String): CangjieTypedRecord {
    let record = CangjieTypedRecord()
    record.recordKind = CangjieTypedRecordKinds.SYMBOL_CARD
    record.sourceId = sourceId
    record.title = "Symbol: ${symbol}"
    record.content = "symbolKey=${symbol}\nmodule=${module}\nimportLine=${importLine}\nsignature=${signature}\navailability=stable\n```cangjie\n${importLine}\nlet xs = ArrayList<Int64>()\nxs.add(1)\n```"
    record.citation = "Cangjie/std@release-1.0.0:src/${symbol}.cj#${symbol}"
    record.sourceSet = CangjieSourceSets.STD
    record.sourceFamily = "stdlib"
    record.path = "src/${symbol}.cj"
    record.symbol = symbol
    record.sectionId = "${module}#${symbol}"
    record.targetVersion = "1.0.0"
    record.sourceRef = "release-1.0.0"
    record.versionResolutionId = "cangjie-1.0.0-std-release-1.0.0"
    record.trustLevel = TrustLevels.OFFICIAL
    record.reviewState = ReviewStates.TRUSTED
    record
}

private func f3DocRecord(): CangjieTypedRecord {
    let record = CangjieTypedRecord()
    record.recordKind = CangjieTypedRecordKinds.DOC_SECTION
    record.sourceId = "f3-doc-arraylist"
    record.title = "ArrayList and import syntax"
    record.content = "Import std.collection.* before using ArrayList. ArrayList.add appends values. String.contains checks substrings. Do not use .append(...); use ArrayList.add(...)."
    record.citation = "docs.cangjie-lang.cn/docs/1.0.0/std/collection/arraylist#add"
    record.sourceSet = CangjieSourceSets.DOCS
    record.sourceFamily = "docs"
    record.path = "docs/dev-guide/arraylist.md"
    record.heading = "ArrayList"
    record.sectionId = "docs/dev-guide/arraylist.md#arraylist"
    record.targetVersion = "1.0.0"
    record.sourceRef = "release-1.0.0"
    record.versionResolutionId = "cangjie-1.0.0-docs-release-1.0.0"
    record.trustLevel = TrustLevels.OFFICIAL
    record.reviewState = ReviewStates.TRUSTED
    record
}

private func f3HasOfficialCitation(pack: CangjieTaskKnowledgePack): Bool {
    for (citation in pack.citations) {
        if (citation.citation.contains("Cangjie/std@") || citation.citation.contains("docs.cangjie-lang.cn")) {
            return true
        }
    }
    false
}

public func p6ExactLookupKnowledgeBase(): KnowledgeBase {
    let kb = newOfflineKnowledgeBase()
    let records = ArrayList<CangjieTypedRecord>()
    records.add(p6ExactSymbolRecord("ArrayList.add", "std.collection", CangjieSourceSets.STD, "1.0.0"))
    records.add(p6ExactSymbolRecord("ArrayList.add", "stdx.collection", CangjieSourceSets.STDX, "2.0.0"))
    records.add(p6ExactDocRecord())
    records.add(p6ExactToolRecord())
    kb.loadFirstInitializationTypedRecords(records, "p6-exact-candidate")
    _ = kb.promoteFirstInitializationCandidate("p6-exact-active")
    kb
}

public func p6PersistExactLookupStore(name: String): FileKnowledgeStore {
    let store = FileKnowledgeStore("target/${name}")
    let kb = p6ExactLookupKnowledgeBase()
    kb.persistActiveSnapshot(store)
    store
}

public func f7CuratedGapKnowledgeBase(): KnowledgeBase {
    c145pKnowledgeBase([r3AtomRecord("knowledge-atom-arraylist", "Knowledge: ArrayList.add appends one value.")])
}

private func f7HasQueryKind(pack: CangjieTaskKnowledgePack, kind: String): Bool {
    for (item in pack.queryPlan) {
        if (item.queryKind == kind) {
            return true
        }
    }
    false
}

private func c145pGapRecord(benchmark: String, taskId: String, suffix: String, content: String, citation!: String = "teacher-empirical://candidate/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"): NormalizedRecord {
    let record = NormalizedRecord()
    record.sourceId = "curated-gap-${suffix}"
    record.recordKind = CangjieTypedRecordKinds.EVAL_SUPPORT
    record.title = "HumanEval gap ${taskId}"
    record.chunk = content + "\nTask: fixture\nMissing knowledge: G-CASE"
    record.citation = citation
    record.metadata.sourceId = record.sourceId
    record.metadata.sourceType = SourceTypes.DERIVED
    record.metadata.sourceSet = CangjieSourceSets.EVAL_SUPPORT
    record.metadata.path = "visible-benchmark/${benchmark}/${taskId}/KI-02"
    record.metadata.symbol = "KI-02:G-CASE"
    record.metadata.targetVersion = "1.0.0"
    record.metadata.versionResolutionId = "cangjie-1.0.0-eval-support-curated"
    record.metadata.trustLevel = TrustLevels.OFFICIAL
    record.metadata.reviewState = ReviewStates.REVIEWED
    record
}

private func c145pKnowledgeBase(records: Array<NormalizedRecord>): KnowledgeBase {
    let kb = newOfflineKnowledgeBase()
    let staged = ArrayList<NormalizedRecord>()
    for (record in records) { staged.add(record) }
    kb.stageCandidateRecords("c145p-candidate", staged)
    _ = kb.promoteCandidateToActive("c145p-active")
    kb
}

private func c145pGapPack(records: Array<NormalizedRecord>, benchmark: String, taskId: String, budget: Int64, taskText!: String = "fixture task"): CangjieTaskKnowledgePack {
    let kb = c145pKnowledgeBase(records)
    let request = CangjieTaskKnowledgeRequest()
    request.taskId = taskId
    request.benchmark = benchmark
    request.taskText = taskText
    request.budget = budget
    request.versionSelector = cangjieVersionSelector(targetVersion: "1.0.0", sourceSet: CangjieSourceSets.ALL)
    CangjieCapabilityService(kb).taskKnowledgePack(request)
}

private func c145pRepeat(value: String, count: Int64): String {
    let out = StringBuilder()
    for (_ in 0..count) { out.append(value) }
    out.toString()
}

private func r7CrowdingDocRecord(sourceId: String, chunk: String): NormalizedRecord {
    let record = NormalizedRecord()
    record.sourceId = sourceId
    record.recordKind = CangjieTypedRecordKinds.DOC_SECTION
    record.title = "Generic digest documentation"
    record.chunk = chunk
    record.citation = "https://docs.cangjie-lang.cn/docs/1.0.0/${sourceId}"
    record.metadata.sourceId = sourceId
    record.metadata.sourceType = SourceTypes.DOC
    record.metadata.sourceSet = CangjieSourceSets.DOCS
    record.metadata.path = "docs/${sourceId}.md"
    record.metadata.targetVersion = "1.0.0"
    record.metadata.versionResolutionId = "cangjie-1.0.0-docs-r7"
    record.metadata.trustLevel = TrustLevels.OFFICIAL
    record.metadata.reviewState = ReviewStates.TRUSTED
    record
}

private func p6ExactSymbolRecord(symbol: String, module: String, sourceSet: String, targetVersion: String): CangjieTypedRecord {
    let record = CangjieTypedRecord()
    record.recordKind = CangjieTypedRecordKinds.SYMBOL_CARD
    record.sourceId = "p6-symbol-${sourceSet}-${targetVersion.replace(".", "-")}"
    record.title = "Symbol: ${symbol}"
    record.content = "symbolKey=${symbol}\nmodule=${module}\nimportLine=import ${module}.*\nsignature=public func ${symbol.split(".")[1]}(value: Int64): Unit\navailability=stable"
    record.citation = "Cangjie/${sourceSet}@release-${targetVersion}:src/${symbol}.cj#${symbol}"
    record.sourceSet = sourceSet
    record.sourceFamily = if (sourceSet == CangjieSourceSets.STDX) { "stdx" } else { "stdlib" }
    record.path = "src/${symbol}.cj"
    record.symbol = symbol
    record.sectionId = "${module}#${symbol}"
    record.targetVersion = targetVersion
    record.sourceRef = "release-${targetVersion}"
    record.versionResolutionId = "cangjie-${targetVersion}-${sourceSet}-release-${targetVersion}"
    record.trustLevel = TrustLevels.OFFICIAL
    record.reviewState = ReviewStates.TRUSTED
    record
}

private func p6ExactDocRecord(): CangjieTypedRecord {
    let record = CangjieTypedRecord()
    record.recordKind = CangjieTypedRecordKinds.DOC_SECTION
    record.sourceId = "p6-doc-array-section"
    record.title = "Arrays (docs/dev-guide/arrays.md)"
    record.content = "ArrayList.add appends one value and keeps insertion order."
    record.path = "docs/dev-guide/arrays.md"
    record.heading = "Arrays"
    record.sectionId = "docs/dev-guide/arrays.md#0-array-section"
    record.citation = "docs/dev-guide/arrays.md@release-1.0.0#docs/dev-guide/arrays.md#0-array-section"
    record.sourceSet = CangjieSourceSets.DOCS
    record.sourceFamily = "docs"
    record.targetVersion = "1.0.0"
    record.sourceRef = "release-1.0.0"
    record.versionResolutionId = "cangjie-1.0.0-docs-release-1.0.0"
    record.trustLevel = TrustLevels.OFFICIAL
    record.reviewState = ReviewStates.TRUSTED
    record
}

private func p6ExactToolRecord(): CangjieTypedRecord {
    let record = CangjieTypedRecord()
    record.recordKind = CangjieTypedRecordKinds.TOOL_MANUAL
    record.sourceId = "p6-tool-cjpm-test"
    record.title = "Tool manual: cjpm test"
    record.content = "Use cjpm test to run Cangjie package tests."
    record.path = "docs/tools/cjpm_manual.md"
    record.heading = "cjpm test"
    record.sectionId = "docs/tools/cjpm_manual.md#cjpm-test"
    record.citation = "docs/tools/cjpm_manual.md@release-1.0.0#cjpm-test"
    record.sourceSet = CangjieSourceSets.TOOLS
    record.sourceFamily = "tools"
    record.toolName = "cjpm"
    record.command = "test"
    record.targetVersion = "1.0.0"
    record.sourceRef = "release-1.0.0"
    record.versionResolutionId = "cangjie-1.0.0-tools-release-1.0.0"
    record.trustLevel = TrustLevels.OFFICIAL
    record.reviewState = ReviewStates.TRUSTED
    record
}
