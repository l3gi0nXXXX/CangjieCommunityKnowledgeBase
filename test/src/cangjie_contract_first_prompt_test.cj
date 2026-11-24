package cangjie_community_knowledge_base_test

import std.fs.{Directory, File, Path, remove}
import std.unittest.testmacro.*

private func pcPromptAssets(task: String, current!: Bool = true): CkbS4FrozenContextAssets {
    let assets = CkbS4FrozenContextAssets()
    assets.protocol = "Use exactly one completion. Do not call tools."
    assets.rules = "Preserve the frozen rules exactly."
    assets.skill = "Preserve the frozen skill exactly."
    assets.knowledge = "Preserve the frozen knowledge exactly."
    assets.providerCapability = "Preserve the frozen provider capability exactly."
    assets.publicTask = task
    assets.compositeHash = "sha256:" + String(Array<Rune>(64, repeat: r'a'))
    assets.combinationAuditHash = "sha256:" + String(Array<Rune>(64, repeat: r'b'))
    if (current) {
        assets.protocol += ckbS4PublicStarterProtocolV1()
        assets.protocol += "Pre-submit audit contract: public-scope-v1.\n"
    }
    assets
}

private func pcChecklist(prompt: String): String {
    prompt.split("## Pre-submit checklist\n\n")[1]
}

@Test
public class CkbContractFirstPromptTest {
    @TestCase
    public func pc01PublicContractAndSupersedesGovernChecklist(): Unit {
        let prompt = renderCkbS4CompletionPrompt(pcPromptAssets("Find a real polynomial zero."))
        let checklist = pcChecklist(prompt)
        @Expect(checklist.contains("The public task and its supplied scaffold define correctness."), true)
        @Expect(checklist.contains("Resolve explicit supersedes relations before applying guidance."), true)
        @Expect(checklist.contains("Do not restore superseded requirements through this checklist."), true)
        @Expect(checklist.contains("required odd effective degree"), false)
        @Expect(checklist.contains("finite proven bound"), false)
        @Expect(checklist.contains("exactly one approximate-candidate selection pass"), false)
        @Expect(checklist.contains("all residual, correction"), false)
    }

    @TestCase
    public func pc02HistoricalPromptGoldenAndVersionedApiRemainStable(): Unit {
        let assets = pcPromptAssets("Use the supplied Decimal conversion member. 中文🙂", current: false)
        let historical = renderCkbS4CompletionPrompt(assets)
        @Expect(benchmarkGapSha256(historical),
            "sha256:47ff0c7e569e274d5dde87a5182f67a9a19adbaa5f077ad426ca8327f72303f9")
        assets.protocol += ckbS4PublicStarterProtocolV1()
        let authorityBound = renderCkbS4CompletionPrompt(assets)
        @Expect(authorityBound.contains("Library conversion members are permitted only when declared"), true)
        @Expect(authorityBound.contains("exactly one approximate-candidate selection pass"), true)
        @Expect(authorityBound.contains("Pre-submit audit contract: public-scope-v1."), false)
    }

    @TestCase
    public func pc03OnlyEffectiveGuidanceAppliesWithoutNameOrAlgorithmMandates(): Unit {
        let assets = pcPromptAssets("Implement the public function.")
        assets.rules = "Trigger: polynomial inputs only.\nA newer clause supersedes a conflicting older clause."
        assets.skill = "Applicability: the public input is text.\nPreserve complete Rune boundaries."
        let prompt = renderCkbS4CompletionPrompt(assets)
        let checklist = pcChecklist(prompt)
        @Expect(prompt.contains(assets.rules), true)
        @Expect(prompt.contains(assets.skill), true)
        @Expect(checklist.contains("Apply only Rules and Skills whose Trigger, Scope, or Applicability matches the public task."), true)
        @Expect(checklist.contains("Preserve every applicable nonconflicting obligation."), true)
        @Expect(checklist.contains("Do not impose an algorithm, tolerance, proof condition, or fallback from unrelated or superseded guidance."), true)
        @Expect(checklist.contains("hasFallback"), false)
        @Expect(checklist.contains("fallbackVal"), false)
        @Expect(checklist.contains("return certMid"), false)
        @Expect(checklist.contains("Newton"), false)
    }

