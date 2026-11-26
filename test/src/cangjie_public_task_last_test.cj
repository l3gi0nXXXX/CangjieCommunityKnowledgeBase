package cangjie_community_knowledge_base_test

import std.fs.{Directory, File, Path, remove}
import std.unittest.testmacro.*

private func plAssets(current!: Bool = true): CkbS4FrozenContextAssets {
    let assets = CkbS4FrozenContextAssets()
    assets.protocol = "Use exactly one completion. Do not call tools." + ckbS4PublicStarterProtocolV1() +
        if (current) { "Pre-submit audit contract: public-task-last-v1.\n" } else { ckbS4PublicScopeProtocolV1() }
    assets.rules = "Preserve the frozen rules exactly."
    assets.skill = "Preserve the frozen skill exactly."
    assets.knowledge = "Preserve the frozen knowledge exactly."
    assets.providerCapability = "Preserve the frozen provider capability exactly."
    assets.publicTask = "Implement the public function. 中文🙂"
    assets.compositeHash = "sha256:" + String(Array<Rune>(64, repeat: r'a'))
    assets.combinationAuditHash = "sha256:" + String(Array<Rune>(64, repeat: r'b'))
    assets
}

@Test
public class CkbPublicTaskLastTest {
    @TestCase
    public func pl01NewLayoutRetainsEachPayloadOnceAndInOrder(): Unit {
        let assets = plAssets()
        let prompt = renderCkbS4CompletionPrompt(assets)
        let prefix = "## Generation protocol\n\n" + assets.protocol +
            "\n\n## Student rules\n\n" + assets.rules +
            "\n\n## Student skill\n\n" + assets.skill +
            "\n\n## Frozen knowledge\n\n" + assets.knowledge +
            "\n\n## Public task\n\n" + assets.publicTask +
            "\n\n## Pre-submit checklist\n\n"
        @Expect(prompt.startsWith(prefix), true)
        for (payload in [assets.protocol, assets.rules, assets.skill, assets.knowledge, assets.publicTask]) {
            @Expect(prompt.split(payload).size, 2)
        }
    }

    @TestCase
    public func pl02PublicScopeV1GoldenRemainsExact(): Unit {
        let prompt = renderCkbS4CompletionPrompt(plAssets(current: false))
        @Expect(benchmarkGapSha256(prompt),
            "sha256:e89101bb0f32dc521074b3c42e498f542556b0b872f66a5fc2ceab432efd00d6")
    }

    @TestCase
    public func pl03OnlyCompleteTerminalMarkerChangesLayout(): Unit {
        let assets = plAssets(current: false)
        assets.protocol += "Pre-submit audit contract: public-task-last-v1"
        @Expect(renderCkbS4CompletionPrompt(assets).contains("exactly one approximate-candidate selection pass"), true)
        assets.protocol += ".\n"
        let prompt = renderCkbS4CompletionPrompt(assets)
        @Expect(prompt.contains("exactly one approximate-candidate selection pass"), false)
        @Expect(prompt.contains("\n\n## Frozen knowledge\n\n" + assets.knowledge +
            "\n\n## Public task\n\n"), true)
        assets.protocol += "suffix"
        @Expect(renderCkbS4CompletionPrompt(assets).contains("exactly one approximate-candidate selection pass"), true)
    }

    @TestCase
    public func pl04LongUnicodeAndJsonShapedAssetsRemainUnchanged(): Unit {
        let assets = plAssets()
        let text = StringBuilder()
        for (_ in 0..2048) { text.append("中文🙂{bad JSON\n") }
        assets.publicTask += text.toString()
        assets.rules += "规则🙂"
        assets.skill += "技能中"
        assets.knowledge += "知识🙂"
        let before = renderCkbS4ContextEvidenceV2(assets)
        let prompt = renderCkbS4CompletionPrompt(assets)
        for (payload in [assets.protocol, assets.rules, assets.skill, assets.knowledge, assets.publicTask]) {
            @Expect(prompt.contains(payload), true)
        }
        @Expect(renderCkbS4ContextEvidenceV2(assets), before)
        @Expect(ckbS4FrozenContextEvidenceDiagnostic(assets, before), "ok")
    }

    @TestCase
    public func pl05FreezeReloadAndInvalidEncodingKeepExistingBoundaries(): Unit {
        let assets = plAssets()
        let root = Path("target/pl05-frozen-" + ckbCoreNowMillis().toString())
        Directory.create(root, recursive: true)
        try {
            @Expect(ckbAbcdeFreezeS4CaseAssets(root.toString(), assets, true), "ok")
            File.writeTo(root.join("completion-context-evidence.json"),
                (renderCkbS4ContextEvidenceV2(assets) + "\n").toArray())
            let loaded = ckbAbcdeLoadFrozenS4CaseContext(root.toString(),
                assets.compositeHash, assets.combinationAuditHash)
            @Expect(loaded.ok, true)
            @Expect(renderCkbS4CompletionPrompt(loaded.assets), renderCkbS4CompletionPrompt(assets))
            File.writeTo(root.join("completion-context-evidence.json"), "{坏🙂".toArray())
            @Expect(ckbAbcdeLoadFrozenS4CaseContext(root.toString(), assets.compositeHash,
                assets.combinationAuditHash).diagnostic, "completion_context_binding_mismatch")
            let invalid: Array<UInt8> = [0xff, 0xfe, 0x00]
            File.writeTo(root.join("public-task.md"), invalid)
            @Expect(ckbAbcdeLoadFrozenS4CaseContext(root.toString(), assets.compositeHash,
                assets.combinationAuditHash).diagnostic, "invalid_response_encoding")
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func pl06OnlyLayoutChangesNotChecklistOrSingleSampleProtocol(): Unit {
        let previous = renderCkbS4CompletionPrompt(plAssets(current: false))
        let prompt = renderCkbS4CompletionPrompt(plAssets())
        @Expect(prompt.split("## Pre-submit checklist\n\n")[1],
            previous.split("## Pre-submit checklist\n\n")[1])
        @Expect(prompt.contains("Do not call tools or execute commands."), true)
        @Expect(prompt.endsWith("Submit exactly one completion.\n"), true)
        @Expect(ckbS4GenerationProtocolDiagnostic("completion-only-v1", 1, 1, 0), "ok")
        @Expect(ckbS4GenerationProtocolDiagnostic("completion-only-v1", 2, 1, 0), "single_completion_required")
        @Expect(ckbS4GenerationProtocolDiagnostic("completion-only-v1", 1, 1, 1), "completion_tool_call_forbidden")
    }
}
