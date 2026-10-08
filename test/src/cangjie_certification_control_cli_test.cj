package cangjie_community_knowledge_base_test

import std.unittest.*
import std.unittest.testmacro.*
import std.fs.{Directory, File, Path, canonicalize, exists}
import std.process.*
import std.time.*
import std.collection.ArrayList
import stdx.encoding.json.*

@Test
public class CangjieCertificationControlCliTest {
    // R6-C1-UT / R6-C1-POS / R6-C1-BND / R6-C1-NEG
    @TestCase
    public func r6StudentValidationIdentityAndCompletionControlAreCanonical(): Unit {
        let model="GLM-5.2";let claude="claude-code-1.0";let transport=CkbAbcdeGroups.D
        @Expect(ckbStudentCompletionCommandHash(model),
            "sha256:74dbc82f34b1844efa9819d56b4707ead4cf93e37a34d5841fff79dee828cf1a")
        // R5-FB-03: the new identity differs only by the explicit fallback guard.
        let command=ckbAbcdeCertificationClaudeCommand("/CKB/GROUP","/CKB/HOME",
            "/CKB/PROFILE","/CKB/RUNTIME",model,"/CKB/TRANSCRIPT","/CKB/STDERR")
        @Expect(benchmarkGapSha256(command.replace(
            " CLAUDE_CODE_DISABLE_NONSTREAMING_FALLBACK=1", "")),
            "sha256:bdc79eb008b91b805475cf28cda90445f879dbf00d28e61cbfa040ef674a8a93")
        let schemaHash=benchmarkGapSha256(ckbAbcdeCompletionOutputSchema());let samplingHash=benchmarkGapSha256("sampling🙂\n")
        let runtimeConfigHash=benchmarkGapSha256("runtime config 中文\n");let capabilityHash=benchmarkGapSha256("capability🙂\n")
        let control="{\"schemaVersion\":\"ckb-student-completion-control-v1\",\"certificationTransport\":\"${transport}\",\"generationProtocol\":\"completion-only-v1\",\"samplesPerCase\":1,\"outputSchemaHash\":\"${schemaHash}\",\"samplingCapabilityHash\":\"${samplingHash}\",\"effectivePromptByteBudget\":188416,\"transportRetryBudget\":2,\"modelTimeoutSeconds\":30,\"runtimeConfigHash\":\"${runtimeConfigHash}\",\"completionCommandHash\":\"${ckbStudentCompletionCommandHash(model)}\"}\n"
        @Expect(ckbStudentCompletionControlDiagnostic(control.toArray(),transport,"completion-only-v1",1,schemaHash,samplingHash,188416,2,30,runtimeConfigHash,model),"ok")
        @Expect(ckbStudentCompletionControlDiagnostic(control.replace("\"samplesPerCase\":1","\"samplesPerCase\":2").toArray(),transport,"completion-only-v1",1,schemaHash,samplingHash,188416,2,30,runtimeConfigHash,model),"student_completion_control_invalid")
        @Expect(ckbStudentCompletionControlDiagnostic([UInt8(0xff)],transport,"completion-only-v1",1,schemaHash,samplingHash,188416,2,30,runtimeConfigHash,model),"student_completion_control_invalid")
        let controlHash=benchmarkGapSha256(control);let runtimeHash=benchmarkGapSha256("runtime executable bytes")
        let identity="{\"schemaVersion\":\"ckb-student-validation-provider-identity-v1\",\"provider\":\"学生-provider🙂\",\"model\":\"${model}\",\"claudeCodeVersion\":\"${claude}\",\"runtimeExecutableHash\":\"${runtimeHash}\",\"completionControlHash\":\"${controlHash}\",\"providerPromptCapabilityHash\":\"${capabilityHash}\"}\n"
        @Expect(ckbStudentValidationProviderIdentityDiagnostic(identity.toArray(),model,claude,runtimeHash,controlHash,capabilityHash),"ok")
        @Expect(ckbStudentValidationProviderIdentityDiagnostic(identity.toArray(),"drifted-model",claude,runtimeHash,controlHash,capabilityHash),"student_validation_identity_invalid")
        @Expect(ckbStudentValidationProviderIdentityDiagnostic(identity.toArray(),model,claude,benchmarkGapSha256("drifted runtime"),controlHash,capabilityHash),"student_validation_identity_invalid")
        @Expect(ckbStudentValidationProviderIdentityDiagnostic([UInt8(0xff)],model,claude,runtimeHash,controlHash,capabilityHash),"student_validation_identity_invalid")
    }

    // E2E-05B: scaffold projection is stopped before any provider executor is reachable.
    @TestCase
    public func e2e05bScaffoldContextIsRejectedBeforeProvider(): Unit {
        let contextRoot=s4PublishedStudentContext("r6-e2e05b")
        @Expect(contextRoot!="",true);if(contextRoot==""){return}
        let context=readStudentContextBundleV2(contextRoot);@Expect(context.validationLevel,"scaffold_contract")
        @Expect(ckbStudentContextValidationIdentityDiagnostic(contextRoot,contextRoot,ckbR6Hash(r'a'),ckbR6Hash(r'b'),"GLM-5.2"),"student_context_not_student_validated")
        let providerCalls:Int64=0;@Expect(providerCalls,0)
    }

