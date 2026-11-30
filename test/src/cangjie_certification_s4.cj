package cangjie_community_knowledge_base_test

import std.collection.*
import stdx.encoding.json.*

public class CkbS4ControlDeltaV5 {
    public var ok = false
    public var diagnostic = "not_parsed"
    public var studentContextManifestPath = ""
    public var studentContextManifestHash = ""
    public var studentContextCompositeHash = ""
    public var aggregateAssetLineage = ""
    public var providerPromptCapabilityPath = ""
    public var providerPromptCapabilityHash = ""
    public var effectivePromptByteBudget: Int64 = 0
    public init() {}
}

public func parseCkbS4ControlDeltaV5(bytes: Array<UInt8>): CkbS4ControlDeltaV5 {
    let out = CkbS4ControlDeltaV5()
    let raw = try {
        String.fromUtf8(bytes)
    } catch (_: Exception) {
        out.diagnostic = "invalid_response_encoding"
        return out
    }
    try {
        let o = JsonValue.fromStr(raw).asObject()
        if (o.getFields().size != 7) {
            out.diagnostic = "control_v5_schema_invalid"
            return out
        }
        out.studentContextManifestPath = ckbS4String(o, "studentContextManifestPath")
        out.studentContextManifestHash = ckbS4String(o, "studentContextManifestHash")
        out.studentContextCompositeHash = ckbS4String(o, "compositeHash")
        out.aggregateAssetLineage = ckbS4String(o, "aggregateAssetLineage")
        out.providerPromptCapabilityPath = ckbS4String(o, "providerPromptCapabilityPath")
        out.providerPromptCapabilityHash = ckbS4String(o, "providerPromptCapabilityHash")
        out.effectivePromptByteBudget = ckbS4Int(o, "effectivePromptByteBudget")
        if (out.studentContextManifestPath == "" || !ckbS4Hash(out.studentContextManifestHash) ||
            !ckbS4Hash(out.studentContextCompositeHash) ||
            !["independent", "humaneval_164_derived"].contains(out.aggregateAssetLineage) ||
            out.providerPromptCapabilityPath == "" || !ckbS4Hash(out.providerPromptCapabilityHash) ||
            out.effectivePromptByteBudget < 1) {
            out.diagnostic = "control_v5_binding_invalid"
            return out
        }
        let canonical = renderCkbS4ControlDeltaV5(out)
        if (raw != canonical && raw != canonical + "\n") {
            out.diagnostic = "control_v5_noncanonical"
            return out
        }
        out.ok = true
        out.diagnostic = "ok"
        out
    } catch (_: Exception) {
        out.diagnostic = "control_v5_malformed_json"
        out
    }
}

public func renderCkbS4ControlDeltaV5(value: CkbS4ControlDeltaV5): String {
    "{\"studentContextManifestPath\":\"${ckbS4Escape(value.studentContextManifestPath)}\",\"studentContextManifestHash\":\"${value.studentContextManifestHash}\",\"compositeHash\":\"${value.studentContextCompositeHash}\",\"aggregateAssetLineage\":\"${value.aggregateAssetLineage}\",\"providerPromptCapabilityPath\":\"${ckbS4Escape(value.providerPromptCapabilityPath)}\",\"providerPromptCapabilityHash\":\"${value.providerPromptCapabilityHash}\",\"effectivePromptByteBudget\":${value.effectivePromptByteBudget}}"
}

public func ckbS4PreflightFingerprint(compositeHash: String, combinationAuditHash: String): String {
    benchmarkGapSha256(ckbS4Part(compositeHash) + ckbS4Part(combinationAuditHash))
}

public func ckbS4PreflightBindingDiagnostic(mode: String, compositeHash: String, combinationAuditHash: String,
    providerCount: Int64): String {
    if (!ckbS4Hash(compositeHash) || !ckbS4Hash(combinationAuditHash)) {
        return "student_context_binding_invalid"
    }
    if (mode != "scaffold" && mode != "certification") {
        return "generation_mode_invalid"
    }
    if (mode == "scaffold" && providerCount != 0) {
        return "scaffold_provider_forbidden"
    }
    if (mode == "certification" && providerCount != 1) {
        return "provider_count_must_equal_one"
    }
    "ok"
}

