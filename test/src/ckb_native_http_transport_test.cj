package cangjie_community_knowledge_base_test

import std.collection.ArrayList
import std.fs.{Directory, File, Path, exists}
import std.process.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class CkbNativeHttpTransportTest {
    @TestCase
    public func p5S2B01RetryRecomputesRemainingWithoutDoubleFlush(): Unit {
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(440000, 5000), 435000)
        @Expect(ckbSchedulerWorkerResultFlushMarginMillisForTask("cangjie_release_full_sync"), 5000)
        @Expect(ckbSchedulerWorkerResultFlushMarginMillisForTask("docs_probe_30d"), 5000)
        @Expect(ckbSchedulerWorkerUsesStrictFlushReservation("cangjie_release_full_sync"), true)
        @Expect(ckbSchedulerWorkerUsesStrictFlushReservation("docs_probe_30d"), false)
        let boundaryNow: Int64 = 100000
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(boundaryNow + 4999, 5000, nowMillis: boundaryNow), boundaryNow - 1)
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(boundaryNow + 5000, 5000, nowMillis: boundaryNow), boundaryNow)
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(boundaryNow + 5001, 5000, nowMillis: boundaryNow), boundaryNow + 1)
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(boundaryNow + 4999, 5000, nowMillis: boundaryNow) <= boundaryNow, true)
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(boundaryNow + 5000, 5000, nowMillis: boundaryNow) <= boundaryNow, true)
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(boundaryNow + 5001, 5000, nowMillis: boundaryNow) <= boundaryNow, false)
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(boundaryNow + 500, 5000, nowMillis: boundaryNow, strictReservation: false), boundaryNow + 500)
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(boundaryNow + 5000, 5000, nowMillis: boundaryNow, strictReservation: false), boundaryNow + 5000)
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(boundaryNow + 5001, 5000, nowMillis: boundaryNow, strictReservation: false), boundaryNow + 1)
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(boundaryNow + 6000, 5000, nowMillis: boundaryNow, strictReservation: false), boundaryNow + 1000)
        @Expect(ckbHttpAttemptTimeoutMillis(10000, 1000, 1000), 0)
        @Expect(ckbHttpAttemptTimeoutMillis(10000, 1001, 1000), 1)
        @Expect(ckbHttpAttemptTimeoutMillis(10000, 5999, 1000), 4999)
        @Expect(ckbHttpAttemptTimeoutMillis(10000, 6000, 1000), 5000)
        @Expect(ckbHttpAttemptTimeoutMillis(10000, 10999, 1000), 9999)
        @Expect(ckbHttpAttemptTimeoutMillis(10000, 11000, 1000), 10000)

        let config = CkbRuntimeConfig()
        config.networkEnabled = true
        let request = SourceRequestBuilder().gitCodeOrgRepos("cangjie")
        request.retryCount = 3
        request.timeoutMillis = 1000
        request.deadlineAtMillis = 1500
        let clock = P5S2SequenceMillisClock()
        clock.add(1000)
        clock.add(1200)
        clock.add(1499)
        clock.add(1500)
        let executor = NativeContractSequenceHttpExecutor()
        executor.add(500, "{\"message\":\"服务暂不可用 中文🙂\"}", "application/json", "http_500", 0)
        executor.add(500, "{\"message\":\"malformed_json invalid_response_encoding\"}", "application/json", "http_500", 0)

        let fetch = HttpSourceFetchRunner(config, executor, clock).fetch(request)

        @Expect(fetch.ok, false)
        @Expect(fetch.status, "fetch_deadline_exceeded")
        @Expect(fetch.attempts, 2)
        @Expect(executor.calls, 2)
        @Expect(executor.seenTimeouts.size, 2)
        @Expect(executor.seenTimeouts[0], 500)
        @Expect(executor.seenTimeouts[1], 1)

        let expiredRequest = SourceRequestBuilder().gitCodeOrgRepos("cangjie")
        expiredRequest.retryCount = 3
        expiredRequest.timeoutMillis = 1000
        expiredRequest.deadlineAtMillis = 2000
        let expiredClock = P5S2SequenceMillisClock()
        expiredClock.add(2000)
        let expiredExecutor = NativeContractSequenceHttpExecutor()
        expiredExecutor.add(200, "[]", "application/json", "http_200", 0)
        let expired = HttpSourceFetchRunner(config, expiredExecutor, expiredClock).fetch(expiredRequest)

        @Expect(expired.status, "fetch_deadline_exceeded")
        @Expect(expired.attempts, 0)
        @Expect(expiredExecutor.calls, 0)

        let lastAttemptRequest = SourceRequestBuilder().gitCodeOrgRepos("cangjie")
        lastAttemptRequest.retryCount = 0
        lastAttemptRequest.timeoutMillis = 1000
        lastAttemptRequest.deadlineAtMillis = 3000
        let lastAttemptClock = P5S2SequenceMillisClock()
        lastAttemptClock.add(2500)
        lastAttemptClock.add(3000)
        let lastAttemptExecutor = NativeContractSequenceHttpExecutor()
        lastAttemptExecutor.add(200, "[]", "application/json", "http_200", 0)
        let lastAttempt = HttpSourceFetchRunner(config, lastAttemptExecutor, lastAttemptClock).fetch(lastAttemptRequest)

        @Expect(lastAttempt.status, "fetch_deadline_exceeded")
        @Expect(lastAttempt.ok, false)
        @Expect(lastAttempt.attempts, 1)
        @Expect(lastAttemptExecutor.calls, 1)
        @Expect(lastAttemptExecutor.seenTimeouts[0], 500)
    }

    @TestCase
    public func p5S2B02FlushBoundaryProcessIsolationIsDeterministic(): Unit {
        let boundaryRoot = "target/p5-s2-b01-flush-boundary"
        nativeP5S2EnsureEmptyDir(boundaryRoot)
        let marker = "${boundaryRoot}/worker-launched"
        let worker = "${boundaryRoot}/must-not-launch.zsh"
        File.writeTo(Path(worker), "#!/bin/zsh\n: > '${marker}'\nexit 99\n".toArray())
        @Expect(launch("/bin/chmod", ["700", worker]).wait(), 0)
        let boundaryStore = FileKnowledgeStore("${boundaryRoot}/store")
        let boundaryRunner = ProcessIsolatedSchedulerTaskRunner(newOfflineKnowledgeBase(), CkbRuntimeConfig(), boundaryStore, "", "${boundaryRoot}/store", DisabledNetworkFetchRunner(), worker)
        let flushMinusOne = boundaryRunner.runTask("cangjie_release_full_sync", "0", ckbCoreNowMillis() + 4999)

        @Expect(flushMinusOne.status, "bootstrap_deadline_exceeded")
        @Expect(exists(Path(marker)), false)
        @Expect(nativeP5S2SidecarCount("${boundaryRoot}/store/metadata/scheduler-workers") > 0, true)
    }

    @TestCase
    public func p5S2B03ExactFlushBoundaryDoesNotLaunchWorker(): Unit {
        let flushRoot = "target/p5-s2-b01-flush-exact"
        nativeP5S2EnsureEmptyDir(flushRoot)
        let flushMarker = "${flushRoot}/worker-launched"
        let flushWorker = "${flushRoot}/must-not-launch.zsh"
        File.writeTo(Path(flushWorker), "#!/bin/zsh\n: > '${flushMarker}'\nexit 99\n".toArray())
        @Expect(launch("/bin/chmod", ["700", flushWorker]).wait(), 0)
        let flushStore = FileKnowledgeStore("${flushRoot}/store")
        let flushRunner = ProcessIsolatedSchedulerTaskRunner(newOfflineKnowledgeBase(), CkbRuntimeConfig(), flushStore, "", "${flushRoot}/store", DisabledNetworkFetchRunner(), flushWorker)
        let flushExact = flushRunner.runTask("cangjie_release_full_sync", "0", ckbCoreNowMillis() + 5000)

        @Expect(flushExact.status, "bootstrap_deadline_exceeded")
        @Expect(exists(Path(flushMarker)), false)
        @Expect(nativeP5S2SidecarCount("${flushRoot}/store/metadata/scheduler-workers") > 0, true)
    }

    @TestCase
    public func p5S2B04LegacyConditionalFlushPassesReducedDeadline(): Unit {
        let now:Int64=100000;let hardDeadline=now+6000
        @Expect(ckbSchedulerWorkerUsesStrictFlushReservation("docs_probe_30d"),false)
        @Expect(ckbSchedulerWorkerSoftDeadlineAtMillis(hardDeadline,5000,nowMillis:now,strictReservation:false),hardDeadline-5000)
    }

    @TestCase
    public func httpRunnerKeepsStatusMappingAndRetryWithoutCurlExitDependency(): Unit {
        let config = CkbRuntimeConfig()
        config.networkEnabled = true
        let request = SourceRequestBuilder().gitCodeOrgRepos("cangjie")
        request.retryCount = 2
        let executor = NativeContractSequenceHttpExecutor()
        executor.add(500, "{\"message\":\"server down\"}", "application/json", "http_500", 0)
        executor.add(200, "[{\"path\":\"stdx\",\"public\":true,\"namespace\":{\"path\":\"cangjie\"}}]", "application/json", "http_200", 0)

        let fetch = HttpSourceFetchRunner(config, executor: executor).fetch(request)

        @Expect(fetch.ok, true)
        @Expect(fetch.status, "ok")
        @Expect(fetch.statusCode, 200)
        @Expect(fetch.attempts, 2)
        @Expect(executor.calls, 2)
        @Expect(fetch.curlExitCode, 0)
        @Expect(fetch.transportDiagnostic.contains("curl"), false)
    }

    @TestCase
    public func httpRunnerUsesNativeSafeGitCodeBranchUrlForSlashRefs(): Unit {
        let config = CkbRuntimeConfig()
        config.networkEnabled = true
        let request = SourceRequestBuilder().gitCodeBranchNativeSafe("Cangjie/cangjie_runtime", "release/1.0")
        let executor = NativeContractSequenceHttpExecutor()
        executor.add(200, "{\"name\":\"release/1.0\",\"commit\":{\"id\":\"0123456789abcdef0123456789abcdef01234567\"}}", "application/json", "http_200", 0)

        let fetch = HttpSourceFetchRunner(config, executor: executor).fetch(request)

        @Expect(fetch.ok, true)
        @Expect(fetch.status, "ok")
        @Expect(executor.calls, 1)
        @Expect(executor.seenUrls[0].contains("/branches/release%252F1.0"), true)
        @Expect(executor.seenUrls[0].contains("/branches/release%2F1.0"), false)
        @Expect(executor.seenUrls[0].contains("/branches/release/1.0"), false)
    }

    @TestCase
    public func httpRunnerMapsNativeTimeoutDiagnosticWithoutCurlExitCode(): Unit {
        let config = CkbRuntimeConfig()
        config.networkEnabled = true
        let request = SourceRequestBuilder().gitCodeOrgRepos("cangjie")
        request.retryCount = 1
        let executor = NativeContractSequenceHttpExecutor()
        executor.addNativeTransportFailure("timeout", "native request timed out while connecting to api.gitcode.com")
        executor.addNativeTransportFailure("timeout", "native request timed out while connecting to api.gitcode.com")

        let fetch = HttpSourceFetchRunner(config, executor: executor).fetch(request)

        @Expect(fetch.ok, false)
        @Expect(fetch.status, "timeout")
        @Expect(fetch.statusCode, 0)
        @Expect(fetch.attempts, 2)
        @Expect(fetch.transportErrorClass, "timeout")
        @Expect(fetch.transportDiagnostic.contains("api.gitcode.com"), true)
        @Expect(fetch.transportDiagnostic.contains("curl"), false)
        @Expect(fetch.curlExitCode, 0)
    }

    @TestCase
    public func p4U3HttpRunnerMapsThrownNativeTimeoutToStructuredFetchFailure(): Unit {
        let config = CkbRuntimeConfig()
        config.networkEnabled = true
        let request = SourceRequestBuilder().gitCodeOrgRepos("cangjie")
        request.retryCount = 1
        let executor = ThrowingNativeContractHttpExecutor("Read response timeout 中文🙂 Authorization: Bearer secret-token")

        let fetch = HttpSourceFetchRunner(config, executor: executor).fetch(request)

        @Expect(fetch.ok, false)
        @Expect(fetch.status, "timeout")
        @Expect(fetch.statusCode, 0)
        @Expect(fetch.attempts, 2)
        @Expect(fetch.transportErrorClass, "timeout")
        @Expect(fetch.transportDiagnostic.contains("timeout"), true)
        @Expect(fetch.transportDiagnostic.contains("secret-token"), false)
    }

    @TestCase
    public func p4U4HttpRunnerMapsThrownDnsAndTlsToTransportError(): Unit {
        let config = CkbRuntimeConfig()
        config.networkEnabled = true
        let dnsRequest = SourceRequestBuilder().gitCodeOrgRepos("cangjie")
        let tlsRequest = SourceRequestBuilder().gitCodeOrgRepos("cangjie")

        let dns = HttpSourceFetchRunner(config, executor: ThrowingNativeContractHttpExecutor("Failed to resolve address api.gitcode.com")).fetch(dnsRequest)
        let tls = HttpSourceFetchRunner(config, executor: ThrowingNativeContractHttpExecutor("TLS handshake failed certificate hostname mismatch")).fetch(tlsRequest)

        @Expect(dns.ok, false)
        @Expect(dns.status, "transport_error")
        @Expect(dns.transportErrorClass, "dns")
        @Expect(tls.ok, false)
        @Expect(tls.status, "transport_error")
        @Expect(tls.transportErrorClass, "tls_hostname_mismatch")
    }

    @TestCase
    public func httpRunnerMapsAuthRateLimitNotFoundAndServerStatuses(): Unit {
        let config = CkbRuntimeConfig()
        config.networkEnabled = true
        let request = SourceRequestBuilder().gitCodeOrgRepos("cangjie")
        request.retryCount = 0

        let unauthorized = HttpSourceFetchRunner(config, executor: singleStatusExecutor(401, "http_401", 0)).fetch(request)
        let forbidden = HttpSourceFetchRunner(config, executor: singleStatusExecutor(403, "http_403", 0)).fetch(request)
        let missing = HttpSourceFetchRunner(config, executor: singleStatusExecutor(404, "http_404", 0)).fetch(request)
        let limited = HttpSourceFetchRunner(config, executor: singleStatusExecutor(429, "http_429", 60)).fetch(request)
        let server = HttpSourceFetchRunner(config, executor: singleStatusExecutor(503, "http_503", 0)).fetch(request)

        @Expect(unauthorized.status, "auth_degraded")
        @Expect(forbidden.status, "auth_degraded")
        @Expect(missing.status, "not_found")
        @Expect(limited.status, "rate_limited")
        @Expect(limited.retryAfterSeconds, 60)
        @Expect(server.status, "server_error")
        @Expect(unauthorized.curlExitCode, 0)
        @Expect(limited.curlExitCode, 0)
        @Expect(server.curlExitCode, 0)
    }

    @TestCase
    public func networkDisabledStopsBeforeExecutorAndBeforeCredentialRead(): Unit {
        let config = CkbRuntimeConfig()
        config.networkEnabled = false
        config.gitCodeAuthMode = "token"
        config.gitCodeTokenFile = "target/ckb-native-http-test-missing-token"
        let executor = NativeContractSequenceHttpExecutor()
        executor.add(200, "{}", "application/json", "http_200", 0)

        let fetch = HttpSourceFetchRunner(config, executor: executor).fetch(SourceRequestBuilder().gitCodeOrgRepos("cangjie"))

        @Expect(fetch.ok, false)
        @Expect(fetch.status, "network_disabled")
        @Expect(fetch.body, "")
        @Expect(executor.calls, 0)
    }

    @TestCase
    public func gitCodeAuthHeadersAreInjectedOnlyForGitCodeAndNeverRenderedInSummary(): Unit {
        let tokenPath = "target/ckb-native-http-test-token.fixture"
        File.writeTo(Path(tokenPath), "native-token-secret\n".toArray())
        let config = CkbRuntimeConfig()
        config.networkEnabled = true
        config.gitCodeAuthMode = "token"
        config.gitCodeAuthHeader = "both"
        config.gitCodeTokenFile = tokenPath
        let gitCodeExecutor = NativeContractSequenceHttpExecutor()
        gitCodeExecutor.add(200, "{}", "application/json", "http_200", 0)
        let docsExecutor = NativeContractSequenceHttpExecutor()
        docsExecutor.add(200, "<html></html>", "text/html", "http_200", 0)
        let builder = SourceRequestBuilder()

        let gitCodeFetch = HttpSourceFetchRunner(config, executor: gitCodeExecutor).fetch(builder.gitCodeRepo("cangjie/stdx"))
        let docsFetch = HttpSourceFetchRunner(config, executor: docsExecutor).fetch(builder.docs("https://docs.cangjie-lang.cn/docs/1.0.0/"))
        let summary = config.redactedSummary()

        @Expect(gitCodeFetch.ok, true)
        @Expect(gitCodeExecutor.seenHeaders.size, 2)
        @Expect(gitCodeExecutor.seenHeaders[0], "PRIVATE-TOKEN: native-token-secret")
        @Expect(gitCodeExecutor.seenHeaders[1], "Authorization: Bearer native-token-secret")
        @Expect(docsFetch.ok, true)
        @Expect(docsExecutor.seenHeaders.size, 0)
        @Expect(summary.contains("gitcode.token=present"), true)
        @Expect(summary.contains("native-token-secret"), false)
        @Expect(summary.contains(tokenPath), false)
    }

    @TestCase
    public func redactionRemovesNativeSecretsCookiesProxyCredentialsAndLocalPaths(): Unit {
        let text = "Authorization: Bearer native-token-secret\nPRIVATE-TOKEN: second-secret\nCookie: SESSION=cookie-secret\nproxy=http://user:proxy-secret@127.0.0.1:7897\nurl=https://api.gitcode.com/api/v5?access_token=query-secret&token=query-token\npath=/Users/example/work/private/ckb-live.conf"

        let redacted = redactSensitive(text)

        @Expect(redacted.contains("native-token-secret"), false)
        @Expect(redacted.contains("second-secret"), false)
        @Expect(redacted.contains("cookie-secret"), false)
        @Expect(redacted.contains("proxy-secret"), false)
        @Expect(redacted.contains("query-secret"), false)
        @Expect(redacted.contains("query-token"), false)
        @Expect(redacted.contains("/Users/example"), false)
        @Expect(redacted.contains("[local-path-redacted]"), true)
        @Expect(redacted.contains("Authorization"), true)
        @Expect(redacted.contains("Cookie"), true)
    }

    @TestCase
    public func nativeExceptionClassifierSeparatesDnsAndTlsDiagnostics(): Unit {
        @Expect(ckbNativeHttpClassifyException("Failed to resolve address example.invalid").transportErrorClass, "dns")
        @Expect(ckbNativeHttpClassifyException("resolve address api.gitcode.com failed").transportErrorClass, "dns")
        @Expect(ckbNativeHttpClassifyException("nodename nor servname provided, or not known").transportErrorClass, "dns")
        @Expect(ckbNativeHttpClassifyException("Name or service not known").transportErrorClass, "dns")
        @Expect(ckbNativeHttpClassifyException("TLS handshake failed (client): certificate verify failed (134), TLS alert unknown CA(F)").transportErrorClass, "tls_unknown_ca")
        @Expect(ckbNativeHttpClassifyException("certificate hostname mismatch").transportErrorClass, "tls_hostname_mismatch")
        @Expect(ckbNativeHttpClassifyException("certificate has expired").transportErrorClass, "tls_expired_certificate")
        @Expect(ckbNativeHttpClassifyException("Can not load openssl library or function CRYPTO_get_ex_new_index.").transportErrorClass, "tls_runtime")
        @Expect(ckbNativeHttpClassifyException("TLS handshake failed").transportErrorClass, "tls_handshake_failed")
    }

    @TestCase
    public func nativeTlsBootstrapEnvIncludesNativeRuntimeFallbacksWithoutCaBundleWork(): Unit {
        let script = ckbNativeTlsBootstrapEnvScript()

        @Expect(script.contains("CKB_NATIVE_TLS_BOOTSTRAPPED=1"), true)
        @Expect(script.contains("/opt/homebrew/opt/openssl@3/lib"), true)
        @Expect(script.contains("/opt/homebrew/opt/openssl@3.5/lib"), true)
        @Expect(script.contains("/usr/local/opt/openssl@3/lib"), true)
        @Expect(script.contains("CKB_CJPM_SKIP_BUILD_CANGJIE_ROOT"), true)
        @Expect(script.contains("CKB_CJPM_SKIP_BUILD_MAGIC_ROOT"), true)
        @Expect(script.contains("$" + "{CANGJIE_HOME:-" + "$" +
            "{CKB_CANGJIE_ROOT:-}}"), true)
        @Expect(script.contains("$" + "{MAGIC_PATH:-" + "$" +
            "{CKB_MAGIC_ROOT:-}}"), true)
        @Expect(script.contains("cangjie-stdx-mac-aarch64-1.0.0.1"), true)
        @Expect(script.contains("/Users/"), false)
        @Expect(script.contains("workspace_cangjie"), false)
        @Expect(script.contains("Metis/ffi"), false)
        @Expect(script.contains("SSL_CERT_FILE"), false)
        @Expect(script.contains("SSL_CERT_DIR"), false)
        @Expect(script.contains("security find-certificate"), false)
        @Expect(script.contains("ckb-system-roots"), false)
        @Expect(script.contains("SystemRootCertificates"), false)

        let commandScript = ckbNativeTlsBootstrapScript(
            "/tmp/ckb executable", ["service-http", "a'b"])
        @Expect(commandScript.contains("/Users/"), false)
        @Expect(commandScript.contains("Metis/ffi"), false)
        @Expect(commandScript.contains("exec '/tmp/ckb executable'"), true)
        @Expect(commandScript.contains("'a'\\''b'"), true)
    }

    @TestCase
    public func nativeTlsBootstrapUsesConfiguredCaFileWithoutGeneratingBundle(): Unit {
        let script = ckbNativeTlsBootstrapEnvScript(caFile: "/etc/ssl/cert.pem")

        @Expect(script.contains("export SSL_CERT_FILE='/etc/ssl/cert.pem'"), true)
        @Expect(script.contains("security find-certificate"), false)
        @Expect(script.contains("ckb-system-roots"), false)
        @Expect(script.contains("SystemRootCertificates"), false)
    }

    @TestCase
    public func validationCommandsNeedNativeTlsBootstrap(): Unit {
        @Expect(ckbCommandNeedsNativeTlsBootstrap("status"), true)
        @Expect(ckbCommandNeedsNativeTlsBootstrap("doctor"), true)
        @Expect(ckbCommandNeedsNativeTlsBootstrap("metrics"), true)
        @Expect(ckbCommandNeedsNativeTlsBootstrap("cangjie-landing-status"), true)
        @Expect(ckbCommandNeedsNativeTlsBootstrap("cangjie-corpus-status"), true)
    }

    @TestCase
    public func reproducibilityCommandsOnlyBootstrapNativeTlsWhenTheyUseNetwork(): Unit {
        for (command in ["ckb-portable-vector-build", "ckb-qdrant-snapshot",
            "ckb-retrieval-parity", "ckb-repro-build", "ckb-repro-promote",
            "ckb-repro-verify", "ckb-repro-environment-plan",
            "ckb-repro-observed-environment-freeze",
            "ckb-repro-attestation-authority-freeze"]) {
            @Expect(ckbCommandNeedsNativeTlsBootstrap(command), true)
        }
        for (command in ["ckb-release-export", "ckb-release-import",
            "ckb-public-evidence-export", "ckb-repro-preflight",
            "ckb-repro-bundle", "ckb-repro-publish-gate"]) {
            @Expect(ckbCommandNeedsNativeTlsBootstrap(command), false)
        }
    }

    @TestCase
    public func syncLiveWithFakeRunnerKeepsPrivateInternalUnknownReposExcluded(): Unit {
        let kb = newOfflineKnowledgeBase()
        let config = CkbRuntimeConfig()
        config.networkEnabled = true
        config.gitCodeAuthMode = "token"
        config.gitCodeTokenRef = "dry-run-secret"
        let options = LiveSyncOptions()
        options.dryRun = true
        options.maxRepos = 5
        options.maxFilesPerRepo = 2
        options.maxItems = 30

        let text = ckbSyncLive(kb, config, options, runner: NativeContractPublicOnlyRunner(), store: FileKnowledgeStore("target/ckb-native-http-public-only"))

        @Expect(text.contains("repoIncluded cangjie/public-one visibility=public"), true)
        @Expect(text.contains("repoExcluded cangjie/private-one visibility=private"), true)
        @Expect(text.contains("repoExcluded cangjie/internal-one visibility=internal"), true)
        @Expect(text.contains("repoExcluded cangjie/unknown-one visibility=unknown"), true)
        @Expect(text.contains("repo=cangjie/private-one visibility=public"), false)
        @Expect(text.contains("repo=cangjie/internal-one visibility=public"), false)
        @Expect(text.contains("repo=cangjie/unknown-one visibility=public"), false)
        @Expect(text.contains("dry-run-secret"), false)
        @Expect(text.contains("rawWritten=false"), true)
    }

    @TestCase
    public func nativeHttpSmokeUsesAllowlistUrlWithoutCredentialsOrWrites(): Unit {
        let executor = NativeContractSequenceHttpExecutor()
        executor.add(204, "", "text/plain", "http_204", 0)
        let config = CkbNativeHttpTransportConfig("", false, "", false, false, "", 10000)
        let noWritePath = Path("target/ckb-native-smoke-no-write/raw/records.ckb")

        let result = ckbNativeHttpSmokeWithExecutor("https://api.gitcode.com/api/v5/orgs/cangjie/repos?type=public", config, executor)
        let text = ckbNativeHttpRenderSmokeResult(result)

        @Expect(executor.calls, 1)
        @Expect(executor.seenHeaders.size, 0)
        @Expect(result.routeMode, "direct")
        @Expect(result.targetHost, "api.gitcode.com")
        @Expect(result.tlsVerifyMode, "strict")
        @Expect(result.httpStatus, 204)
        @Expect(text.contains("native-http-smoke"), true)
        @Expect(text.contains("route=direct"), true)
        @Expect(text.contains("targetHost=api.gitcode.com"), true)
        @Expect(text.contains("tlsVerifyMode=strict"), true)
        @Expect(text.contains("httpStatus=204"), true)
        @Expect(text.contains("rawWritten=false"), true)
        @Expect(text.contains("candidateWritten=false"), true)
        @Expect(text.contains("activePromoted=false"), true)
        @Expect(exists(noWritePath), false)
    }

    @TestCase
    public func nativeHttpSmokeBlocksIllegalAndPrivateUrlsBeforeExecutor(): Unit {
        let executor = NativeContractSequenceHttpExecutor()
        executor.add(200, "should-not-run", "text/plain", "http_200", 0)
        let config = CkbNativeHttpTransportConfig("", false, "", false, false, "", 10000)

        let fileResult = ckbNativeHttpSmokeWithExecutor("file:///tmp/secret", config, executor)
        let privateResult = ckbNativeHttpSmokeWithExecutor("https://127.0.0.1/secret", config, executor)
        let privateText = ckbNativeHttpRenderSmokeResult(privateResult)

        @Expect(executor.calls, 0)
        @Expect(fileResult.status, "blocked_url")
        @Expect(fileResult.transportClass, "blocked_url")
        @Expect(fileResult.transportDiagnostic.contains("non-http"), true)
        @Expect(privateResult.status, "blocked_url")
        @Expect(privateResult.transportDiagnostic.contains("private-network"), true)
        @Expect(privateText.contains("transportClass=blocked_url"), true)
        @Expect(privateText.contains("httpStatus=0"), true)
    }

    @TestCase
    public func nativeHttpSmokeRedactsProxyAndFailureDiagnostics(): Unit {
        let executor = NativeContractSequenceHttpExecutor()
        executor.addNativeTransportFailure("tls", "TLS failed Authorization: Bearer smoke-token Cookie=session=smoke-cookie proxy=http://user:proxy-secret@127.0.0.1:7897")
        let config = CkbNativeHttpTransportConfig("http://user:proxy-secret@127.0.0.1:7897", false, "", false, false, "", 10000)

        let result = ckbNativeHttpSmokeWithExecutor("https://api.gitcode.com/api/v5/orgs/cangjie/repos?type=public", config, executor)
        let text = ckbNativeHttpRenderSmokeResult(result)

        @Expect(result.routeMode, "httpConnectTunnel")
        @Expect(text.contains("route=httpConnectTunnel"), true)
        @Expect(text.contains("[redacted]@127.0.0.1:7897"), true)
        @Expect(text.contains("smoke-token"), false)
        @Expect(text.contains("smoke-cookie"), false)
        @Expect(text.contains("proxy-secret"), false)
        @Expect(text.contains("transportClass=tls"), true)
    }

    @TestCase
    public func genericHttpExecutorRecordsJsonBodyForPostPutDeleteAndGetWrapper(): Unit {
        let executor = NativeContractSequenceHttpExecutor()
        executor.add(201, "{\"ok\":true}", "application/json", "http_201", 0)
        executor.add(200, "{\"ok\":true}", "application/json", "http_200", 0)
        executor.add(204, "", "application/json", "http_204", 0)
        executor.add(200, "{}", "application/json", "http_200", 0)

        let post = jsonHttpRequest("POST", "https://api.gitcode.com/api/v5/test", "{\"model\":\"bge-m3:latest\"}")
        let put = jsonHttpRequest("PUT", "https://api.gitcode.com/api/v5/test", "{\"vectors\":[1,2,3]}")
        let deleteRequest = jsonHttpRequest("DELETE", "https://api.gitcode.com/api/v5/test", "")
        let getRequest = jsonHttpRequest("POST", "https://api.gitcode.com/api/v5/test", "{\"ignored\":true}")

        let postResponse = executor.execute(post)
        let putResponse = executor.execute(put)
        let deleteResponse = executor.execute(deleteRequest)
        let getResponse = executor.get(getRequest)

        @Expect(postResponse.status, "http_201")
        @Expect(putResponse.status, "http_200")
        @Expect(deleteResponse.status, "http_204")
        @Expect(getResponse.status, "http_200")
        @Expect(executor.calls, 4)
        @Expect(executor.seenMethods[0], "POST")
        @Expect(executor.seenMethods[1], "PUT")
        @Expect(executor.seenMethods[2], "DELETE")
        @Expect(executor.seenMethods[3], "GET")
        @Expect(executor.seenBodies[0], "{\"model\":\"bge-m3:latest\"}")
        @Expect(executor.seenBodies[1], "{\"vectors\":[1,2,3]}")
        @Expect(executor.seenContentTypes[0], "application/json")
        @Expect(executor.seenContentTypes[1], "application/json")
    }

    @TestCase
    public func unsupportedMethodReturnsDiagnosticBeforeUrlValidationOrExecutorCall(): Unit {
        let executor = NativeContractSequenceHttpExecutor()
        executor.add(200, "should-not-run", "application/json", "http_200", 0)
        let request = jsonHttpRequest("PATCH", "file:///tmp/secret", "{\"ok\":true}")
        let fakeResponse = executor.execute(request)

        let nativeResponse = NativeHttpRequestExecutor(CkbNativeHttpTransportConfig("", false, "", false, false, "", 10000)).execute(request)

        @Expect(fakeResponse.status, "unsupported_method")
        @Expect(fakeResponse.transportErrorClass, "unsupported_method")
        @Expect(fakeResponse.transportDiagnostic.contains("PATCH"), true)
        @Expect(nativeResponse.status, "unsupported_method")
        @Expect(nativeResponse.transportErrorClass, "unsupported_method")
        @Expect(nativeResponse.transportDiagnostic.contains("PATCH"), true)
        @Expect(executor.calls, 0)
    }

    @TestCase
    public func adapterPrivateEndpointSwitchDoesNotExpandSourceFetchPrivateNetworkPolicy(): Unit {
        let runtime = CkbRuntimeConfig()
        runtime.networkEnabled = true
        runtime.embeddingAllowPrivateEndpoint = true
        let sourceConfig = ckbNativeHttpConfigFromRuntime(runtime)
        let adapterConfig = ckbNativeHttpAdapterConfigFromRuntime(runtime, runtime.embeddingAllowPrivateEndpoint)

        let sourcePolicy = ckbNativeHttpValidateUrl("http://127.0.0.1:11434/api/embed", sourceConfig)
        let adapterPolicy = ckbNativeHttpValidateUrl("http://127.0.0.1:11434/api/embed", adapterConfig)
        let sourceResponse = NativeHttpRequestExecutor(runtime).execute(jsonHttpRequest("GET", "http://127.0.0.1:11434/api/embed", ""))

        @Expect(sourcePolicy.contains("private-network"), true)
        @Expect(adapterPolicy, "")
        @Expect(sourceResponse.status, "blocked_url")
        @Expect(sourceResponse.transportDiagnostic.contains("private-network"), true)
    }

    @TestCase
    public func nativeQdrantLittleEndianAcceptsEightByteHighBit(): Unit {
        let bytes: Array<UInt8> = [1, 0, 0, 0, 0, 0, 0, 128]
        let expected = (UInt64(128) << UInt64(56)) | UInt64(1)

        @Expect(ckbNativeQdrantLittleEndian(bytes, 0, 8), expected)
    }
}

