package cangjie_community_knowledge_base_test

import std.collection.{ArrayList, HashMap, HashSet}
import std.math.log

public class CangjieRankingContribution {
    public var stage: String = ""
    public var score: Float64 = 0.0
    public var reason: String = ""

    public init() {}
}

public class CangjieRankedServingHit {
    public var document: CangjieServingDocument = CangjieServingDocument()
    public var score: Float64 = 0.0
    public var rankReason: String = ""
    public var contributions: ArrayList<CangjieRankingContribution> = ArrayList<CangjieRankingContribution>()

    public init() {}
}

public func rankServingHits(query: String, documents: ArrayList<CangjieServingDocument>, budget: Int64): ArrayList<CangjieRankedServingHit> {
    let ranked = ArrayList<CangjieRankedServingHit>()
    for (doc in documents) {
        if (doc.rejected) {
            continue
        }
        let contributions = rankServingHitStages(query, doc)
        let score = cangjieServingRankScore(contributions)
        if (score <= 0.0) {
            continue
        }
        let hit = CangjieRankedServingHit()
        hit.document = doc
        hit.score = score
        hit.rankReason = cangjieServingRankReason(doc)
        hit.contributions = contributions
        cangjieInsertRankedHit(ranked, hit)
    }
    let out = ArrayList<CangjieRankedServingHit>()
    let limit = if (budget < 1) { ranked.size } else { budget }
    for (i in 0..ranked.size) {
        if (out.size >= limit) {
            break
        }
        out.add(ranked[i])
    }
    out
}

public func rankKnowledgeAtomHits(query: String, documents: ArrayList<CangjieServingDocument>,
    budget: Int64): ArrayList<CangjieRankedServingHit> {
    let ranked = ArrayList<CangjieRankedServingHit>()
    let queryTokens = cangjieRankTokens(query)
    if (queryTokens.isEmpty()) { return ranked }
    let eligible = ArrayList<CangjieServingDocument>()
    var totalLength = 0.0
    for (doc in documents) {
        if (doc.rejected) { continue }
        eligible.add(doc)
        totalLength += Float64(cangjieRankTokens(cangjieRankDocumentText(doc),
            deduplicate: false).size)
    }
    if (eligible.isEmpty()) { return ranked }
    let averageLength = if (totalLength > 0.0) {
        totalLength / Float64(eligible.size)
    } else { 1.0 }
    let normalizedQuery = cangjieRankJoinTokens(queryTokens)
    let tokenFrequencies = cangjieKnowledgeAtomTokenFrequencies(queryTokens, eligible)
    for (doc in eligible) {
        let contributions = ArrayList<CangjieRankingContribution>()
        for (stage in rankServingHitStages(normalizedQuery, doc)) {
            // BM25 is the atom lexical score; retain the other shared rank stages.
            if (stage.stage != "lexical_overlap" && stage.stage != "relevance_gate") {
                contributions.add(stage)
            }
        }
        let specificity = cangjieKnowledgeAtomSpecificity(queryTokens, doc,
            tokenFrequencies, eligible.size, averageLength)
        // Substring overlap in the shared ranker is not a BM25 term match.
        // Metadata alone must not create a hit or a second field-fusion vote.
        if (specificity <= 0.0 && !cangjieKnowledgeAtomHasSelectorRelevance(contributions)) {
            continue
        }
        if (specificity > 0.0) {
            contributions.add(cangjieRankingContribution("knowledge_atom_specificity",
                specificity, "bm25_tf_idf_length_normalized"))
        }
        let score = cangjieServingRankScore(contributions)
        if (score <= 0.0) { continue }
        let hit = CangjieRankedServingHit()
        hit.document = doc
        hit.score = score
        hit.rankReason = "knowledge_atom_relevance"
        hit.contributions = contributions
        cangjieInsertRankedHit(ranked, hit)
    }
    let out = ArrayList<CangjieRankedServingHit>()
    let limit = if (budget < 1) { ranked.size } else { budget }
    for (hit in ranked) {
        if (out.size >= limit) { break }
        out.add(hit)
    }
    out
}

