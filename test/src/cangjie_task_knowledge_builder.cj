package cangjie_community_knowledge_base_test

import std.collection.ArrayList

public func buildCangjieTaskKnowledgePackFromEvidence(kb: KnowledgeBase, request: CangjieTaskKnowledgeRequest, manifest: CangjieVersionManifest): CangjieTaskKnowledgePack {
    let originalStarterSize = request.starterCodeExcerpt.size
    let sanitized = sanitizeCangjieTaskKnowledgeRequest(request)
    let status = kb.status()
    let pack = CangjieTaskKnowledgePack()
    let validation = validateCangjieTaskKnowledgeRequest(sanitized)
    pack.taskId = sanitized.taskId
    pack.benchmark = sanitized.benchmark
    pack.knowledgeVersion = if (status.activeKnowledgeVersion == "") { "offline" } else { status.activeKnowledgeVersion }
    pack.queryId = "cangjie-task-${stableSummaryHash("${sanitized.taskId}:${sanitized.benchmark}:${sanitized.taskText}:${sanitized.signature}")}"
    pack.versionResolution = cangjieStudentVersionResolution(
        resolveCangjieVersion(sanitized.versionSelector, manifest))
    pack.targetVersion = pack.versionResolution.targetVersion
    pack.queryPlan = buildCangjieTaskQueryPlan(sanitized, pack.versionResolution)
    pack.coverage = buildCangjieKnowledgeCoverage(sanitized, pack.versionResolution, pack.queryPlan)
    pack.requiredKnowledge = cangjieCopyRequiredKnowledge(pack.coverage.required)
    pack.notes.add("evidence_backed_task_pack")
    if (originalStarterSize > CangjieCapabilityLimits.MAX_TEXT_CHARS) {
        pack.truncated = true
        pack.diagnostics.add("starter_code_excerpt_truncated")
    }
    cangjieTaskAppendVersionDiagnostics(pack)
    if (validation != "") {
        pack.diagnostics.add(validation)
        pack.notes.add("invalid_task_knowledge_request")
        return pack
    }
    if (!pack.versionResolution.ok) {
        pack.degraded = true
        pack.notes.add("version_resolution_degraded")
        return pack
    }

    let projection = kb.prepareStudentServingProjection()
    if (!projection.valid) {
        pack.degraded = true
        pack.diagnostics.add(projection.diagnostic)
        cangjieTaskMarkAllCoverage(pack.coverage, "degraded", projection.diagnostic)
        pack.requiredKnowledge = cangjieCopyRequiredKnowledge(pack.coverage.required)
        return pack
    }
    let records = projection.records
    if (records.size == 0) {
        pack.degraded = true
        pack.diagnostics.add("active_store_empty")
        pack.notes.add("evidence_store_empty")
        cangjieTaskMarkAllCoverage(pack.coverage, "degraded", "active_store_empty")
        pack.requiredKnowledge = cangjieCopyRequiredKnowledge(pack.coverage.required)
        return pack
    }
    let hasTargetEvidence = cangjieTaskHasTargetEvidence(records, sanitized, pack.targetVersion)
    if (!hasTargetEvidence) {
        pack.degraded = true
        pack.diagnostics.add("target_version_evidence_missing")
        cangjieTaskMarkAllCoverage(pack.coverage, "degraded", "target_version_evidence_missing")
        pack.requiredKnowledge = cangjieCopyRequiredKnowledge(pack.coverage.required)
        return pack
    }

    let index = projection.index
    let leakageBlocked = cangjieTaskIndexLeakageBlocked(index)
    if (leakageBlocked) {
        pack.degraded = true
        pack.diagnostics.add("student_knowledge_leakage_blocked")
        cangjieTaskMarkAllCoverage(pack.coverage, "degraded", "student_knowledge_leakage_blocked")
        pack.requiredKnowledge = cangjieCopyRequiredKnowledge(pack.coverage.required)
        return pack
    }
    var evidenceHit = false
    var atomBudget = sanitized.budget / 2
    let requiredReserve = pack.coverage.requiredCount
    let maxAtomBudget = if (sanitized.budget > requiredReserve) {
        sanitized.budget - requiredReserve
    } else {
        0
    }
    if (atomBudget > maxAtomBudget) { atomBudget = maxAtomBudget }

    // Reserve an explicit share for anonymous atoms before generic documents can
    // crowd them out, while leaving one response slot per required knowledge tag.
    if (atomBudget > 0) {
        for (item in pack.queryPlan) {
            if (item.queryKind != "knowledge_atom_lookup") { continue }
            let query = cangjieTaskEvidenceQuery(sanitized, item)
            let result = cangjieTaskServingLookup(index, item, query, pack.targetVersion, atomBudget,
                atomSemanticQuery: cangjieTaskAtomSemanticQuery(sanitized))
            if (cangjieTaskAppendHits(pack, records, result.hits, sanitized.budget, atomBudget) > 0) {
                evidenceHit = true
            }
        }
    }

    // Required tags are selected before optional task/signature expansion. A
    // tag is covered only when its evidence is present in the returned pack.
    for (item in pack.queryPlan) {
        if (item.queryKind != "required_knowledge_lookup") { continue }
        let query = cangjieTaskEvidenceQuery(sanitized, item)
        let result = cangjieTaskServingLookup(index, item, query, pack.targetVersion, sanitized.budget)
        if (cangjieTaskHasCitedHit(pack, result.hits) ||
            cangjieTaskAppendHits(pack, records, result.hits, sanitized.budget, 1) > 0) {
            evidenceHit = true
            if (item.requiredTag != "") {
                cangjieTaskMarkCoverage(pack.coverage, item.requiredTag, "covered", "evidence_hit")
            }
        } else if (item.requiredTag != "") {
            cangjieTaskMarkCoverage(pack.coverage, item.requiredTag, "missing", "evidence_missing")
        }
    }

    // Keep the atom field-fusion order after required coverage, before
    // task-only optional lookups can consume the remaining response slots.
    for (item in pack.queryPlan) {
        if (item.queryKind != "knowledge_atom_lookup") { continue }
        let remaining = sanitized.budget - pack.citations.size
        if (remaining <= 0) { break }
        let query = cangjieTaskEvidenceQuery(sanitized, item)
        let result = cangjieTaskServingLookup(index, item, query, pack.targetVersion,
            sanitized.budget, atomSemanticQuery: cangjieTaskAtomSemanticQuery(sanitized))
        if (cangjieTaskAppendHits(pack, records, result.hits, sanitized.budget, remaining) > 0) {
            evidenceHit = true
        }
    }

    // Fill the remaining aggregate budget with optional query-plan evidence.
    for (item in pack.queryPlan) {
        if (item.queryKind == "knowledge_atom_lookup" ||
            item.queryKind == "required_knowledge_lookup") {
            continue
        }
        let remaining = sanitized.budget - pack.citations.size
        if (remaining <= 0) { break }
        let query = cangjieTaskEvidenceQuery(sanitized, item)
        let result = cangjieTaskServingLookup(index, item, query, pack.targetVersion, sanitized.budget)
        if (cangjieTaskAppendHits(pack, records, result.hits, sanitized.budget, remaining) > 0) {
            evidenceHit = true
            if (item.requiredTag != "") {
                cangjieTaskMarkCoverage(pack.coverage, item.requiredTag, "covered", "evidence_hit")
            }
        } else if (item.requiredTag != "") {
            cangjieTaskMarkCoverage(pack.coverage, item.requiredTag, "missing", "evidence_missing")
        }
        if (item.queryKind == "compiler_diagnostic_lookup") {
            let negativeRemaining = sanitized.budget - pack.citations.size
            if (negativeRemaining <= 0) { continue }
            let negative = lookupNegativeRules(index, cangjieTaskCompilerEvidenceQuery(sanitized.compilerOutput), targetVersion: pack.targetVersion, budget: sanitized.budget)
            if (cangjieTaskAppendHits(pack, records, negative.hits, sanitized.budget, negativeRemaining) > 0) {
                evidenceHit = true
                cangjieTaskMarkCoverage(pack.coverage, "negative rule", "covered", "compiler_negative_evidence_hit")
            }
        }
    }
    if (pack.coverage.required.size == 1 && pack.coverage.required[0].tag == "task-context") {
        if (evidenceHit) {
            cangjieTaskMarkCoverage(pack.coverage, "task-context", "covered", "evidence_hit")
        } else {
            cangjieTaskMarkCoverage(pack.coverage, "task-context", "missing", "evidence_missing")
        }
    }
    cangjieTaskRecomputeCoverage(pack.coverage)
    pack.requiredKnowledge = cangjieCopyRequiredKnowledge(pack.coverage.required)
    pack.evidenceHash = cangjieTaskEvidenceHash(pack)
    if (!evidenceHit) {
        pack.degraded = true
        if (leakageBlocked) {
            pack.diagnostics.add("student_knowledge_leakage_blocked")
            cangjieTaskMarkAllCoverage(pack.coverage, "degraded", "student_knowledge_leakage_blocked")
            pack.requiredKnowledge = cangjieCopyRequiredKnowledge(pack.coverage.required)
        } else {
            pack.diagnostics.add("evidence_not_found")
        }
    } else {
        pack.degraded = !pack.coverage.coveragePass
    }
    if (pack.examples.size > 0) {
        pack.degraded = true
        if (!pack.notes.contains("example_compile_status_unknown")) {
            pack.notes.add("example_compile_status_unknown")
        }
    }
    pack
}