    @TestCase
    public func pc04UnicodeEmojiAndLongAssetsRemainExact(): Unit {
        let text = StringBuilder()
        for (_ in 0..2048) { text.append("公开契约中文🙂") }
        let assets = pcPromptAssets(text.toString())
        assets.rules += "\n规则🙂" + text.toString()
        assets.skill += "\n技能中文🙂"
        assets.knowledge += "\n知识🙂"
        let before = renderCkbS4ContextEvidenceV2(assets)
        let prompt = renderCkbS4CompletionPrompt(assets)
        for (value in [assets.protocol, assets.publicTask, assets.rules, assets.skill, assets.knowledge]) {
            @Expect(prompt.contains(value), true)
        }
        @Expect(renderCkbS4ContextEvidenceV2(assets), before)
        @Expect(ckbS4FrozenContextEvidenceDiagnostic(assets, before), "ok")
    }

    @TestCase
    public func pc05NewProtocolFreezeReloadRendersIdentically(): Unit {
        let assets = pcPromptAssets("Process 中文🙂 according to the public contract.")
        let root = Path("target/pc05-frozen-" + ckbCoreNowMillis().toString())
        Directory.create(root, recursive: true)
        try {
            @Expect(ckbAbcdeFreezeS4CaseAssets(root.toString(), assets, true), "ok")
            File.writeTo(root.join("completion-context-evidence.json"),
                (renderCkbS4ContextEvidenceV2(assets) + "\n").toArray())
            let loaded = ckbAbcdeLoadFrozenS4CaseContext(root.toString(),
                assets.compositeHash, assets.combinationAuditHash)
            @Expect(loaded.ok, true)
            @Expect(loaded.assets.protocol, assets.protocol)
            @Expect(renderCkbS4CompletionPrompt(loaded.assets), renderCkbS4CompletionPrompt(assets))
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func pc06MalformedEvidenceAndInvalidUtf8FailClosed(): Unit {
        let assets = pcPromptAssets("Read 中文🙂 input.")
        let root = Path("target/pc06-invalid-" + ckbCoreNowMillis().toString())
        Directory.create(root, recursive: true)
        try {
            @Expect(ckbAbcdeFreezeS4CaseAssets(root.toString(), assets, true), "ok")
            File.writeTo(root.join("completion-context-evidence.json"), "{坏🙂".toArray())
            let malformed = ckbAbcdeLoadFrozenS4CaseContext(root.toString(),
                assets.compositeHash, assets.combinationAuditHash)
            @Expect(malformed.ok, false)
            @Expect(malformed.diagnostic, "completion_context_binding_mismatch")
            let binary: Array<UInt8> = [0xff, 0xfe, 0x00]
            File.writeTo(root.join("public-task.md"), binary)
            let invalid = ckbAbcdeLoadFrozenS4CaseContext(root.toString(),
                assets.compositeHash, assets.combinationAuditHash)
            @Expect(invalid.ok, false)
            @Expect(invalid.diagnostic, "invalid_response_encoding")
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func pc07SingleCompletionAndNoToolsRemainEnforced(): Unit {
        let prompt = renderCkbS4CompletionPrompt(pcPromptAssets("Implement the public function."))
        @Expect(prompt.contains("Do not call tools or execute commands."), true)
        @Expect(prompt.endsWith("Submit exactly one completion.\n"), true)
        @Expect(ckbS4GenerationProtocolDiagnostic("completion-only-v1", 1, 1, 0), "ok")
        @Expect(ckbS4GenerationProtocolDiagnostic("completion-only-v1", 2, 1, 0), "single_completion_required")
        @Expect(ckbS4GenerationProtocolDiagnostic("completion-only-v1", 1, 1, 1), "completion_tool_call_forbidden")
    }

    @TestCase
    public func pc08OnlyExactNewMarkerActivatesScopeFirstRenderer(): Unit {
        let assets = pcPromptAssets("Implement the public function.", current: false)
        assets.protocol += ckbS4PublicStarterProtocolV1()
        assets.protocol += "Pre-submit audit contract: public-scope-v1"
        @Expect(renderCkbS4CompletionPrompt(assets).contains("exactly one approximate-candidate selection pass"), true)
        assets.protocol += ".\n"
        let current = renderCkbS4CompletionPrompt(assets)
        @Expect(pcChecklist(current).contains("exactly one approximate-candidate selection pass"), false)
        @Expect(pcChecklist(current).contains("Resolve explicit supersedes relations"), true)
    }
}