// Keep task intent and API hints as separate lexical fields so verbose task
// prose cannot crowd out a concise fact about a declared parameter type.
public func rankKnowledgeAtomQueryFields(query: String, semanticQuery: String,
    documents: ArrayList<CangjieServingDocument>, budget: Int64): ArrayList<CangjieRankedServingHit> {
    if (semanticQuery.trimAscii() == "" || query.trimAscii() == semanticQuery.trimAscii()) {
        return rankKnowledgeAtomHits(query, documents, budget)
    }
    let taskHits = rankKnowledgeAtomHits(query, documents, 0)
    let semanticHits = rankKnowledgeAtomHits(semanticQuery, documents, 0)
    if (taskHits.isEmpty()) { return rankKnowledgeAtomHits(semanticQuery, documents, budget) }
    if (semanticHits.isEmpty()) { return rankKnowledgeAtomHits(query, documents, budget) }
    let byIdentity = HashMap<String, CangjieRankedServingHit>()
    let identities = ArrayList<String>()
    for ((hits, stage) in [(taskHits, "knowledge_atom_task_field"),
        (semanticHits, "knowledge_atom_semantic_field")]) {
        for (hit in hits) {
            let identity = cangjieAtomFieldIdentity(hit.document)
            if (!byIdentity.contains(identity)) {
                let combined = CangjieRankedServingHit()
                combined.document = hit.document
                combined.rankReason = "knowledge_atom_field_fusion"
                byIdentity[identity] = combined
                identities.add(identity)
            }
            let combined = byIdentity[identity]
            let score = 0.5 * hit.score / (1.0 + hit.score)
            combined.score += score
            combined.contributions.add(cangjieRankingContribution(stage, score,
                "equal_weight_bounded_bm25_field"))
        }
    }
    let ranked = ArrayList<CangjieRankedServingHit>()
    for (identity in identities) { cangjieInsertRankedHit(ranked, byIdentity[identity]) }
    let result = ArrayList<CangjieRankedServingHit>()
    for (hit in ranked) {
        if (budget > 0 && result.size >= budget) { break }
        result.add(hit)
    }
    result
}

private func cangjieAtomFieldIdentity(document: CangjieServingDocument): String {
    // Serving summary IDs may collide; retain the complete document identity.
    let key = StringBuilder()
    key.append("document:")
    for (value in [document.documentId, document.sourceId, document.recordKind,
        document.contentHash, document.text]) {
        key.append("${value.toArray().size}:${value}|")
    }
    key.toString()
}

private func cangjieKnowledgeAtomHasSelectorRelevance(
    contributions: ArrayList<CangjieRankingContribution>): Bool {
    for (stage in contributions) {
        if (stage.score <= 0.0) { continue }
        if (stage.reason == "exact_symbol_match" || stage.stage == "alias_match" ||
            stage.stage == "symbol_module_match" || stage.stage == "module_match" ||
            stage.stage == "negative_rule_relevance") { return true }
    }
    false
}

private func cangjieRankJoinTokens(tokens: ArrayList<String>): String {
    let out = StringBuilder()
    for (token in tokens) {
        if (out.size > 0) { out.append(" ") }
        out.append(token)
    }
    out.toString()
}

public func rankServingHitStages(query: String, doc: CangjieServingDocument): ArrayList<CangjieRankingContribution> {
    let contributions = ArrayList<CangjieRankingContribution>()
    let q = query.toAsciiLower()
    let text = "${doc.title}\n${doc.text}\n${doc.symbolKey}\n${doc.module}\n${doc.sourceId}\n${doc.citation}".toAsciiLower()
    var relevant = false
    if (doc.recordKind == CangjieServingRecordKinds.SYMBOL_CARD) {
        if (doc.symbolKey != "" && cangjieRankExactSymbolMatch(q, doc)) {
            contributions.add(cangjieRankingContribution("exact_boost", 120.0, "exact_symbol_match"))
            relevant = true
        } else if (cangjieRankAliasMatch(q, doc)) {
            contributions.add(cangjieRankingContribution("alias_match", 90.0, "alias_symbol_match"))
            relevant = true
        } else {
            contributions.add(cangjieRankingContribution("exact_boost", 12.0, "symbol_card"))
        }
    } else if (doc.recordKind == CangjieServingRecordKinds.DOC_SECTION) {
        contributions.add(cangjieRankingContribution("exact_boost", 2.0, "doc_section"))
    } else if (doc.recordKind == CangjieServingRecordKinds.EXAMPLE) {
        contributions.add(cangjieRankingContribution("exact_boost", 2.0, "example"))
    } else if (doc.recordKind == CangjieServingRecordKinds.RECIPE) {
        contributions.add(cangjieRankingContribution("exact_boost", 1.5, "recipe"))
    } else if (doc.recordKind == CangjieServingRecordKinds.NEGATIVE_RULE) {
        contributions.add(cangjieRankingContribution("negative_rule_relevance", cangjieNegativeRuleRankScore(q, text), "negative_rule"))
        relevant = relevant || cangjieNegativeRuleRankScore(q, text) > 0.0
    }
    if (doc.trustLevel == TrustLevels.OFFICIAL) {
        contributions.add(cangjieRankingContribution("source_trust", 2.0, "official"))
    }
    if (doc.reviewState == ReviewStates.TRUSTED || doc.reviewState == ReviewStates.REVIEWED) {
        contributions.add(cangjieRankingContribution("source_trust", 1.0, doc.reviewState))
    }
    if (doc.targetVersion != "" && doc.targetVersion == cangjieNormalizeTargetVersion("")) {
        contributions.add(cangjieRankingContribution("version_match", 2.0, "target_version_match"))
    }
    if (doc.symbolKey != "" &&
        cangjieRankSelectorMatch(q, doc.symbolKey.toAsciiLower().trimAscii())) {
        contributions.add(cangjieRankingContribution("symbol_module_match", 24.0, "symbol_match"))
        relevant = true
    }
    if (doc.module != "" &&
        cangjieRankSelectorMatch(q, doc.module.toAsciiLower().trimAscii())) {
        contributions.add(cangjieRankingContribution("module_match", 16.0, "module_match"))
        contributions.add(cangjieRankingContribution("symbol_module_match", 16.0, "module_match"))
        relevant = true
    }
    let lexical = cangjieLexicalOverlapRankScore(q, text)
    if (lexical > 0.0) {
        contributions.add(cangjieRankingContribution("lexical_overlap", lexical, "bm25_like_token_overlap"))
        relevant = true
    }
    if (doc.versionResolutionId != "" && doc.contentHash != "") {
        contributions.add(cangjieRankingContribution("recency", 0.5, "versioned_content_hash"))
    }
    if (!relevant) {
        contributions.add(cangjieRankingContribution("relevance_gate", -1000.0, "no_query_overlap"))
    }
    contributions
}