public func buildCangjieTaskKnowledgePackForFixedVersion(kb: KnowledgeBase, request: CangjieTaskKnowledgeRequest, manifest: CangjieVersionManifest, expectedKnowledgeVersion: String): CangjieTaskKnowledgePack {
    let active = kb.status().activeKnowledgeVersion
    if (expectedKnowledgeVersion.trimAscii() == "" || active != expectedKnowledgeVersion.trimAscii()) {
        let pack = CangjieTaskKnowledgePack()
        pack.taskId = request.taskId
        pack.benchmark = request.benchmark
        pack.knowledgeVersion = active
        pack.degraded = true
        pack.diagnostics.add("knowledge_version_lineage_mismatch")
        pack.notes.add("fixed_knowledge_version_required")
        return pack
    }
    let pack = buildCangjieTaskKnowledgePackFromEvidence(kb, request, manifest)
    var atomEvidence = false
    for (note in pack.notes) { if (note.startsWith("atom_id:")) { atomEvidence = true } }
    let hashValid = pack.evidenceHash.startsWith("sha256:") && pack.evidenceHash.toRuneArray().size == 71 && pack.evidenceHash == cangjieTaskEvidenceHash(pack)
    if (pack.knowledgeVersion != expectedKnowledgeVersion.trimAscii() || !hashValid || !atomEvidence || pack.degraded) {
        pack.degraded = true
        if (!pack.diagnostics.contains("fixed_version_evidence_unavailable")) { pack.diagnostics.add("fixed_version_evidence_unavailable") }
    } else {
        pack.notes.add("fixed_knowledge_version:${expectedKnowledgeVersion.trimAscii()}")
    }
    pack
}