private func jsonHttpRequest(method: String, url: String, body: String): HttpExecutionRequest {
    let request = HttpExecutionRequest()
    request.method = method
    request.url = url
    request.accept = "application/json"
    request.body = body
    request.contentType = "application/json"
    request.timeoutMillis = 1000
    request.retryCount = 0
    request
}

private func singleStatusExecutor(code: Int64, status: String, retryAfter: Int64): NativeContractSequenceHttpExecutor {
    let executor = NativeContractSequenceHttpExecutor()
    executor.add(code, "{}", "application/json", status, retryAfter)
    executor
}

private class NativeContractHttpStep {
    public var code: Int64 = 0
    public var body: String = ""
    public var contentType: String = ""
    public var status: String = ""
    public var retryAfter: Int64 = 0
    public var transportClass: String = ""
    public var transportDiagnostic: String = ""

    public init() {}
}

private class NativeContractSequenceHttpExecutor <: HttpRequestExecutor {
    private var steps: ArrayList<NativeContractHttpStep> = ArrayList<NativeContractHttpStep>()
    public var calls: Int64 = 0
    public var seenHeaders: ArrayList<String> = ArrayList<String>()
    public var seenMethods: ArrayList<String> = ArrayList<String>()
    public var seenBodies: ArrayList<String> = ArrayList<String>()
    public var seenContentTypes: ArrayList<String> = ArrayList<String>()
    public var seenUrls: ArrayList<String> = ArrayList<String>()
    public var seenTimeouts: ArrayList<Int64> = ArrayList<Int64>()