public class CkbS4ProviderPromptCapability {
    public var ok = false
    public var diagnostic = "not_parsed"
    public var model = ""
    public var maxPromptBytes: Int64 = 0
    public var capabilityHash = ""
    public init() {}
}

public func parseCkbS4ProviderPromptCapability(bytes: Array<UInt8>, expectedModel: String, prompt: String): CkbS4ProviderPromptCapability {
    let out = CkbS4ProviderPromptCapability()
    let raw = try {
        String.fromUtf8(bytes)
    } catch (_: Exception) {
        out.diagnostic = "invalid_response_encoding"
        return out
    }
    try {
        let o = JsonValue.fromStr(raw).asObject()
        if (o.getFields().size != 7 || ckbS4String(o, "schemaVersion") != "ckb-provider-prompt-capability-v1") {
            out.diagnostic = "provider_prompt_capability_schema_invalid"
            return out
        }
        out.model = ckbS4String(o, "modelVersion")
        let maxContext = ckbS4Int(o, "maxContextTokens");
        let reserved = ckbS4Int(o, "reservedOutputTokens")
        out.maxPromptBytes = maxContext - reserved
        out.capabilityHash = ckbS4String(o, "capabilityHash")
        let evidence = "{\"schemaVersion\":\"ckb-provider-prompt-capability-v1\",\"modelVersion\":\"${ckbS4Escape(out.model)}\",\"maxContextTokens\":${maxContext},\"reservedOutputTokens\":${reserved},\"sourceEvidence\":\"${ckbS4Escape(ckbS4String(o, "sourceEvidence"))}\",\"observedAtUtc\":\"${ckbS4Escape(ckbS4String(o, "observedAtUtc"))}\"}"
        if (out.model != expectedModel || maxContext <= reserved || reserved < 1 || out.capabilityHash !=
            benchmarkGapSha256(evidence)) {
            out.diagnostic = "provider_prompt_capability_binding_invalid"
            return out
        }
        if (prompt.toArray().size > out.maxPromptBytes) {
            out.diagnostic = "provider_prompt_budget_exceeded"
            return out
        }
        let canonical = evidence.replace("}", ",\"capabilityHash\":\"${out.capabilityHash}\"}")
        if (raw != canonical && raw != canonical + "\n") {
            out.diagnostic = "provider_prompt_capability_noncanonical"
            return out
        }
        out.ok = true
        out.diagnostic = "ok"
        out
    } catch (_: Exception) {
        out.diagnostic = "provider_prompt_capability_malformed_json"
        out
    }
}

public class CkbS4FrozenContextAssets {
    public var protocol = ""
    public var rules = ""
    public var skill = ""
    public var knowledge = ""
    public var providerCapability = ""
    public var publicTask = ""
    public var compositeHash = ""
    public var combinationAuditHash = ""
    public init() {}
}

public func ckbS4FrozenAssetsDiagnostic(assets: CkbS4FrozenContextAssets): String {
    for (value in [assets.protocol, assets.rules, assets.skill, assets.knowledge, assets.providerCapability,
            assets.publicTask]) {
        if (value == "") {
            return "frozen_context_asset_missing"
        }
    }
    if (!ckbS4Hash(assets.compositeHash) || !ckbS4Hash(assets.combinationAuditHash)) {
        return "context_evidence_binding_invalid"
    }
    let visible = assets.protocol + assets.rules + assets.skill + assets.knowledge + assets.publicTask
    if (visible.contains("\"caseId\"") || visible.contains("\"generationProtocol\"")) {
        return "private_protocol_field_forbidden"
    }
    "ok"
}