private func cangjieTaskAppendVersionDiagnostics(pack: CangjieTaskKnowledgePack): Unit {
    for (diagnostic in pack.versionResolution.diagnostics) {
        if (!pack.diagnostics.contains(diagnostic)) {
            pack.diagnostics.add(diagnostic)
        }
    }
    if (!pack.versionResolution.ok && pack.versionResolution.diagnostic != "" && !pack.diagnostics.contains(pack.versionResolution.diagnostic)) {
        pack.diagnostics.add(pack.versionResolution.diagnostic)
    }
}

private func cangjieTaskIndexLeakageBlocked(index: CangjieServingIndex): Bool {
    for (diagnostic in index.diagnostics) {
        if (diagnostic.contains("student_knowledge_leakage_blocked") || diagnostic.contains("eval_support_not_student_visible") || diagnostic.contains("atom_projection_invalid")) {
            return true
        }
    }
    false
}

private func cangjieTaskHasTargetEvidence(records: ArrayList<NormalizedRecord>, request: CangjieTaskKnowledgeRequest, targetVersion: String): Bool {
    let requestedSourceSet = request.versionSelector.sourceSet.trimAscii()
    for (record in records) {
        if (record.metadata.targetVersion != targetVersion) {
            continue
        }
        if (requestedSourceSet != "" && requestedSourceSet != CangjieSourceSets.ALL && record.metadata.sourceSet != requestedSourceSet) {
            continue
        }
        return true
    }
    false
}

private func cangjieTaskEvidenceQuery(request: CangjieTaskKnowledgeRequest, item: CangjieQueryPlanItem): String {
    if (item.queryKind == "compiler_diagnostic_lookup") {
        return cangjieTaskCompilerEvidenceQuery(request.compilerOutput)
    }
    if (item.queryKind == "required_knowledge_lookup" && request.compilerOutput.trimAscii() != "") {
        return "${item.query} ${request.compilerOutput} ${cangjieTaskCompilerEvidenceQuery(request.compilerOutput)}"
    }
    item.query
}