    public init() {}

    public func add(code: Int64, body: String, contentType: String, status: String, retryAfter: Int64): Unit {
        let step = NativeContractHttpStep()
        step.code = code
        step.body = body
        step.contentType = contentType
        step.status = status
        step.retryAfter = retryAfter
        this.steps.add(step)
    }

    public func addNativeTransportFailure(transportClass: String, diagnostic: String): Unit {
        let step = NativeContractHttpStep()
        step.code = 0
        step.status = if (transportClass == "timeout") { "timeout" } else { "transport_error" }
        step.transportClass = transportClass
        step.transportDiagnostic = diagnostic
        this.steps.add(step)
    }

    public func execute(request: HttpExecutionRequest): HttpExecutionResponse {
        if (!httpExecutionMethodSupported(request.method)) {
            return unsupportedHttpExecutionResponse(request.method)
        }
        this.calls += 1
        this.seenUrls.add(request.url)
        this.seenTimeouts.add(request.timeoutMillis)
        this.seenMethods.add(normalizeHttpExecutionMethod(request.method))
        this.seenBodies.add(request.body)
        this.seenContentTypes.add(request.contentType)
        for (header in request.headers) {
            this.seenHeaders.add(header)
        }
        var index = this.calls - 1
        if (index >= this.steps.size) {
            index = this.steps.size - 1
        }
        let step = this.steps[index]
        let response = HttpExecutionResponse()
        response.statusCode = step.code
        response.body = step.body
        response.contentType = step.contentType
        response.status = step.status
        response.retryAfterSeconds = step.retryAfter
        response.transportErrorClass = step.transportClass
        response.transportDiagnostic = step.transportDiagnostic
        response.curlExitCode = 0
        response
    }