private func renderCkbS4CompletionPromptBase(assets: CkbS4FrozenContextAssets): String {
    if (ckbS4FrozenAssetsDiagnostic(assets) != "ok") {
        return ""
    }
    "## Generation protocol\n\n${assets.protocol}\n\n## Public task\n\n${assets.publicTask}\n\n## Student rules\n\n${assets.rules}\n\n## Student skill\n\n${assets.skill}\n\n## Frozen knowledge\n\n${assets.knowledge}\n\n## Pre-submit checklist\n\nThis is a source-acceptance gate. From the public task, identify the supplied Rules and Skills whose Trigger or Applicability conditions are met; only those assets are active. Apply the complete procedure of every active asset. Perform one bounded final compliance pass: confirm that each required helper, branch, call-graph edge, and invariant is present and used, and that no forbidden return or fallback remains. A source that fails any active item is invalid and must be fixed before the final response. Do not replace a required algorithm or procedure with a simpler algorithm, heuristic, shortcut, or fallback. If an active numeric asset defines a certified final-return gate, audit every scalar return: permit only a verified structural exact branch, a verified finite linear result, or a freshly certified candidate. Reject no-bracket/no-candidate fallbacks to zero, midpoint, endpoint, NaN, or infinity, including `if (found) { return best }` followed by an uncertified return. Certificate closure must contain exactly one approximate-candidate selection pass, and every retained candidate in that pass must satisfy all residual, correction, finiteness, and bracket-membership certificates. Do not append a second residual-only or eta-only recovery loop, and do not append an unconditional scalar return after the certified selection. Represent no certified candidate as an explicit failure state or continue the safeguarded refinement; never convert that state into a midpoint, endpoint, zero, NaN, infinity, or smallest-metric scalar. Preserve an endpoint whose successful fresh evaluation has sign zero as a candidate for final certification; it is not a strict bracket endpoint. Enter refinement only when both endpoint evaluations succeeded and their finite nonzero signs are opposite. An evaluator failure must remain failure even if its output record was reset to zeros. Require every value, derivative, envelope, metric, and available correction used by certification to be finite. Before bracketing, explicitly establish finite normalized coefficients, the required odd effective degree, and a finite proven bound; a non-finite or otherwise invalid bound is failure and must never be replaced by an arbitrary radius. For every bracket update, use the mechanical truth table: a nonzero candidate with the left endpoint sign replaces only the left endpoint; a nonzero candidate with the right endpoint sign replaces only the right endpoint; otherwise do not mutate the bracket. Never compare proposal sign with midpoint sign to authorize a Newton update, and verify strict opposition after the update. Cangjie tuple elements are accessed with constant bracket indices such as `value[0]` and `value[5]`; Rust-style or field-style tuple access such as `value.0` or `value.5` is invalid syntax and must not appear. Before submission, scan every declared identifier against Cangjie reserved keywords and rename or consistently escape any conflict. In particular, `prop` is a Cangjie reserved keyword and must not be used as a bare identifier; choose a non-keyword name instead. Cangjie decimal floating-point exponents permit forms such as `2e3` and `2.4e-1`; do not write an explicit plus sign such as `1.7e+308`. Convert integers with the documented constructor syntax `Float64(value)`; `.toFloat64()` is not a Cangjie numeric conversion API and must not appear. For every API call, verify the receiver type, member name, parameter types, and return type against the visible scaffold or supplied versioned evidence; do not invent convenience members. Verify boundary behavior, arithmetic definedness and overflow, and the exact output contract. The decoded solution_cj value must either begin with `package ` as a complete source, or begin directly with the required `public func ` declaration as a scaffold completion. In a scaffold completion, place helper declarations inside the public function; do not place imports or top-level helper declarations before it. Emit one compact raw JSON object and nothing else: no reasoning, prose, Markdown, or code fence, with `{` as the first byte and `}` as the last byte. Encode source line breaks inside the JSON string as `\\n`; raw line breaks inside a JSON string are invalid. Do not call tools or execute commands. Submit exactly one completion.\n"
}

public func ckbS4PublicStarterProtocolV1(): String {
    "Public starter interface contract: authority-bound-v1.\n"
}

public func ckbS4PublicScopeProtocolV1(): String {
    "Pre-submit audit contract: public-scope-v1.\n"
}

public func ckbS4PublicTaskLastProtocolV1(): String {
    "Pre-submit audit contract: public-task-last-v1.\n"
}

public func ckbS4PublicContractCheckProtocolV1(): String {
    "Pre-submit source check: public-contract-check-v1.\n"
}