private func cangjieTaskCompilerEvidenceQuery(compilerOutput: String): String {
    let lower = compilerOutput.toAsciiLower()
    var query = compilerOutput
    if (lower.contains("import") || lower.contains("module") || lower.contains("package")) {
        query += " import syntax std.collection"
    }
    if (lower.contains("symbol") || lower.contains("undeclared") || lower.contains("undefined") || lower.contains("not found") || lower.contains("cannot find")) {
        query += " symbol api ArrayList.add String.contains"
    }
    if (lower.contains("append") || lower.contains("null") || lower.contains("python") || lower.contains("__name__")) {
        query += " negative rule ArrayList.add append"
    }
    query
}

public func cangjieTaskAtomSemanticQuery(request: CangjieTaskKnowledgeRequest): String {
    let parts = ArrayList<String>()
    if (request.signature.trimAscii() != "") { parts.add(request.signature) }
    for (tag in request.expectedKnowledgeTags) {
        if (tag.trimAscii() != "") { parts.add(tag.trimAscii()) }
    }
    String.join(parts.toArray(), delimiter: "\n")
}

private func cangjieTaskServingLookup(index: CangjieServingIndex, item: CangjieQueryPlanItem, query: String, targetVersion: String, budget: Int64,
    atomSemanticQuery!: String = ""): CangjieServingSearchResult {
    let sourceSet = if (item.sourceSet == "") { CangjieSourceSets.ALL } else { item.sourceSet }
    if (item.queryKind == "knowledge_atom_lookup") {
        return cangjieTaskKnowledgeAtomLookup(index, query, targetVersion, budget,
            semanticQuery: atomSemanticQuery)
    }
    if ((item.queryKind == "symbol_signature_lookup" || item.queryKind == "import_api_lookup") && item.symbol.trimAscii() != "" && !item.symbol.contains("func ")) {
        let exact = lookupExactSymbol(index, item.symbol, sourceSet: sourceSet, targetVersion: targetVersion, budget: budget)
        if (exact.hits.size > 0) {
            return exact
        }
    }
    if (item.queryKind == "compiler_diagnostic_lookup" || query.toAsciiLower().contains("negative rule")) {
        let negative = lookupNegativeRules(index, query, sourceSet: sourceSet, targetVersion: targetVersion, budget: budget)
        if (negative.hits.size > 0) {
            return negative
        }
    }
    let request = CangjieServingSearchRequest()
    request.query = query
    request.sourceSet = sourceSet
    request.targetVersion = targetVersion
    request.budget = budget
    let fallback = searchHybridServingIndex(index, request)
    if (sourceSet == CangjieSourceSets.ALL &&
        (item.queryKind == "required_knowledge_lookup" || item.queryKind == "task_semantic_search")) {
        let atoms = cangjieTaskKnowledgeAtomLookup(index, query, targetVersion, budget)
        if (atoms.hits.size > 0) {
            for (hit in fallback.hits) { atoms.hits.add(hit) }
            atoms.evidenceHash = servingEvidenceHash(atoms.hits)
            return atoms
        }
    }
    fallback
}

private func cangjieTaskKnowledgeAtomLookup(index: CangjieServingIndex, query: String,
    targetVersion: String, budget: Int64, semanticQuery!: String = ""): CangjieServingSearchResult {
    let documents = ArrayList<CangjieServingDocument>()
    let cleanTarget = cangjieNormalizeTargetVersion(targetVersion)
    for (document in index.documents) {
        if (document.sourceSet != CangjieSourceSets.KNOWLEDGE_ATOMS ||
            document.recordKind != CangjieServingRecordKinds.DOC_SECTION ||
            document.rejected) {
            continue
        }
        if (cleanTarget != "" && document.targetVersion != "" &&
            document.targetVersion != cleanTarget) {
            continue
        }
        documents.add(document)
    }
    let result = CangjieServingSearchResult()
    result.hits = rankKnowledgeAtomQueryFields(query, semanticQuery, documents, budget)
    if (result.hits.size == 0) {
        result.ok = false
        result.degraded = true
        result.diagnostic = "knowledge_atom_no_hits"
        return result
    }
    result.evidenceHash = servingEvidenceHash(result.hits)
    result
}