    public func get(request: HttpExecutionRequest): HttpExecutionResponse {
        let getRequest = HttpExecutionRequest()
        getRequest.method = "GET"
        getRequest.url = request.url
        getRequest.accept = request.accept
        getRequest.body = request.body
        getRequest.contentType = request.contentType
        getRequest.timeoutMillis = request.timeoutMillis
        getRequest.retryCount = request.retryCount
        for (header in request.headers) {
            getRequest.headers.add(header)
        }
        this.execute(getRequest)
    }
}

private func nativeP5S2EnsureEmptyDir(path: String): Unit {
    if (exists(Path(path))) {
        _ = launch("/bin/rm", ["-rf", path]).wait()
    }
    Directory.create(Path(path), recursive: true)
}

private func nativeP5S2SidecarCount(path: String): Int64 {
    if (!exists(Path(path))) {
        return 0
    }
    var count: Int64 = 0
    for (entry in Directory.readFrom(Path(path))) {
        if (entry.isRegular() && entry.name.endsWith(".sidecar")) {
            count += 1
        }
    }
    count
}

private class P5S2SequenceMillisClock <: CkbMillisClock {
    private var values: ArrayList<Int64> = ArrayList<Int64>()
    private var index: Int64 = 0

    public init() {}

    public func add(value: Int64): Unit {
        this.values.add(value)
    }