private func cangjieServingRankScore(contributions: ArrayList<CangjieRankingContribution>): Float64 {
    var score = 0.0
    for (contribution in contributions) {
        score += contribution.score
    }
    score
}

private func cangjieLexicalOverlapRankScore(query: String, text: String): Float64 {
    var score = 0.0
    for (token in query.split(" ")) {
        let clean = cangjieRankCleanToken(token)
        if (clean != "" && text.contains(clean)) {
            score += if (clean.size >= 6) { 3.0 } else { 1.5 }
        }
    }
    score
}

private func cangjieKnowledgeAtomSpecificity(queryTokens: ArrayList<String>,
    document: CangjieServingDocument,
    tokenFrequencies: HashMap<String, Int64>,
    documentCount: Int64, averageLength: Float64): Float64 {
    let text = cangjieRankDocumentText(document).toAsciiLower()
    let documentTokens = cangjieRankTokens(text, deduplicate: false)
    let termCounts = HashMap<String, Int64>()
    for (token in documentTokens) {
        termCounts[token] = if (termCounts.contains(token)) { termCounts[token] + 1 } else { 1 }
    }
    let k1 = 1.5
    let b = 0.75
    let lengthNormalization = k1 * (1.0 - b + b * Float64(documentTokens.size) / averageLength)
    var score = 0.0
    for (token in queryTokens) {
        var termFrequency = if (termCounts.contains(token)) { termCounts[token] } else { 0 }
        // Keep the existing non-ASCII substring contract without slicing UTF-8 bytes.
        if (termFrequency == 0 && cangjieRankHasNonAscii(token) && text.contains(token)) {
            termFrequency = text.split(token).size - 1
        }
        if (termFrequency == 0) { continue }
        let frequency = if (tokenFrequencies.contains(token)) {
            tokenFrequencies[token]
        } else { 0 }
        let inverseDocumentFrequency = log(1.0 +
            (Float64(documentCount - frequency) + 0.5) / (Float64(frequency) + 0.5))
        let tf = Float64(termFrequency)
        score += inverseDocumentFrequency * tf * (k1 + 1.0) / (tf + lengthNormalization)
    }
    score
}

private func cangjieKnowledgeAtomTokenFrequencies(queryTokens: ArrayList<String>,
    documents: ArrayList<CangjieServingDocument>): HashMap<String, Int64> {
    let frequencies = HashMap<String, Int64>()
    for (document in documents) {
        let text = cangjieRankDocumentText(document)
        let tokens = cangjieRankTokens(text)
        for (token in queryTokens) {
            if (!cangjieRankTextHasToken(text, tokens, token)) { continue }
            if (frequencies.contains(token)) {
                frequencies[token] = frequencies[token] + 1
            } else {
                frequencies[token] = 1
            }
        }
    }
    frequencies
}

private func cangjieRankDocumentText(doc: CangjieServingDocument): String {
    "${doc.title}\n${doc.text}\n${doc.symbolKey}\n${doc.module}\n${doc.sourceId}\n${doc.citation}"
}