private func cangjieTaskHasCitedHit(pack: CangjieTaskKnowledgePack,
    hits: ArrayList<CangjieRankedServingHit>): Bool {
    for (hit in hits) {
        for (citation in pack.citations) {
            if (citation.sourceId == hit.document.sourceId && citation.knowledgeVersion == pack.knowledgeVersion) { return true }
        }
    }
    false
}

private func cangjieTaskAppendHits(pack: CangjieTaskKnowledgePack, records: ArrayList<NormalizedRecord>,
    hits: ArrayList<CangjieRankedServingHit>, citationBudget: Int64, hitLimit: Int64): Int64 {
    var selected: Int64 = 0
    for (hit in hits) {
        if (selected >= hitLimit) { break }
        let doc = hit.document
        var alreadyCited = false
        for (citation in pack.citations) {
            if (citation.sourceId == doc.sourceId) { alreadyCited = true; break }
        }
        if (alreadyCited) { continue }
        if (!cangjieTaskAddCitation(pack, doc.sourceId, doc.citation, citationBudget)) {
            continue
        }
        selected += 1
        let record = cangjieTaskFindRecord(records, doc.sourceId)
        if (record.sourceId != "") {
            if (record.recordKind == CangjieTypedRecordKinds.KNOWLEDGE_ATOM) {
                let atomNote = "atom_id:${doc.sourceId}"
                if (!pack.notes.contains(atomNote)) { pack.notes.add(atomNote) }
                cangjieTaskAppendMatchedEvidence(pack, doc, record)
            } else {
                if (record.recordKind == CangjieTypedRecordKinds.SYMBOL_CARD &&
                    doc.recordKind == CangjieServingRecordKinds.SYMBOL_CARD) {
                    cangjieTaskAppendMatchedEvidence(pack, doc, record)
                }
                cangjieTaskAppendExamples(pack, record)
            }
            cangjieTaskAppendNegativeRules(pack, buildNegativeRuleRecords(cangjieTaskSingleRecordList(record)))
        } else if (doc.recordKind == CangjieServingRecordKinds.NEGATIVE_RULE) {
            cangjieTaskAppendNegativeRule(pack, cangjieTaskNegativeRuleFromDocument(doc))
        }
    }
    selected
}

private func cangjieTaskAppendMatchedEvidence(pack: CangjieTaskKnowledgePack, doc: CangjieServingDocument, record: NormalizedRecord): Unit {
    for (existing in pack.matchedEvidence) { if (existing.sourceId == doc.sourceId) { return } }
    // A selected declaration must carry its real signature even when no
    // runnable example can be derived. Mention-derived cards remain examples.
    let isAtom = record.recordKind == CangjieTypedRecordKinds.KNOWLEDGE_ATOM
    let knowledge = if (isAtom) { cangjieTaskAtomField(record.chunk, "Knowledge:") }
        else { utf8SafePrefix(redactSensitive(doc.text), 2048) }
    let example = if (isAtom) { cangjieTaskAtomField(record.chunk, "Example:") } else { "" }
    let evidence = CangjieMatchedEvidence()
    evidence.sourceId = doc.sourceId
    evidence.title = utf8SafePrefix(redactSensitive(doc.title), 512)
    evidence.citation = doc.citation
    evidence.provenance = cangjieDocumentProvenance(doc)
    evidence.contentHash = doc.contentHash
    evidence.knowledge = knowledge
    evidence.example = example
    pack.matchedEvidence.add(evidence)
}

private func cangjieTaskAtomField(text: String, prefix: String): String {
    for (line in text.split("\n")) {
        let clean = line.trimAscii()
        if (clean.startsWith(prefix)) {
            return utf8SafePrefix(redactSensitive(clean.replace(prefix, "").trimAscii()), 2048)
        }
    }
    ""
}

private func cangjieTaskAppendExamples(pack: CangjieTaskKnowledgePack, record: NormalizedRecord): Unit {
    for (example in buildExampleRecords(record)) {
        if (pack.examples.size >= CangjieCapabilityLimits.DEFAULT_EXAMPLE_LIMIT) { return }
        if (!cangjieTaskHasExample(pack, example.exampleId)) {
            pack.examples.add(example)
        }
    }
}

private func cangjieTaskAppendNegativeRules(pack: CangjieTaskKnowledgePack, rules: ArrayList<CangjieNegativeRuleRecord>): Unit {
    for (rule in rules) {
        cangjieTaskAppendNegativeRule(pack, rule)
    }
}