    public func nowMillis(): Int64 {
        if (this.values.size == 0) {
            return 0
        }
        var selected = this.index
        if (selected >= this.values.size) {
            selected = this.values.size - 1
        }
        let value = this.values[selected]
        this.index += 1
        value
    }
}

private class ThrowingNativeContractHttpExecutor <: HttpRequestExecutor {
    private let message: String
    public var calls: Int64 = 0

    public init(message: String) {
        this.message = message
    }

    public func execute(request: HttpExecutionRequest): HttpExecutionResponse {
        this.calls += 1
        throw Exception(this.message)
    }

    public func get(request: HttpExecutionRequest): HttpExecutionResponse {
        this.execute(request)
    }
}

private class NativeContractPublicOnlyRunner <: SourceFetchRunner {
    public var calls: ArrayList<SourceFetchRequest> = ArrayList<SourceFetchRequest>()

    public init() {}

    public func fetch(request: SourceFetchRequest): SourceFetchResult {
        this.calls.add(request)
        let result = SourceFetchResult()
        result.ok = true
        result.status = "ok"
        result.statusCode = 200
        result.sourceUrl = request.url
        result.normalizedType = request.kind
        result.repo = request.repo
        result.ref = request.ref
        result.path = request.path
        result.repoVisibility = request.repoVisibility
        result.contentType = if (request.accept == "text/html") { "text/html" } else { "application/json" }
        result.body = this.bodyFor(request)
        result.bytes = result.body.size
        result.bodyHash = stableSummaryHash(result.body)
        result.attempts = 1
        result
    }