public func ckbS4PublicContractCheckV1(): String {
    "\n\n## Public-contract source check\n\n" +
        "Before the single submission, review the actual source statically against only the public task and visible scaffold. Keep this review internal; do not emit a ledger or claim compiler execution. " +
        "For each API result and collection access, check the declared receiver, result, element and key types through the consuming expression; a Rune result does not become a String key implicitly. " +
        "Check every typed function's complete return paths: Cangjie for/while/do-while expressions have type Unit, including while(true); returns inside the loop do not change its expression type. Supply only a contract-valid result or an explicit permitted failure path, never an arbitrary numeric fallback. " +
        "For integer state updates, first ask whether the intermediate is needed by a required output or invariant, then prove it is representable before executing it. A small Bool, parity, comparison or later division does not justify an overflowing product or sum. Avoid computing unused arithmetic state. " +
        "For a condition over every item, validate the complete condition within each item before aggregating; one item's required witness cannot validate another item. " +
        "If the public operation is cyclic or rotational, check the closing last-to-first relation as well as interior neighbours. " +
        "If the public task defines a character ordinal, subtract its stated origin before applying index predicates. Implement the complete public character or separator class, rather than inferring it from one example. " +
        "Apply each check only where the public contract requires it; do not invent input restrictions, algorithms or extra acceptance conditions. Preserve all effective Rules, Skills, public interfaces and output tags. " +
        "Emit only one compact raw JSON object with solution_cj, no prose or Markdown; encode source line breaks as \\n. Do not call tools or execute commands. Submit exactly one completion.\n"
}

private func renderCkbS4PublicScopePrompt(assets: CkbS4FrozenContextAssets,
    publicTaskLast!: Bool = false): String {
    if (ckbS4FrozenAssetsDiagnostic(assets) != "ok") { return "" }
    // The framework checklist must not reactivate superseded, task-specific rules.
    let checklist = "The public task and its supplied scaffold define correctness. " +
        "Apply only Rules and Skills whose Trigger, Scope, or Applicability matches the public task. " +
        "Resolve explicit supersedes relations before applying guidance. " +
        "Do not restore superseded requirements through this checklist. " +
        "Preserve every applicable nonconflicting obligation. " +
        "Choose an implementation satisfying the effective public contract. Do not impose an algorithm, tolerance, proof condition, or fallback from unrelated or superseded guidance. " +
        "Perform one static final review of the actual implementation: check admitted input domains, empty and singleton cases, zero and sign partitions, Unicode length units, and required arithmetic intermediates. " +
        "Do not infer input restrictions from examples or from the return type. " +
        "Check every reachable return against the effective public result condition; helper names and comments do not establish correctness. " +
        "Verify each API against the visible scaffold or supplied versioned evidence, including receiver, parameters, and return type. " +
        "Preserve the required package, imports, public signature, and supplied helper interfaces. " +
        "Emit one compact raw JSON object with only solution_cj and nothing else: no reasoning, prose, Markdown, or code fence. " +
        "Encode source line breaks inside the JSON string as \\n. " +
        "The decoded solution_cj must begin with package as a complete source, or directly with the required public func declaration as a scaffold completion. " +
        "Do not call tools or execute commands. Submit exactly one completion.\n"
    let task = "\n\n## Public task\n\n" + assets.publicTask
    "## Generation protocol\n\n" + assets.protocol +
        (if (publicTaskLast) { "" } else { task }) +
        "\n\n## Student rules\n\n" + assets.rules +
        "\n\n## Student skill\n\n" + assets.skill +
        "\n\n## Frozen knowledge\n\n" + assets.knowledge +
        (if (publicTaskLast) { task } else { "" }) +
        "\n\n## Pre-submit checklist\n\n" + checklist
}

