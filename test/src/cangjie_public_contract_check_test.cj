package cangjie_community_knowledge_base_test

import std.fs.{Directory, File, Path, remove}
import std.unittest.testmacro.*

private func pcAssets(): CkbS4FrozenContextAssets {
    let a = CkbS4FrozenContextAssets()
    a.protocol = "Use exactly one completion. Do not call tools." + ckbS4PublicStarterProtocolV1() + ckbS4PublicTaskLastProtocolV1()
    a.rules = "Preserve the frozen rules exactly."
    a.skill = "Preserve the frozen skill exactly."
    a.knowledge = "Preserve the frozen knowledge exactly."
    a.providerCapability = "Preserve the frozen provider capability exactly."
    a.publicTask = "Implement the public function. 中文🙂"
    a.compositeHash = "sha256:" + String(Array<Rune>(64, repeat: r'a'))
    a.combinationAuditHash = "sha256:" + String(Array<Rune>(64, repeat: r'b'))
    a
}

@Test
public class CkbPublicContractCheckTest {
    @TestCase
    public func pc01OnlyCompleteTerminalMarkerActivatesFutureCheck(): Unit {
        let a = pcAssets()
        let heading = "## Public-contract source check\n\n"
        @Expect(renderCkbS4CompletionPrompt(a).contains(heading), false)
        a.protocol += "Pre-submit source check: public-contract-check-v1"
        @Expect(renderCkbS4CompletionPrompt(a).contains(heading), false)
        a.protocol += ".\n"
        @Expect(renderCkbS4CompletionPrompt(a).split(heading).size, 2)
        a.protocol += "suffix"
        @Expect(renderCkbS4CompletionPrompt(a).contains(heading), false)
    }

    @TestCase
    public func pc02AllPreviousProtocolGoldensRemainExact(): Unit {
        let a = pcAssets()
        @Expect(benchmarkGapSha256(renderCkbS4CompletionPrompt(a)), "sha256:b719af07ddac8c4b854db178742e248e96dffe9390b3c9204104a21a8cb6000f")
        a.protocol = "Use exactly one completion. Do not call tools." + ckbS4PublicStarterProtocolV1() + ckbS4PublicScopeProtocolV1()
        @Expect(benchmarkGapSha256(renderCkbS4CompletionPrompt(a)), "sha256:e89101bb0f32dc521074b3c42e498f542556b0b872f66a5fc2ceab432efd00d6")
        a.protocol = "Use exactly one completion. Do not call tools." + ckbS4PublicStarterProtocolV1()
        @Expect(benchmarkGapSha256(renderCkbS4CompletionPrompt(a)), "sha256:d1d3bde154fe834623384092f8f53bb97f2193e754608b9c734b106f245c1d1e")
    }

    @TestCase
    public func pc03OnlyProtocolAndTerminalAppendixChange(): Unit {
        let a = pcAssets(); let oldProtocol = a.protocol
        let oldPrompt = renderCkbS4CompletionPrompt(a)
        a.protocol += ckbS4PublicContractCheckProtocolV1()
        let prompt = renderCkbS4CompletionPrompt(a)
        @Expect(prompt, oldPrompt.replace(oldProtocol, a.protocol) + ckbS4PublicContractCheckV1())
        for (payload in [a.protocol, a.rules, a.skill, a.knowledge, a.publicTask]) {
            @Expect(prompt.split(payload).size, 2)
        }
        @Expect(prompt.contains("\n\n## Frozen knowledge\n\n" + a.knowledge + "\n\n## Public task\n\n" + a.publicTask), true)
        @Expect(prompt.endsWith(ckbS4PublicContractCheckV1()), true)
    }

    @TestCase
    public func pc04GuidanceRemainsPublicStaticAndSingleCompletion(): Unit {
        let check = ckbS4PublicContractCheckV1()
        for (forbidden in ["CJ-HUMANEVAL", "HumanEval/", "tests-plus", "[2, 1, 3]", "f(21)", "1 MiB", "98 checks"]) {
            @Expect(check.contains(forbidden), false)
        }
        for (required in ["only the public task", "statically", "key types", "type Unit", "intermediate is needed",
            "within each item", "last-to-first", "stated origin", "separator class", "extra acceptance conditions"]) {
            @Expect(check.contains(required), true)
        }
        @Expect(check.endsWith("Do not call tools or execute commands. Submit exactly one completion.\n"), true)
        @Expect(check.contains("raw JSON object with solution_cj"), true)
    }

    @TestCase
    public func pc05UnicodeLongAssetsFreezeReloadAndDecodeSafely(): Unit {
        let a = pcAssets(); a.protocol += ckbS4PublicContractCheckProtocolV1()
        let text = StringBuilder()
        for (_ in 0..2048) { text.append("中文🙂{bad JSON\n") }
        a.publicTask += text.toString()
        let root = Path("target/pc05-" + ckbCoreNowMillis().toString())
        Directory.create(root, recursive: true)
        try {
            @Expect(ckbAbcdeFreezeS4CaseAssets(root.toString(), a, true), "ok")
            File.writeTo(root.join("completion-context-evidence.json"), renderCkbS4ContextEvidenceV2(a).toArray())
            let loaded = ckbAbcdeLoadFrozenS4CaseContext(root.toString(), a.compositeHash, a.combinationAuditHash)
            @Expect(loaded.ok, true)
            @Expect(renderCkbS4CompletionPrompt(loaded.assets), renderCkbS4CompletionPrompt(a))
            File.writeTo(root.join("completion-context-evidence.json"), "{坏🙂".toArray())
            @Expect(ckbAbcdeLoadFrozenS4CaseContext(root.toString(), a.compositeHash, a.combinationAuditHash).diagnostic, "completion_context_binding_mismatch")
            let binary: Array<UInt8> = [0xff, 0x80]
            File.writeTo(root.join("public-task.md"), binary)
            @Expect(ckbAbcdeLoadFrozenS4CaseContext(root.toString(), a.compositeHash, a.combinationAuditHash).diagnostic, "invalid_response_encoding")
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func pc06InvalidAssetsAndExtraSamplesRemainRejected(): Unit {
        let a = pcAssets(); a.protocol += ckbS4PublicContractCheckProtocolV1()
        let evidence = renderCkbS4ContextEvidenceV2(a)
        a.rules += "changed"
        @Expect(ckbS4FrozenContextEvidenceDiagnostic(a, evidence), "context_evidence_drift")
        a.publicTask = ""
        @Expect(renderCkbS4CompletionPrompt(a), "")
        @Expect(ckbS4GenerationProtocolDiagnostic("completion-only-v1", 1, 1, 0), "ok")
        @Expect(ckbS4GenerationProtocolDiagnostic("completion-only-v1", 2, 1, 0), "single_completion_required")
        @Expect(ckbS4GenerationProtocolDiagnostic("completion-only-v1", 1, 1, 1), "completion_tool_call_forbidden")
    }
}