    private func bodyFor(request: SourceFetchRequest): String {
        if (request.kind == SourceKinds.GITCODE_ORG) {
            if (request.repo == "cangjie") {
                return "[{\"id\":1,\"path\":\"public-one\",\"default_branch\":\"main\",\"public\":true,\"namespace\":{\"path\":\"cangjie\"}},{\"id\":2,\"path\":\"private-one\",\"default_branch\":\"main\",\"private\":true,\"namespace\":{\"path\":\"cangjie\"}},{\"id\":3,\"path\":\"internal-one\",\"default_branch\":\"main\",\"internal\":true,\"namespace\":{\"path\":\"cangjie\"}},{\"id\":4,\"path\":\"unknown-one\",\"default_branch\":\"main\",\"namespace\":{\"path\":\"cangjie\"}}]"
            }
            return "[]"
        }
        if (request.kind == SourceKinds.GITCODE_TREE) {
            return "{\"tree\":[{\"type\":\"blob\",\"path\":\"src/main.cj\"},{\"type\":\"blob\",\"path\":\"README.md\"}]}"
        }
        if (request.kind == SourceKinds.GITCODE_SOURCE) {
            return "public func publicOne(): Unit { println(\"public\") }"
        }
        if (request.kind == SourceKinds.GITCODE_ISSUE_HISTORY) {
            return "[{\"number\":\"1\",\"title\":\"issue\"}]"
        }
        if (request.kind == SourceKinds.GITCODE_PR_HISTORY) {
            return "[{\"number\":\"2\",\"title\":\"pr\"}]"
        }
        if (request.kind == SourceKinds.GITCODE_COMMENT_HISTORY) {
            return "[{\"id\":3,\"body\":\"comment\"}]"
        }
        if (request.kind == SourceKinds.CANGJIE_WEBSITE || request.kind == SourceKinds.CANGJIE_DOCS) {
            return "<html>Cangjie</html>"
        }
        "fixture body"
    }
}