private func cangjieRankTokens(raw: String, deduplicate!: Bool = true): ArrayList<String> {
    var normalized = raw.toAsciiLower()
    for (delimiter in ["\n", "\r", "\t", "(", ")", "[", "]", "{", "}", ",", ";",
        ":", "`", "'", "\"", "|", "/", "\\", "=", ".", "_", "-"]) {
        normalized = normalized.replace(delimiter, " ")
    }
    let tokens = ArrayList<String>()
    let seen = HashSet<String>()
    for (part in normalized.split(" ")) {
        let token = cangjieRankCleanToken(part)
        if (token.toRuneArray().size < 3 || (deduplicate && seen.contains(token))) { continue }
        seen.add(token)
        tokens.add(token)
    }
    tokens
}

private func cangjieRankTextHasToken(text: String, tokens: ArrayList<String>,
    token: String): Bool {
    if (tokens.contains(token)) { return true }
    if (!cangjieRankHasNonAscii(token)) { return false }
    text.toAsciiLower().contains(token)
}

private func cangjieRankHasNonAscii(token: String): Bool {
    for (rune in token.toRuneArray()) {
        if (UInt32(rune) > UInt32(127)) { return true }
    }
    false
}

private func cangjieNegativeRuleRankScore(query: String, text: String): Float64 {
    var score = 0.0
    for (token in query.split(" ")) {
        let clean = cangjieRankCleanToken(token)
        if (clean.size >= 3 && text.contains(clean)) {
            score += 2.0
        }
    }
    score
}

private func cangjieRankExactSymbolMatch(query: String, doc: CangjieServingDocument): Bool {
    let cleanSymbol = doc.symbolKey.toAsciiLower().trimAscii()
    if (cleanSymbol == "") {
        return false
    }
    cangjieRankSelectorMatch(query, cleanSymbol)
}

private func cangjieRankAliasMatch(query: String, doc: CangjieServingDocument): Bool {
    for (alias in cangjieRankAliases(doc)) {
        let clean = alias.toAsciiLower().trimAscii()
        if (clean != "" && cangjieRankSelectorMatch(query, clean)) {
            return true
        }
    }
    false
}

private func cangjieRankSelectorMatch(query: String, selector: String): Bool {
    if (query.trimAscii() == selector) { return true }
    if (selector.toRuneArray().size <= 3) { return false }
    var normalized = query
    for (delimiter in ["\n", "\r", "\t", "(", ")", "[", "]", "{", "}", ",", ";",
        ":", "`", "'", "\"", "|", "/", "\\", "="]) {
        normalized = normalized.replace(delimiter, " ")
    }
    for (token in normalized.split(" ")) {
        if (token.trimAscii() == selector) { return true }
    }
    false
}

private func cangjieRankAliases(doc: CangjieServingDocument): ArrayList<String> {
    let aliases = ArrayList<String>()
    for (line in doc.text.split("\n")) {
        let clean = line.trimAscii()
        if (clean.startsWith("aliases=")) {
            let parts = clean.split("aliases=")
            if (parts.size > 1) {
                for (alias in parts[1].split(";")) {
                    let value = alias.trimAscii()
                    if (value != "") {
                        aliases.add(value)
                    }
                }
            }
        }
    }
    aliases
}

private func cangjieRankCleanToken(token: String): String {
    var clean = token.trimAscii()
    clean = clean.replace("`", "")
    clean = clean.replace("(", "")
    clean = clean.replace(")", "")
    clean = clean.replace(",", "")
    clean = clean.replace(";", "")
    clean.toAsciiLower()
}

private func cangjieRankingContribution(stage: String, score: Float64, reason: String): CangjieRankingContribution {
    let contribution = CangjieRankingContribution()
    contribution.stage = stage
    contribution.score = score
    contribution.reason = reason
    contribution
}

private func cangjieServingRankReason(doc: CangjieServingDocument): String {
    if (doc.recordKind == CangjieServingRecordKinds.SYMBOL_CARD) {
        return "exact_symbol_or_symbol_card"
    }
    if (doc.recordKind == CangjieServingRecordKinds.DOC_SECTION) {
        return "official_doc_section"
    }
    if (doc.recordKind == CangjieServingRecordKinds.EXAMPLE) {
        return "official_example"
    }
    if (doc.recordKind == CangjieServingRecordKinds.NEGATIVE_RULE) {
        return "negative_rule"
    }
    "serving_rank"
}

private func cangjieInsertRankedHit(ranked: ArrayList<CangjieRankedServingHit>, hit: CangjieRankedServingHit): Unit {
    var inserted = false
    var i: Int64 = 0
    while (i < ranked.size) {
        if (hit.score > ranked[i].score) {
            ranked.add(hit, at: i)
            inserted = true
            break
        }
        i += 1
    }
    if (!inserted) {
        ranked.add(hit)
    }
}