private func cangjieTaskAppendNegativeRule(pack: CangjieTaskKnowledgePack, rule: CangjieNegativeRuleRecord): Unit {
    if (rule.ruleId == "") {
        return
    }
    for (existing in pack.negativeRules) {
        if (existing.ruleId == rule.ruleId) {
            return
        }
    }
    pack.negativeRules.add(rule)
}

private func cangjieTaskNegativeRuleFromDocument(doc: CangjieServingDocument): CangjieNegativeRuleRecord {
    let rule = CangjieNegativeRuleRecord()
    rule.ruleId = doc.sourceId
    rule.title = doc.title
    rule.badPattern = cangjieTaskRuleLine(doc.text, "Bad:")
    rule.replacement = cangjieTaskRuleLine(doc.text, "Use:")
    rule.citation = doc.citation
    rule.versionResolutionId = doc.versionResolutionId
    rule.provenance = cangjieDocumentProvenance(doc)
    rule
}

private func cangjieTaskRuleLine(text: String, prefix: String): String {
    for (line in text.split("\n")) {
        let trimmed = line.trimAscii()
        if (trimmed.startsWith(prefix)) {
            return trimmed.replace(prefix, "").trimAscii()
        }
    }
    ""
}

private func cangjieTaskSingleRecordList(record: NormalizedRecord): ArrayList<NormalizedRecord> {
    let records = ArrayList<NormalizedRecord>()
    records.add(record)
    records
}

private func cangjieTaskFindRecord(records: ArrayList<NormalizedRecord>, sourceId: String): NormalizedRecord {
    for (record in records) {
        if (record.sourceId == sourceId) {
            return record
        }
    }
    NormalizedRecord()
}

private func cangjieTaskAddCitation(pack: CangjieTaskKnowledgePack, sourceId: String,
    citation: String, budget: Int64): Bool {
    if (sourceId == "" || citation == "") {
        return false
    }
    for (existing in pack.citations) {
        if (existing.sourceId == sourceId) {
            return true
        }
    }
    if (pack.citations.size >= budget) { return false }
    pack.citations.add(SourceReference(sourceId, citation, pack.knowledgeVersion))
    true
}

private func cangjieTaskHasExample(pack: CangjieTaskKnowledgePack, exampleId: String): Bool {
    for (example in pack.examples) {
        if (example.exampleId == exampleId) {
            return true
        }
    }
    false
}

private func cangjieTaskMarkCoverage(coverage: CangjieKnowledgeCoverage, tag: String, status: String, reason: String): Unit {
    let clean = tag.trimAscii()
    for (item in coverage.required) {
        if (item.tag == clean) {
            item.status = status
            item.reason = reason
            return
        }
    }
}

private func cangjieTaskMarkAllCoverage(coverage: CangjieKnowledgeCoverage, status: String, reason: String): Unit {
    for (item in coverage.required) {
        item.status = status
        item.reason = reason
    }
    cangjieTaskRecomputeCoverage(coverage)
}

private func cangjieTaskRecomputeCoverage(coverage: CangjieKnowledgeCoverage): Unit {
    coverage.requiredCount = coverage.required.size
    coverage.coveredCount = 0
    coverage.missingCount = 0
    for (item in coverage.required) {
        if (item.status == "covered") {
            coverage.coveredCount += 1
        } else {
            coverage.missingCount += 1
        }
    }
    coverage.coveragePass = coverage.requiredCount > 0 && coverage.missingCount == 0
}

private func cangjieTaskEvidenceHash(pack: CangjieTaskKnowledgePack): String {
    if (pack.citations.size == 0) {
        return ""
    }
    let seed = StringBuilder()
    for (citation in pack.citations) {
        seed.append(citation.sourceId)
        seed.append("|")
        seed.append(citation.citation)
        seed.append("|")
        seed.append(citation.knowledgeVersion)
        seed.append("|")
    }
    for (evidence in pack.matchedEvidence) {
        seed.append(evidence.sourceId); seed.append("|")
        seed.append(evidence.contentHash); seed.append("|")
        seed.append(evidence.knowledge); seed.append("|")
        seed.append(evidence.example); seed.append("|")
    }
    if (pack.matchedEvidence.size > 0) { benchmarkGapSha256(seed.toString()) } else { stableSummaryHash(seed.toString()) }
}