public func renderCkbS4CompletionPrompt(assets: CkbS4FrozenContextAssets): String {
    if (assets.protocol.endsWith(ckbS4PublicContractCheckProtocolV1())) {
        let prompt = renderCkbS4PublicScopePrompt(assets, publicTaskLast: true)
        return if (prompt == "") { "" } else { prompt + ckbS4PublicContractCheckV1() }
    }
    if (assets.protocol.endsWith(ckbS4PublicTaskLastProtocolV1())) {
        return renderCkbS4PublicScopePrompt(assets, publicTaskLast: true)
    }
    if (assets.protocol.endsWith(ckbS4PublicScopeProtocolV1())) {
        return renderCkbS4PublicScopePrompt(assets)
    }
    var base = renderCkbS4CompletionPromptBase(assets)
    // Old frozen assets must still render byte-for-byte; the new protocol is frozen
    // together with the authority-bound public sources before the first model call.
    if (assets.protocol.endsWith(ckbS4PublicStarterProtocolV1())) {
        base = base.replace(
            "Convert integers with the documented constructor syntax `Float64(value)`; `.toFloat64()` is not a Cangjie numeric conversion API and must not appear.",
            "Convert built-in integers with the documented constructor syntax `Float64(value)`. Library conversion members are permitted only when declared for the receiver type in the public scaffold or supplied versioned API evidence; do not infer members from other languages.")
    }
    base.replace(
        "Do not call tools or execute commands. Submit exactly one completion.\n",
        "Float64 has no `isInfinity()` or `isInfinite()` member in the target Cangjie API; reject both spellings. A local finite predicate may use `value == value && value - value == 0.0`, which rejects both NaN and infinities without an undeclared member. In a certified numeric return path, reject fallback state and identifiers such as `hasFallback` or `fallbackVal`, and reject a terminal `return certMid` or other uncertified candidate after the qualified selection. Do not call tools or execute commands. Submit exactly one completion.\n")
}

public func renderCkbS4ContextEvidenceV2(assets: CkbS4FrozenContextAssets): String {
    let hashes = [benchmarkGapSha256(assets.protocol), benchmarkGapSha256(assets.rules),
        benchmarkGapSha256(assets.skill), benchmarkGapSha256(assets.knowledge),
        benchmarkGapSha256(assets.providerCapability), benchmarkGapSha256(assets.publicTask)]
    "{\"schemaVersion\":\"ckb-completion-context-evidence-v2\",\"protocolHash\":\"${hashes[0]}\",\"rulesHash\":\"${hashes[1]}\",\"skillHash\":\"${hashes[2]}\",\"knowledgeHash\":\"${hashes[3]}\",\"providerCapabilityHash\":\"${hashes[4]}\",\"publicTaskHash\":\"${hashes[5]}\",\"studentContextCompositeHash\":\"${assets.compositeHash}\",\"combinationAuditHash\":\"${assets.combinationAuditHash}\"}"
}

public func ckbS4FrozenContextEvidenceDiagnostic(assets: CkbS4FrozenContextAssets, evidence: String): String {
    if (ckbS4FrozenAssetsDiagnostic(assets) != "ok") {
        return ckbS4FrozenAssetsDiagnostic(assets)
    }
    if (evidence != renderCkbS4ContextEvidenceV2(assets)) {
        return "context_evidence_drift"
    }
    "ok"
}

public func ckbS4GenerationProtocolDiagnostic(protocol: String, completionCount: Int64, knowledgeEntryCount: Int64,
    toolCallCount: Int64): String {
    if (protocol == "historical-agentic-v1") {
        return "ok"
    }
    if (protocol != "completion-only-v1") {
        return "generation_protocol_invalid"
    }
    if (completionCount != 1) {
        return "single_completion_required"
    }
    if (knowledgeEntryCount != 1) {
        return "completion_knowledge_entry_count_invalid"
    }
    if (toolCallCount != 0) {
        return "completion_tool_call_forbidden"
    }
    "ok"
}

public func ckbS4RulesIdentityDiagnostic(rulesHash: String, rulesTreeHash: String, rulesCount: Int64): String {
    if (!ckbS4Hash(rulesHash) || !ckbS4Hash(rulesTreeHash) || rulesCount < 1) {
        "rules_identity_invalid"
    } else {
        "ok"
    }
}

private func ckbS4String(o: JsonObject, key: String): String {
    o.get(key).getOrThrow().asString().getValue()
}

private func ckbS4Int(o: JsonObject, key: String): Int64 {
    o.get(key).getOrThrow().asInt().getValue()
}

private func ckbS4Part(value: String): String {
    "${value.toArray().size}:${value}"
}

private func ckbS4Hash(value: String): Bool {
    let runes = value.toRuneArray();
    if (runes.size != 71 || !value.startsWith("sha256:")) {
        return false
    }
    for (i in 7..71) {
        let c = runes[i];
        if (!((c >= r'0' && c <= r'9') || (c >= r'a' && c <= r'f'))) {
            return false
        }
    }
    true
}

private func ckbS4Escape(value: String): String {
    value.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t")
}