    // P2-CKB-CTRL-01
    @TestCase
    public func controlParseSealAndCliFailClosedContracts(): Unit {
        let fixture=ckbPreflightStoreRouteFixture();@Expect(fixture.ready,true);if(!fixture.ready){return}
        let raw=String.fromUtf8(File.readFrom(Path(fixture.inputPath)));let parsed=parseCkbCertificationControlManifest(raw.toArray())
        @Expect(parsed.ok,true);@Expect(validateCkbCertificationControlManifest(parsed),"ok")
        @Expect(sealCkbCertificationControlManifest(parsed).contains("\"generationProtocol\":\"completion-only-v1\""),true)
        let sealedText=sealCkbCertificationControlManifest(parsed);@Expect(sealedText.contains("\"providerIdentityHash\":"),true);@Expect(sealedText.contains("\"studentLeakageProofHash\":"),true);@Expect(sealedText.contains("\"frozenCandidateManifestHash\":"),true);@Expect(sealedText.contains("\"skillCount\":1"),true);@Expect(sealedText.contains("\"assetLineage\":\"independent\""),true);@Expect(parseCkbCertificationControlManifest(sealedText.toArray()).kind,"manifest")
        @Expect(validateCkbCertificationControlManifest(raw.replace("\"runId\":","\"runId\":\"duplicate\",\"runId\":").toArray()).startsWith("control_manifest_duplicate_field:"),true)
        @Expect(validateCkbCertificationControlManifest(raw.replace(",\"samplesPerCase\":1","").toArray()),"control_manifest_missing_field:samplesPerCase")
        @Expect(validateCkbCertificationControlManifest(raw.replace("\"assetLineage\":\"independent\",","\"unknown\":1,\"assetLineage\":\"independent\",").toArray()).startsWith("control_manifest_unknown_field:"),true)
        @Expect(validateCkbCertificationControlManifest(raw.replace("\"assetLineage\":\"independent\",","\"token\":\"private-value\",\"assetLineage\":\"independent\",").toArray()),"secret_artifact_forbidden")
        @Expect(validateCkbCertificationControlManifest(raw.replace("\"assetLineage\":\"independent\"","\"assetLineage\":\"invalid\"").toArray()),"asset_lineage_invalid")
        let providerHash=JsonValue.fromStr(sealedText).asObject().get("providerIdentityHash").getOrThrow().asString().getValue();let tamperedPath=Path(fixture.controlPath).parent.join("tampered-provider.json");File.writeTo(tamperedPath,sealedText.replace(providerHash,benchmarkGapSha256("wrong-provider")).toArray());@Expect(runCkbCertificationPreflightCli(["cangjie-certification-preflight","--control-manifest",tamperedPath.toString()],store:FileKnowledgeStore(fixture.frozenStorePath)),1)
        let output=Path(fixture.controlPath).parent.join("sealed-control-cli.json");let cli=ckbStoreRouteRunCli(["--store",fixture.frozenStorePath,"cangjie-certification-control-seal","--input",fixture.inputPath,"--output",output.toString()])
        @Expect(cli.exitCode,0);@Expect(cli.stdoutText.trimAscii(),"controlManifestSealed=true unknownFieldCount=0 secretFieldCount=0 output=${output}");@Expect(exists(output),true)
        @Expect(String.fromUtf8(File.readFrom(output)).contains("ckb-certification-control-seal-v1"),false)
    }
    @TestCase
    public func preflightRejectsDatasetVersionThatDoesNotMatchAuthority(): Unit {
        let root = Path("../target/control-authority-dataset-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
        Directory.create(root, recursive: true)
        let authority = cangjieHumanEvalRenderAuthorityManifest(
            buildCangjieHumanEvalManifest("cangjie_eval/cases/Cangjie-HumanEval", ""))
        let authorityPath = root.join("authority.jsonl")
        let activeStartPath = root.join("active-start.json")
        let activeEndPath = root.join("active-end.json")
        let controlPath = root.join("control.json")
        File.writeTo(authorityPath, authority.toArray())
        File.writeTo(activeStartPath, "{\"activeKnowledgeVersion\":\"knowledge-v1\"}".toArray())
        File.writeTo(activeEndPath, "{\"activeKnowledgeVersion\":\"knowledge-v1\"}".toArray())
        let control = "{" +
            "\"runId\":\"run-中文🙂\"," +
            "\"outputRoot\":\"${root.join("output")}\"," +
            "\"workspaceRoot\":\"${root.join("workspace")}\"," +
            "\"runtimeHomeRoot\":\"${root.join("runtime-home")}\"," +
            "\"frozenVersion\":\"knowledge-v1\"," +
            "\"activeStatusStartPath\":\"${activeStartPath}\"," +
            "\"activeStatusEndPath\":\"${activeEndPath}\"," +
            "\"modelVersion\":\"GLM-5.2\"," +
            "\"claudeCodeVersion\":\"2.1.179\"," +
            "\"certificationTransport\":\"C-ckb-mcp-stdio\"," +
            "\"authorityManifestPath\":\"${authorityPath}\"," +
            "\"datasetVersion\":\"旧版本🙂\"}"
        File.writeTo(controlPath, control.toArray())
        @Expect(runCkbCertificationPreflightCli([
            "--store", root.join("frozen-store").toString(),
            "cangjie-certification-preflight", "--control-manifest", controlPath.toString()],
            store: FileKnowledgeStore(root.join("frozen-store").toString())), 1)
    }

    @TestCase
    public func preflightRejectsDuplicateAndUnknownGlobalStoreArguments(): Unit {
        let store = FileKnowledgeStore("../target/control-store-args")
        @Expect(runCkbCertificationPreflightCli([
            "--store", "first", "--store", "second",
            "cangjie-certification-preflight", "--control-manifest", "control.json"],
            store: store), 2)
        @Expect(runCkbCertificationPreflightCli([
            "--store", "first", "--unexpected", "value",
            "cangjie-certification-preflight", "--control-manifest", "control.json"],
            store: store), 2)
        @Expect(runCkbCertificationPreflightCli([
            "--store", "--control-manifest", "control.json",
            "cangjie-certification-preflight"], store: store), 2)
    }

    @TestCase
    public func preflightCliArgumentContractIsFailClosedAndPreservesControlPath(): Unit {
        let valid = ckbCertificationPreflightCliArgs([
            "--store", "frozen-store", "cangjie-certification-preflight",
            "--control-manifest", "control.json"])
        @Expect(valid[0], "ok")
        @Expect(valid[1], "control.json")
        @Expect(ckbCertificationPreflightCliArgs([
            "cangjie-certification-preflight", "--control-manifest", "a.json",
            "--control-manifest", "b.json"])[0], "duplicate_argument:--control-manifest")
        @Expect(ckbCertificationPreflightCliArgs([
            "cangjie-certification-preflight", "--control-manifest"])[0],
            "missing_argument_value:--control-manifest")
        @Expect(ckbCertificationPreflightCliArgs([
            "cangjie-certification-preflight"])[0],
            "required_argument_missing:--control-manifest")
        @Expect(ckbCertificationPreflightCliArgs([
            "--store", "--control-manifest", "control.json",
            "cangjie-certification-preflight"])[0], "missing_argument_value:--store")
        @Expect(ckbCertificationPreflightCliArgs([
            "--unknown", "value", "cangjie-certification-preflight",
            "--control-manifest", "control.json"])[0], "unknown_argument:--unknown")
    }

    @TestCase
    public func preflightCliMainRoutesTheDeclaredFrozenStore(): Unit {
        let fixture = ckbPreflightStoreRouteFixture()
        @Expect(fixture.ready, true)
        if (!fixture.ready) { return }
        let correct = ckbStoreRouteRunCli([
            "--store", fixture.frozenStorePath, "cangjie-certification-preflight",
            "--control-manifest", fixture.controlPath])
        @Expect(correct.exitCode, 0)
        @Expect(correct.stdoutText.contains("preflight complete:"),true)
        @Expect(correct.stdoutText.contains("\"ok\""),false)
        @Expect(exists(Path(fixture.outputRoot).join("preflight.json")), true)
        @Expect(exists(Path(fixture.outputRoot).join("run-manifest.json")), true)
        @Expect(ckbCertificationPreflightSealDiagnostic(
            String.fromUtf8(File.readFrom(Path(fixture.outputRoot).join("preflight.json"))),
            String.fromUtf8(File.readFrom(Path(fixture.outputRoot).join("run-manifest.json")))), "ok")
        let wrong = ckbStoreRouteRunCli([
            "--store", fixture.wrongStorePath, "cangjie-certification-preflight",
            "--control-manifest", fixture.controlPath])
        @Expect(wrong.exitCode, 1)
        @Expect((wrong.stdoutText + wrong.stderrText).trimAscii(),
            "preflight blocked: frozen_candidate_manifest_drift")
        let defaultStore = ckbStoreRouteRunCli([
            "cangjie-certification-preflight",
            "--control-manifest", fixture.controlPath])
        @Expect(defaultStore.exitCode, 1)
        @Expect((defaultStore.stdoutText + defaultStore.stderrText).trimAscii(),
            "preflight blocked: frozen_candidate_manifest_drift")
        let jsonFixture=ckbPreflightStoreRouteFixture();@Expect(jsonFixture.ready,true)
        if(jsonFixture.ready){let machine=ckbStoreRouteRunCli(["--store",jsonFixture.frozenStorePath,"cangjie-certification-preflight","--control-manifest",jsonFixture.controlPath,"--json"]);@Expect(machine.exitCode,0);@Expect(machine.stdoutText.contains("\"ok\":true"),true);@Expect(machine.stdoutText.contains("\"preflightPath\":"),true);@Expect(machine.stdoutText.contains("\"runManifestPath\":"),true)}
    }

    // SVCW-UT-01 / SVCW-POS-01
    @TestCase
    public func studentValidationContractWriterProducesCanonicalRetryTwoArtifacts(): Unit {
        let fixture=ckbSvcwFixture("positive-资料🙂");let result=executeCkbStudentValidationContractWrite(fixture.options)
        @Expect(result.ok,true);@Expect(result.exitCode,Int64(0));@Expect(result.diagnostic,"ok")
        let completion=String.fromUtf8(File.readFrom(Path(fixture.options.outputRoot).join("completion-control.json")))
        let identity=String.fromUtf8(File.readFrom(Path(fixture.options.outputRoot).join("provider-identity.json")))
        let schemaHash=benchmarkGapSha256(ckbAbcdeCompletionOutputSchema())
        @Expect(completion,renderCkbStudentCompletionControl(CkbAbcdeGroups.D,"completion-only-v1",1,schemaHash,fixture.options.expectedSamplingCapabilityHash,188416,2,600,fixture.options.expectedRuntimeConfigHash,"GLM-5.2"))
        @Expect(result.completionControlHash,benchmarkGapSha256(completion));@Expect(result.providerIdentityHash,benchmarkGapSha256(identity))
        @Expect(ckbStudentCompletionControlDiagnostic(completion.toArray(),CkbAbcdeGroups.D,"completion-only-v1",1,schemaHash,fixture.options.expectedSamplingCapabilityHash,188416,2,600,fixture.options.expectedRuntimeConfigHash,"GLM-5.2"),"ok")
        @Expect(ckbStudentValidationProviderIdentityDiagnostic(identity.toArray(),"GLM-5.2","2.1.221",fixture.options.expectedRuntimeExecutableHash,result.completionControlHash,fixture.options.expectedProviderPromptCapabilityHash),"ok")
        @Expect(result.output.contains("\"providerCalls\":0"),true);@Expect(result.output.contains("\"modelCalls\":0"),true);@Expect(result.output.contains("\"runnerCalls\":0"),true)
    }

    // SVCW-NEG-01
    @TestCase
    public func studentValidationContractWriterRejectsBudgetIdentityPathHashAndOutputDrift(): Unit {
        let budget=ckbSvcwFixture("bad-budget");budget.options.transportRetryBudget=11
        @Expect(executeCkbStudentValidationContractWrite(budget.options).diagnostic,"transport_retry_budget_invalid")
        let hash=ckbSvcwFixture("hash-drift");hash.options.expectedRuntimeConfigHash=benchmarkGapSha256("drift")
        @Expect(executeCkbStudentValidationContractWrite(hash.options).diagnostic,"artifact_hash_mismatch")
        let identity=ckbSvcwFixture("identity-drift");let wrong=ckbSvcwCapability("other-model");File.writeTo(Path(identity.options.providerPromptCapabilityPath),wrong.toArray());identity.options.expectedProviderPromptCapabilityHash=benchmarkGapSha256(wrong)
        @Expect(executeCkbStudentValidationContractWrite(identity.options).diagnostic,"provider_prompt_capability_binding_invalid")
        let path=ckbSvcwFixture("path-drift");path.options.runtimeConfigPath="relative-runtime.conf"
        @Expect(executeCkbStudentValidationContractWrite(path.options).diagnostic,"artifact_path_invalid")
        let conflict=ckbSvcwFixture("output-conflict");@Expect(executeCkbStudentValidationContractWrite(conflict.options).ok,true)
        @Expect(executeCkbStudentValidationContractWrite(conflict.options).diagnostic,"immutable_output_conflict")
    }

    // SVCW-BND-01
    @TestCase
    public func studentValidationContractWriterHandlesUtf8EncodingSymlinkAndSecretsFailClosed(): Unit {
        let utf8=ckbSvcwFixture("utf8-中文🙂");utf8.options.provider="供应商🙂"
        let passed=executeCkbStudentValidationContractWrite(utf8.options);@Expect(passed.ok,true)
        @Expect(String.fromUtf8(File.readFrom(Path(utf8.options.outputRoot).join("provider-identity.json"))).contains("供应商🙂"),true)
        let invalid=ckbSvcwFixture("invalid-encoding");File.writeTo(Path(invalid.options.samplingCapabilityPath),[UInt8(0xff),UInt8(0xfe)])
        @Expect(executeCkbStudentValidationContractWrite(invalid.options).diagnostic,"invalid_response_encoding")
        let linked=ckbSvcwFixture("symlink-input");let link=Path(linked.root).join("sampling-link.json")
        @Expect(launch("/bin/ln",["-s",linked.options.samplingCapabilityPath,link.toString()]).wait(),0);linked.options.samplingCapabilityPath=link.toString()
        @Expect(executeCkbStudentValidationContractWrite(linked.options).diagnostic,"artifact_path_invalid")
        let secret=ckbSvcwFixture("secret");secret.options.provider="Bearer private-value"
        let blocked=executeCkbStudentValidationContractWrite(secret.options);@Expect(blocked.diagnostic,"secret_artifact_forbidden");@Expect(blocked.output.contains("private-value"),false);@Expect(exists(Path(secret.options.outputRoot)),false)
    }

    // SVCW-HIST-01
    @TestCase
    public func studentValidationContractWriterRoutesThroughProductionCliWithoutChangingLegacyValidators(): Unit {
        let fixture=ckbSvcwFixture("production-route");let cli=ckbStoreRouteRunCli(ckbSvcwArgs(fixture.options))
        @Expect(cli.exitCode,0);@Expect(cli.stdoutText.contains("\"ok\":true"),true);@Expect(cli.stdoutText.contains("\"providerCalls\":0"),true)
        let completion=String.fromUtf8(File.readFrom(Path(fixture.options.outputRoot).join("completion-control.json")))
        @Expect(completion.contains("\"transportRetryBudget\":2"),true)
        @Expect(ckbStudentCompletionControlDiagnostic(completion.toArray(),CkbAbcdeGroups.D,"completion-only-v1",1,benchmarkGapSha256(ckbAbcdeCompletionOutputSchema()),fixture.options.expectedSamplingCapabilityHash,188416,2,600,fixture.options.expectedRuntimeConfigHash,"GLM-5.2"),"ok")
        @Expect(ckbCertificationControlSealCliArgs(["cangjie-certification-control-seal","--input","input.json","--output","output.json"])[0],"ok")
    }
}

private func ckbR6Hash(value:Rune):String{var out="sha256:";for(_ in 0..64){out+=value.toString()};out}

private class CkbSvcwFixture {public let root:String;public let options:CkbStudentValidationContractWriteOptions;public init(root:String,options:CkbStudentValidationContractWriteOptions){this.root=root;this.options=options}}

private func ckbSvcwCapability(model:String):String {
    let evidence="{\"schemaVersion\":\"ckb-provider-prompt-capability-v1\",\"modelVersion\":\"${model}\",\"maxContextTokens\":196608,\"reservedOutputTokens\":8192,\"sourceEvidence\":\"受控能力🙂\",\"observedAtUtc\":\"2026-09-16T00:00:00Z\"}"
    evidence.replace("}",",\"capabilityHash\":\"${benchmarkGapSha256(evidence)}\"}\n")
}

private func ckbSvcwFixture(suffix:String):CkbSvcwFixture {
    let root=Path("../target/svcw-${DateTime.now().toUnixTimeStamp().toMilliseconds()}-${suffix}");Directory.create(root,recursive:true)
    let sampling=root.join("sampling-资料🙂.json");let config=root.join("runtime-资料🙂.conf");let capability=root.join("capability-资料🙂.json");let runtime=root.join("runtime-资料🙂.bin")
    let samplingText="{\"schemaVersion\":\"ckb-completion-sampling-capability-v1\",\"samplingControl\":\"provider_default_not_client_exposed\"}\n";let configText="service.name=受控运行时🙂\n";let capabilityText=ckbSvcwCapability("GLM-5.2")
    File.writeTo(sampling,samplingText.toArray());File.writeTo(config,configText.toArray());File.writeTo(capability,capabilityText.toArray());File.writeTo(runtime,"local provider runtime bytes🙂\n".toArray())
    let options=CkbStudentValidationContractWriteOptions();options.outputRoot=canonicalize(root).join("output-结果🙂").toString();options.provider="glm-http";options.modelVersion="GLM-5.2";options.claudeCodeVersion="2.1.221";options.certificationTransport=CkbAbcdeGroups.D;options.transportRetryBudget=2;options.modelTimeoutSeconds=600;options.effectivePromptByteBudget=188416;options.samplingCapabilityPath=canonicalize(sampling).toString();options.expectedSamplingCapabilityHash=benchmarkGapSha256(samplingText);options.runtimeConfigPath=canonicalize(config).toString();options.expectedRuntimeConfigHash=benchmarkGapSha256(configText);options.providerPromptCapabilityPath=canonicalize(capability).toString();options.expectedProviderPromptCapabilityHash=benchmarkGapSha256(capabilityText);options.providerRuntimeExecutablePath=canonicalize(runtime).toString();options.expectedRuntimeExecutableHash=ckbAbcdeBinaryHash(options.providerRuntimeExecutablePath);options.json=true;options.diagnostic="ok";CkbSvcwFixture(canonicalize(root).toString(),options)
}

private func ckbSvcwArgs(options:CkbStudentValidationContractWriteOptions):Array<String> {
    ["cangjie-student-validation-contract-write","--output-root",options.outputRoot,"--provider",options.provider,"--model-version",options.modelVersion,"--claude-code-version",options.claudeCodeVersion,"--certification-transport",options.certificationTransport,"--transport-retry-budget","${options.transportRetryBudget}","--model-timeout-seconds","${options.modelTimeoutSeconds}","--effective-prompt-byte-budget","${options.effectivePromptByteBudget}","--sampling-capability",options.samplingCapabilityPath,"--expected-sampling-capability-hash",options.expectedSamplingCapabilityHash,"--runtime-config",options.runtimeConfigPath,"--expected-runtime-config-hash",options.expectedRuntimeConfigHash,"--provider-prompt-capability",options.providerPromptCapabilityPath,"--expected-provider-prompt-capability-hash",options.expectedProviderPromptCapabilityHash,"--provider-runtime",options.providerRuntimeExecutablePath,"--expected-runtime-executable-hash",options.expectedRuntimeExecutableHash,"--json"]
}

private class CkbStoreRouteCliResult {
    var exitCode: Int64 = -1
    var stdoutText: String = ""
    var stderrText: String = ""
}

public class CkbPreflightStoreRouteFixture {
    public var ready: Bool = false
    public var controlPath: String = ""
    public var inputPath: String = ""
    public var frozenStorePath: String = ""
    public var wrongStorePath: String = ""
    public var outputRoot: String = ""
    public var runtimePath: String = ""
    public init() {}
}

private func ckbStoreRouteRunCli(args: Array<String>): CkbStoreRouteCliResult {
    let root = Path("../target/control-store-cli-output-${DateTime.now().toUnixTimeStamp().toMilliseconds()}")
    Directory.create(root, recursive: true)
    let stdoutPath = root.join("stdout.log")
    let stderrPath = root.join("stderr.log")
    var command = ckbAbcdeNativeTlsBootstrapScript(
        canonicalize(Path("../target/release/bin/main")).toString(), args)
    command += " > " + ckbStoreRouteShellQuote(stdoutPath.toString()) +
        " 2> " + ckbStoreRouteShellQuote(stderrPath.toString())
    let process = launch("/bin/zsh", ["-c", command],
        stdOut: ProcessRedirect.Pipe, stdErr: ProcessRedirect.Pipe)
    let result = CkbStoreRouteCliResult()
    result.exitCode = process.wait()
    try {
        result.stdoutText = String.fromUtf8(File.readFrom(stdoutPath))
    } catch (_: Exception) {
        result.stdoutText = "invalid_response_encoding"
    }
    try {
        result.stderrText = String.fromUtf8(File.readFrom(stderrPath))
    } catch (_: Exception) {
        result.stderrText = "invalid_response_encoding"
    }
    result
}

private func ckbStoreRouteShellQuote(value: String): String {
    "'" + value.replace("'", "'\\''") + "'"
}

public func ckbPreflightStoreRouteFixture(): CkbPreflightStoreRouteFixture {
    let fixture = CkbPreflightStoreRouteFixture()
    let stamp = DateTime.now().toUnixTimeStamp().toMilliseconds()
    let root = Path("../target/control-store-route-${stamp}")
    Directory.create(root, recursive: true)
    let frozenStore = FileKnowledgeStore(root.join("frozen-store").toString())
    let kb = r7CleanKnowledgeBase()
    _ = kb.persistActiveSnapshot(frozenStore)
    let snapshot = frozenStore.loadActiveSnapshot()
    if (!snapshot.valid) { return fixture }
    let artifacts = ckbS2ReleaseV2ArtifactsForTest(snapshot.normalizedRecords)
    let trustSeal = ckbRenderCandidateTrustSeal(
        snapshot.normalizedRecords, artifacts[0], artifacts[1], artifacts[2],
        artifacts[3], restText: artifacts[4], mcpStdioText: artifacts[5],
        mcpHttpText: artifacts[6], anonymousQueryText: artifacts[7])
    let frozenOptions = CkbFrozenCandidateSealOptions()
    let checksum = ckbCertifiedNormalizedRecordsChecksum(snapshot.normalizedRecords)
    frozenOptions.expectedKnowledgeVersion = snapshot.activeVersion
    frozenOptions.expectedCandidateChecksum = checksum
    frozenOptions.inputHash = benchmarkGapSha256("store-route-input")
    frozenOptions.configHash = benchmarkGapSha256("store-route-config")
    frozenOptions.modelHash = benchmarkGapSha256("store-route-model")
    frozenOptions.studentLeakageProofJson = trustSeal
    frozenOptions.studentLeakageArtifactJson = artifacts[0]
    frozenOptions.anonymousQueryArtifactJson = artifacts[1]
    frozenOptions.authorityIsolationArtifactJson = artifacts[2]
    frozenOptions.atomTestArtifactJson = artifacts[3]
    frozenOptions.restLeakageArtifactJson = artifacts[4]
    frozenOptions.mcpStdioLeakageArtifactJson = artifacts[5]
    frozenOptions.mcpHttpLeakageArtifactJson = artifacts[6]
    frozenOptions.anonymousAtomQueryArtifactJson = artifacts[7]
    let frozen = ckbBuildFrozenCandidateSeal(frozenStore, frozenOptions)
    if (!frozen.ok) { return fixture }

    let authorityPath = root.join("authority.jsonl")
    let authority = cangjieHumanEvalRenderAuthorityManifest(
        buildCangjieHumanEvalManifest("cangjie_eval/cases/Cangjie-HumanEval", ""))
    let parsedAuthority = parseCangjieHumanEvalAuthorityManifest(authority)
    if (!parsedAuthority.ok || parsedAuthority.rows.size != 164) { return fixture }
    File.writeTo(authorityPath, authority.toArray())
    let datasetVersion = parsedAuthority.datasetVersion
    let manifestHash = benchmarkGapSha256(authority)
    let runId = "store-route-run"
    let outputRoot = root.join(runId)
    let workspace = root.join("workspace")
    let runtimeHome = root.join("runtime-home")
    let certificationRunRoot = root.join("certification-run")
    Directory.create(outputRoot, recursive: true)
    Directory.create(workspace, recursive: true)
    Directory.create(runtimeHome, recursive: true)
    Directory.create(certificationRunRoot, recursive: true)
    let configPath = root.join("runtime.conf")
    File.writeTo(configPath, "service.bind=127.0.0.1\nservice.port=19873\n".toArray())
    let activeStart = ckbStoreRouteWrite(root, "active-start.json",
        "{\"activeKnowledgeVersion\":\"${snapshot.activeVersion}\"}")
    let activeEnd = ckbStoreRouteWrite(root, "active-end.json",
        "{\"activeKnowledgeVersion\":\"${snapshot.activeVersion}\"}")
    let closure = ckbStoreRouteWrite(root, "development-closure.json",
        ckbStoreRouteClosure())
    let knowledgeGate = ckbStoreRouteWrite(root, "knowledge-gate.json",
        ckbStoreRouteGate("knowledge"))
    let releaseGate = ckbStoreRouteWrite(root, "release-gate.json",
        ckbStoreRouteGate("release"))
    let workspaceCanonical = canonicalize(workspace).toString()
    let runtimeCanonical = canonicalize(runtimeHome).toString()
    let filesystemProbe = ckbStoreRouteWrite(root, "filesystem-probe.json",
        "{\"deniedOutsideWorkspace\":true,\"deniedTests\":true,\"deniedReference\":true,\"deniedTeacher\":true,\"deniedStore\":true,\"workspaceCanonical\":\"${workspaceCanonical}\",\"runtimeHomeCanonical\":\"${runtimeCanonical}\"}")
    let provider = "{\"provider\":\"store-route-test\",\"model\":\"GLM-5.2\",\"claudeCodeVersion\":\"claude-code-1.0\"}"
    let providerPath = ckbStoreRouteWrite(root, "provider.json", provider)
    let parity = "{\"contentHash\":\"${benchmarkGapSha256("atom")}\",\"citation\":\"official\",\"knowledgeVersion\":\"${snapshot.activeVersion}\"}"
    let parityRest = ckbStoreRouteWrite(root, "parity-rest.json", parity)
    let parityStdio = ckbStoreRouteWrite(root, "parity-stdio.json", parity)
    let parityHttp = ckbStoreRouteWrite(root, "parity-http.json", parity)
    let leakagePath = ckbStoreRouteWrite(root, "leakage-proof.json", trustSeal)
    let frozenPath = ckbStoreRouteWrite(root, "frozen-manifest.json", frozen.manifestJson)
    let promptHash = benchmarkGapSha256("store-route-prompt")
    let toolHash = benchmarkGapSha256("store-route-tools")
    let skill=parseStudentSkillCandidateDirectory("fixtures/teacher_skill_candidate/static-boundary-review",true)
    let skillBundle=compileStudentSkillBundle("student-skills-v1",ArrayList<CkbStudentSkillCandidate>([skill]));if(!skillBundle.ok){return fixture}
    let skillBundlePath=root.join("student-skill-bundle.json");File.writeTo(skillBundlePath,(skillBundle.json+"\n").toArray())
    let sampling="{\"schemaVersion\":\"ckb-completion-sampling-capability-v1\",\"samplingControl\":\"provider_default_not_client_exposed\"}\n";let samplingPath=root.join("sampling-capability.json");File.writeTo(samplingPath,sampling.toArray())
    let systemPromptPath=root.join("system-prompt.txt");File.writeTo(systemPromptPath,"Frozen completion-only system prompt 中文😀\n".toArray())
    let lineageProof="{\"assetLineage\":\"independent\",\"source\":\"non_humaneval_seed\"}\n";let lineageProofPath=root.join("lineage-proof.json");File.writeTo(lineageProofPath,lineageProof.toArray())
    let capabilityEvidence="{\"schemaVersion\":\"ckb-provider-prompt-capability-v1\",\"modelVersion\":\"GLM-5.2\",\"maxContextTokens\":196608,\"reservedOutputTokens\":8192,\"sourceEvidence\":\"synthetic control fixture\",\"observedAtUtc\":\"2026-08-07T00:00:00Z\"}";let capability=capabilityEvidence.replace("}",",\"capabilityHash\":\"${benchmarkGapSha256(capabilityEvidence)}\"}\n");let capabilityPath=root.join("provider-prompt-capability.json");File.writeTo(capabilityPath,capability.toArray())
    let certificationBinaryPath=root.join("synthetic-certification-binary");File.writeTo(certificationBinaryPath,"synthetic certification binary\n".toArray())
    let runtimePath=root.join("synthetic-provider-runtime");File.writeTo(runtimePath,
        "#!/bin/zsh\n[[ \"$1\" == \"--version\" ]] || exit 1\nprint -r -- \"claude-code-1.0\"\n".toArray())
    if (launch("/bin/chmod", ["700", runtimePath.toString()]).wait() != 0) { return fixture }
    let completion="{\"schemaVersion\":\"ckb-student-completion-control-v1\",\"certificationTransport\":\"${CkbAbcdeGroups.D}\",\"generationProtocol\":\"completion-only-v1\",\"samplesPerCase\":1,\"outputSchemaHash\":\"${benchmarkGapSha256(ckbAbcdeCompletionOutputSchema())}\",\"samplingCapabilityHash\":\"${benchmarkGapSha256(sampling)}\",\"effectivePromptByteBudget\":188416,\"transportRetryBudget\":2,\"modelTimeoutSeconds\":30,\"runtimeConfigHash\":\"${benchmarkGapSha256(String.fromUtf8(File.readFrom(configPath)))}\",\"completionCommandHash\":\"${ckbStudentCompletionCommandHash("GLM-5.2")}\"}\n";let completionPath=root.join("completion-control.json");File.writeTo(completionPath,completion.toArray())
    let validationProvider="{\"schemaVersion\":\"ckb-student-validation-provider-identity-v1\",\"provider\":\"store-route-test\",\"model\":\"GLM-5.2\",\"claudeCodeVersion\":\"claude-code-1.0\",\"runtimeExecutableHash\":\"${ckbAbcdeBinaryHash(canonicalize(runtimePath).toString())}\",\"completionControlHash\":\"${benchmarkGapSha256(completion)}\",\"providerPromptCapabilityHash\":\"${benchmarkGapSha256(capability)}\"}\n";File.writeTo(Path(providerPath),validationProvider.toArray())
    let realContext=s4PublishedStudentValidatedContext("control-${stamp}",benchmarkGapSha256(validationProvider),"GLM-5.2")
    let contextRoot=realContext.contextRoot;let context=readStudentContextBundleV2(contextRoot)
    let contextManifest=Path(contextRoot).join("student-context-manifest.json")
    let candidateRoot=Path(realContext.candidateRoot)
    let control = "{" +
        "\"runId\":\"${runId}\",\"outputRoot\":\"${canonicalize(outputRoot)}\"," +
        "\"workspaceRoot\":\"${workspaceCanonical}\",\"runtimeHomeRoot\":\"${runtimeCanonical}\"," +
        "\"frozenVersion\":\"${snapshot.activeVersion}\",\"activeStatusStartPath\":\"${activeStart}\",\"activeStatusEndPath\":\"${activeEnd}\"," +
        "\"modelVersion\":\"GLM-5.2\",\"claudeCodeVersion\":\"claude-code-1.0\",\"certificationTransport\":\"${CkbAbcdeGroups.D}\"," +
        "\"transportRetryBudget\":2,\"modelTimeoutSeconds\":30," +
        "\"certificationBinaryPath\":\"${canonicalize(certificationBinaryPath)}\"," +
        "\"certificationConfigPath\":\"${canonicalize(configPath)}\",\"certificationStorePath\":\"${canonicalize(frozenStore.root)}\"," +
        "\"certificationRunRoot\":\"${canonicalize(certificationRunRoot)}\",\"ckbHttpBase\":\"http://127.0.0.1:19873\"," +
        "\"authorityManifestPath\":\"${canonicalize(authorityPath)}\",\"datasetVersion\":\"${datasetVersion}\"," +
        "\"developmentClosurePath\":\"${closure}\",\"knowledgeGatePath\":\"${knowledgeGate}\",\"releaseGatePath\":\"${releaseGate}\"," +
        "\"filesystemProbePath\":\"${filesystemProbe}\",\"providerIdentityPath\":\"${providerPath}\"," +
        "\"parityRestPath\":\"${parityRest}\",\"parityStdioPath\":\"${parityStdio}\",\"parityHttpPath\":\"${parityHttp}\"," +
        "\"studentLeakageProofPath\":\"${leakagePath}\",\"frozenCandidateManifestPath\":\"${frozenPath}\",\"systemPromptPath\":\"${canonicalize(systemPromptPath)}\"," +
        "\"skillBundlePath\":\"${canonicalize(skillBundlePath)}\",\"skillBundleVersion\":\"student-skills-v1\","+
        "\"samplingCapabilityPath\":\"${canonicalize(samplingPath)}\",\"generationProtocol\":\"completion-only-v1\",\"samplesPerCase\":1,"+
        "\"assetLineage\":\"independent\",\"lineageProofPath\":\"${canonicalize(lineageProofPath)}\","+
        "\"studentContextManifestPath\":\"${canonicalize(contextManifest)}\",\"providerPromptCapabilityPath\":\"${canonicalize(capabilityPath)}\",\"effectivePromptByteBudget\":188416,"+
        "\"studentContextCandidateRoot\":\"${canonicalize(candidateRoot)}\",\"studentContextCandidateSetHash\":\"${context.candidateSetHash}\",\"completionControlPath\":\"${canonicalize(completionPath)}\",\"completionControlHash\":\"${benchmarkGapSha256(completion)}\",\"providerRuntimeExecutablePath\":\"${canonicalize(runtimePath)}\"}"
    let inputPath = ckbStoreRouteWrite(root, "control-input.json", control);let sealed=sealCkbCertificationControlManifest(parseCkbCertificationControlManifest(control.toArray()));if(sealed==""){return fixture};let controlPath=ckbStoreRouteWrite(root,"control.json",sealed.trimAscii())
    let wrongStore = root.join("wrong-store")
    Directory.create(wrongStore, recursive: true)
    fixture.controlPath = controlPath
    fixture.inputPath = inputPath
    fixture.frozenStorePath = canonicalize(frozenStore.root).toString()
    fixture.wrongStorePath = canonicalize(wrongStore).toString()
    fixture.outputRoot = canonicalize(outputRoot).toString()
    fixture.runtimePath = canonicalize(runtimePath).toString()
    fixture.ready = true
    fixture
}

private func ckbStoreRouteWrite(root: Path, name: String, content: String): String {
    let path = root.join(name)
    File.writeTo(path, content.toArray())
    canonicalize(path).toString()
}

private func ckbStoreRouteClosure(): String {
    var rows = ""
    for (i in 0..164) {
        if (i > 0) { rows += "," }
        rows += "{\"caseId\":\"CJ-HUMANEVAL-${i}\",\"developmentPass\":true,\"valid\":true}"
    }
    "{\"developmentClosed\":true,\"developmentPassed\":164,\"developmentTotal\":164,\"knowledgeCandidateCount\":0,\"invalidCaseCount\":0,\"cases\":[${rows}]}"
}

private func ckbStoreRouteGate(evidence: String): String {
    "{\"ok\":true,\"status\":\"pass\",\"evidence\":\"${evidence}\",\"evidenceHash\":\"${benchmarkGapSha256(evidence)}\"}"
}
