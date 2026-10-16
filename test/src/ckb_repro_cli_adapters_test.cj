package cangjie_community_knowledge_base_test

import std.collection.ArrayList
import std.fs.{Directory, File, Path, canonicalize, exists, remove}
import std.process.launch
import std.unittest.*
import std.unittest.testmacro.*

private class P234ReleaseCliFake <: CkbReleaseCliAdapter {
    public var calls: Int64 = 0
    public var fail: Bool = false
    public var explode: Bool = false
    public var customSummary: String = ""
    public func execute(options: CkbReleaseCliOptions): CkbReleaseCliOperationResult {
        if (this.explode) { throw Exception("Authorization=secret 中文🙂") }
        this.calls += 1
        let out = CkbReleaseCliOperationResult()
        out.ok = !this.fail
        out.diagnostic = if (this.fail) { "invalid_response_encoding" } else { "ok" }
        out.summary = if (this.customSummary == "") {
            "版本=portable-仓颉🙂 图=ready"
        } else { this.customSummary }
        out
    }
}

private class P234P3CliFake <: CkbP3CliAdapter {
    public var calls: Int64 = 0
    public var fail: Bool = false
    public var cleaned: Bool = false
    public var explode: Bool = false
    public func execute(options: CkbP3CliOptions): CkbP3CliOperationResult {
        if (this.explode) { throw Exception("token=secret") }
        this.calls += 1
        let out = CkbP3CliOperationResult()
        out.ok = !this.fail
        out.diagnostic = if (this.fail) { "invalid_response_encoding" } else { "ok" }
        out.summary = "collection=仓颉🙂 points=7978 dimension=1024"
        if (this.fail) { this.cleaned = true }
        out
    }
}

private class P234VectorDependency <: CkbPortableVectorBuildBackend {
    public var createCalls: Int64 = 0
    public func collectionExists(collection: String): Bool { false }
    public func createEmpty(collection: String, dimension: Int64,
        distance: String): CkbReproContractResult {
        this.createCalls += 1; CkbReproContractResult()
    }
    public func stagedRebuild(collection: String): CkbPortableVectorBuildEvidence {
        CkbPortableVectorBuildEvidence()
    }
    public func deleteCollection(collection: String): Unit {}
}
private class P234SnapshotDependency <: CkbQdrantSnapshotExecutor {
    public var restored: Bool = false
    public func execute(request: CkbQdrantSnapshotRequest): CkbQdrantSnapshotResponse {
        let out = CkbQdrantSnapshotResponse()
        if (request.method == "GET" && request.path == "/") {
            out.statusCode = 200
            out.bodyBytes =
                "{\"title\":\"Qdrant\",\"version\":\"1.18.0\",\"commit\":\"fixture\"}".toArray()
        } else if (request.method == "GET") { out.statusCode = 404 }
        else { this.restored = true; out.statusCode = 200 }
        out
    }
}

private class P3SVCandidateRootSnapshotDependency <:
    CkbQdrantSnapshotExecutor {
    private let pointCount: Int64
    public init(pointCount!: Int64 = ckbReproReleaseRecordCount()) { this.pointCount = pointCount }
    public func execute(request: CkbQdrantSnapshotRequest):
        CkbQdrantSnapshotResponse {
        let out = CkbQdrantSnapshotResponse()
        out.statusCode = 200
        out.bodyBytes = if (request.path == "/") {
            "{\"title\":\"Qdrant\",\"version\":\"1.18.0\",\"commit\":\"fixture\"}".toArray()
        } else {
            ("{\"result\":{\"status\":\"green\"," +
            "\"points_count\":${this.pointCount}," +
            "\"config\":{\"params\":{\"vectors\":{" +
            "\"size\":1024,\"distance\":\"Cosine\"}}}}}").toArray()
        }
        out
    }
}

private class P3SVCandidateVectorReader <: CkbP3RemoteVectorReader {
    private let store: FileKnowledgeStore
    public init(store: FileKnowledgeStore) { this.store = store }
    public func load(collection: String, dimension: Int64): VectorBackup {
        let backup = VectorBackup(); backup.collection = collection
        let snapshot = this.store.loadActiveSnapshot()
        backup.valid = snapshot.valid; backup.diagnostic = "ok"
        for (source in snapshot.activeIndex) {
            let record = VectorRecord()
            record.id = source.sourceId; record.pointId = ckbVectorPointId(source)
            record.title = source.title; record.chunk = source.chunk; record.citation = source.citation
            record.metadata = source.metadata
            for (_ in 0..dimension) { record.vector.add(0.1) }
            backup.records.add(record)
        }
        backup
    }
}

private class P234DriftingBundleBackend <: CkbReproBundleReadBackend {
    private let delegate = CkbReproFilesystemBundleReadBackend()
    private var identityCalls: Int64 = 0
    public init() {}
    public func rootExists(root: String): Bool { this.delegate.rootExists(root) }
    public func rootIdentity(root: String): String {
        this.identityCalls += 1
        let value = this.delegate.rootIdentity(root)
        if (this.identityCalls >= 3) { value + ":drift" } else { value }
    }
    public func list(root: String): ArrayList<CkbReproBundleReadEntry> {
        this.delegate.list(root)
    }
    public func open(root: String, expected: CkbReproBundleReadEntry):
        CkbReproBundleReadHandle { this.delegate.open(root, expected) }
}
private class P234ParityDependency <: CkbRetrievalParityBackend {
    public var mismatch: Bool = false
    public var invalidUtf8: Bool = false
    public func query(transport: String, query: String): CkbRetrievalParityResponse {
        let out = CkbRetrievalParityResponse()
        out.ok = true; out.diagnostic = "ok"
        out.knowledgeVersion = "portable-资料🙂-v1"
        out.rawBytes = if (this.invalidUtf8) { [0xff, 0xfe] }
            else { "ok-资料🙂".toArray() }
        let hit = CkbRetrievalParityHit()
        hit.logicalId = if (this.mismatch && transport == "mcp_http") {
            "different"
        } else { "cangjie-rune" }
        hit.contentHash = p234Hash("content")
        hit.citation = "docs/rune.md"; hit.rank = 1
        out.hits.add(hit)
        out
    }
}
private class P234VerificationDependency <: CkbP3VerificationInputProvider {
    public func visibleInput(collection: String): CkbStudentVisiblePathInput {
        CkbStudentVisiblePathInput()
    }
    public func pathContext(collection: String): CkbPortablePathContext {
        CkbPortablePathContext()
    }
}

private class P234P4CliFake <: CkbP4CliAdapter {
    public var calls: Int64 = 0
    public var fail: Bool = false
    public var cleaned: Bool = false
    public var explode: Bool = false
    public func execute(options: CkbP4CliOptions): CkbP4CliOperationResult {
        if (this.explode) { throw Exception("Bearer secret") }
        this.calls += 1
        let out = CkbP4CliOperationResult()
        out.ok = !this.fail
        out.diagnostic = if (this.fail) { "promotion_pointer_commit_failed" } else { "ok" }
        out.summary = "portable candidate 仓颉🙂 ready"
        if (this.fail) { this.cleaned = true }
        out
    }
}
private class P234BuildDependency <: CkbReproBuildBackend {
    public func run(stage: String,
        input: CkbReproPipelineInput): CkbReproBackendResult {
        CkbReproBackendResult(true, "ok")
    }
}
private class P234PromotionDependency <: CkbPortablePromotionBackend {
    public var commits: Int64 = 0
    public func readCurrent(): CkbPortablePromotionState {
        CkbPortablePromotionState("old", p234Hash("pointer"), "old-vector")
    }
    public func restoreVector(options: CkbPortablePromotionOptions): Bool { true }
    public func validateVector(options: CkbPortablePromotionOptions): Bool { true }
    public func commitPointer(options: CkbPortablePromotionOptions): Bool {
        this.commits += 1; true
    }
    public func readBack(options: CkbPortablePromotionOptions): Bool { true }
    public func cleanupOld(): Bool { true }
    public func rollback(state: CkbPortablePromotionState): Bool { true }
    public func cleanupStaging(): Unit {}
}

@Test
public class CkbReproCliAdaptersTest {
    @TestCase
    public func p3BuildRejectsMismatchedP4CandidateBeforeBackend(): Unit {
        let root = Path("target/p3-count-binding-cli")
        if (exists(root)) { remove(root, recursive: true) }
        Directory.create(root, recursive: true)
        let canonical = canonicalize(root)
        try {
            let store = p3SvWriteCandidateStore(canonical.join("store").toString(), missingVectors: true)
            let pointer = ckbActiveSnapshotPointerIdentityHash(store.loadActiveSnapshotPointer())
            let proof = p3CountBoundBuildProof(count: 2, version: store.loadActiveSnapshot().activeVersion)
            File.writeTo(Path(store.rootPath()).join("repro-build-proof.json"),
                renderCkbReproBuildProof(proof).toArray())
            let environment = canonical.join("environment.json")
            File.writeTo(environment, renderCkbReproEnvironmentLock(p6FrozenEnvironment()).toArray())
            let output = canonical.join("vector-proof.json")
            let backend = P234VectorDependency()
            let adapter = newCkbP3ProductionAdapter(backend, P234SnapshotDependency(),
                P234ParityDependency(), P234VerificationDependency(), CkbReleasePathPolicy())
            let options = parseCkbP3CliOptions(["ckb-portable-vector-build", "--candidate-root", store.rootPath(),
                "--environment-lock", environment.toString(), "--output-proof", output.toString()])
            @Expect(options.diagnostic, "ok")
            @Expect(adapter.execute(options).diagnostic, "portable_vector_p4_candidate_mismatch")
            @Expect(backend.createCalls, 0)
            @Expect(exists(output), false)
            @Expect(ckbActiveSnapshotPointerIdentityHash(store.loadActiveSnapshotPointer()), pointer)
        } finally { remove(root, recursive: true) }
    }

    @TestCase
    public func r6O1aPos01ParityBuildPersistsCanonicalManifest(): Unit {
        let root = Path("target/r6-o1a-parity")
        if (exists(root)) { remove(root, recursive: true) }
        Directory.create(root, recursive: true)
        let canonicalRoot = canonicalize(root).toString()
        let logical = p234LogicalManifest()
        let logicalPath = Path(canonicalRoot).join("logical.json")
        let output = Path(canonicalRoot).join("parity-资料🙂.json")
        File.writeTo(logicalPath,
            renderCkbLogicalSnapshotManifest(logical).toArray())
        let parity = P234ParityDependency()
        let production = newCkbP3ProductionAdapter(P234VectorDependency(),
            P234SnapshotDependency(), parity, P234VerificationDependency(),
            CkbReleasePathPolicy())
        let args = ["ckb-retrieval-parity", "--mode", "build",
            "--logical-manifest", logicalPath.toString(), "--output",
            output.toString(), "--rest-endpoint", "http://127.0.0.1:1",
            "--mcp-stdio-command", "fixture", "--mcp-http-endpoint",
            "http://127.0.0.1:2"]
        let built = runCkbP3Cli(args, production)
        @Expect(built.ok, true)
        @Expect(built.output.contains("\"ok\""), false)
        let parsed = parseCkbRetrievalParityManifest(File.readFrom(output))
        @Expect(parsed[0].ok, true)
        @Expect(parsed[1].knowledgeVersion, logical.portableKnowledgeVersion)
        @Expect(runCkbP3Cli(args, production).diagnostic,
            "p3_output_path_invalid")
        remove(root, recursive: true)
    }

    @TestCase
    public func r6O1aNeg01ParityMismatchAndInvalidUtf8PublishNothing(): Unit {
        let root = Path("target/r6-o1a-parity-negative")
        if (exists(root)) { remove(root, recursive: true) }
        Directory.create(root, recursive: true)
        let canonicalRoot = canonicalize(root).toString()
        let logical = p234LogicalManifest()
        let logicalPath = Path(canonicalRoot).join("logical.json")
        File.writeTo(logicalPath,
            renderCkbLogicalSnapshotManifest(logical).toArray())
        for (invalidUtf8 in [false, true]) {
            let parity = P234ParityDependency()
            parity.mismatch = !invalidUtf8; parity.invalidUtf8 = invalidUtf8
            let output = Path(canonicalRoot).join(
                if (invalidUtf8) { "invalid.json" } else { "mismatch.json" })
            let production = newCkbP3ProductionAdapter(P234VectorDependency(),
                P234SnapshotDependency(), parity,
                P234VerificationDependency(), CkbReleasePathPolicy())
            let result = runCkbP3Cli(["ckb-retrieval-parity", "--mode", "build",
                "--logical-manifest", logicalPath.toString(), "--output",
                output.toString(), "--rest-endpoint", "http://127.0.0.1:1",
                "--mcp-stdio-command", "fixture", "--mcp-http-endpoint",
                "http://127.0.0.1:2"], production)
            @Expect(result.diagnostic, if (invalidUtf8) {
                "invalid_response_encoding"
            } else { "retrieval_parity_result_mismatch" })
            @Expect(exists(output), false)
        }
        remove(root, recursive: true)
    }

    @TestCase
    public func p2Bnd01CliAdapterRejectsAmbiguousArgsAndKeepsUtf8(): Unit {
        let fake = P234ReleaseCliFake()
        @Expect(executeCkbReleaseCliAdapter([
            "ckb-release-export", "--store-root", "/tmp/仓颉🙂",
            "--logical-proof", "l", "--vector-proof", "v",
            "--output", "/tmp/out", "--output", "/tmp/again"
        ], fake).diagnostic, "duplicate_argument:--output")
        @Expect(executeCkbReleaseCliAdapter([
            "ckb-release-import", "--archive", "a", "--target-root"
        ], fake).diagnostic, "missing_argument_value:--target-root")
        @Expect(runCkbReleaseCli(["ckb-release-import"]).diagnostic,
            "required_argument_missing:--archive")
        let defaults = CkbReleaseCliOptions()
        defaults.mode = "import"
        let policy = ckbDefaultReleasePathPolicy(defaults)
        @Expect(exists(Path(policy.worktreeRoot).join(".git")), true)
        @Expect(policy.worktreeRoot == canonicalize(Path(".")).toString(), false)
        @Expect(policy.productionStoreRoot,
            "${policy.worktreeRoot}/target/ckb-data")
        @Expect(policy.userConfigRoot.contains(
            "/.metis/ckb"), true)
        let jsonError = executeCkbReleaseCliAdapter([
            "ckb-release-import", "--archive", "a", "--json"
        ], fake)
        @Expect(jsonError.output.startsWith("{"), true)
        @Expect(jsonError.output.contains("\"ok\":false"), true)
        @Expect(fake.calls, 0)
    }

    @TestCase
    public func p2Pos01CliAdapterRendersHumanUnlessJsonExplicit(): Unit {
        let fake = P234ReleaseCliFake()
        let args = ["ckb-release-import", "--archive", "/tmp/a",
            "--target-root", "/tmp/b"]
        let human = runCkbReleaseCli(args, fake)
        @Expect(human.ok, true)
        @Expect(human.output.contains("仓颉🙂"), true)
        @Expect(human.output.contains("\"ok\""), false)
        let json = executeCkbReleaseCliAdapter(
            ["ckb-release-import", "--archive", "/tmp/a",
             "--target-root", "/tmp/c", "--json"], fake)
        @Expect(json.output.contains("\"ok\":true"), true)

        let root = Path("target/p234-release-production")
        if (exists(root)) { remove(root, recursive: true) }
        Directory.create(root, recursive: true)
        let payload = CkbReleaseArchivePayload(); payload.path = "仓颉🙂/binary.bin"
        payload.bytes = Array<UInt8>(200000, repeat: UInt8(0xff))
        payload.bytes[1] = 0x00; payload.bytes[2] = 0xfe
        let values = ArrayList<CkbReleaseArchivePayload>(); values.add(payload)
        let backend = CkbPortableReleaseArchiveBackend()
        let archive = root.join("snapshot.ckb-release").toString()
        @Expect(backend.create(archive, values).ok, true)
        @Expect(backend.enumerate(archive).entries[0].path, payload.path)
        @Expect(backend.readRegular(archive, payload.path).bytes, payload.bytes)
        @Expect(backend.maxBufferBytes <= 65536, true)
        remove(root, recursive: true)
    }

    @TestCase
    public func p2Neg01CliAdapterPreservesFailureWithoutRawPayload(): Unit {
        let fake = P234ReleaseCliFake(); fake.fail = true
        let result = executeCkbReleaseCliAdapter([
            "ckb-release-import", "--archive", "/tmp/a",
            "--target-root", "/tmp/b"
        ], fake)
        @Expect(result.ok, false)
        @Expect(result.exitCode, 1)
        @Expect(result.output.contains("invalid_response_encoding"), true)
        @Expect(result.output.contains("\"result\""), false)
        fake.fail = false; fake.explode = true
        let isolated = executeCkbReleaseCliAdapter([
            "ckb-release-import", "--archive", "/tmp/a",
            "--target-root", "/tmp/b"
        ], fake)
        @Expect(isolated.diagnostic, "release_adapter_execution_failed")
        @Expect(isolated.output.contains("secret"), false)
        fake.explode = false
        fake.customSummary = p234LongControlSummary()
        let rendered = runCkbReleaseCli([
            "ckb-release-import", "--archive", "/tmp/a",
            "--target-root", "/tmp/b", "--json"
        ], fake)
        @Expect(rendered.output.contains("\t"), false)
        @Expect(rendered.output.contains("\\t"), true)
        @Expect(rendered.output.size < 800, true)
    }

    @TestCase
    public func p3Bnd01CliAdapterRejectsCrossModeAndMissingValues(): Unit {
        let fake = P234P3CliFake()
        @Expect(executeCkbP3CliAdapter([
            "ckb-qdrant-snapshot", "create", "--endpoint", "http://127.0.0.1:1",
            "--collection", "c", "--logical-manifest", "l", "--vector-proof", "v",
            "--output-root", "/tmp/o", "--snapshot", "wrong"
        ], fake).diagnostic, "argument_not_allowed:create:--snapshot")
        @Expect(executeCkbP3CliAdapter([
            "ckb-portable-vector-build", "--candidate-root", "c",
            "--environment-lock", "e", "--output-proof"
        ], fake).diagnostic, "missing_argument_value:--output-proof")
        @Expect(parseCkbP3CliOptions(["ckb-qdrant-snapshot", "create"]).diagnostic,
            "required_argument_missing:--endpoint")
        @Expect(fake.calls, 0)
    }

    // P3SV-UT-01
    @TestCase
    public func p3SvUt01VerifyRequiresCandidateRootWithoutChangingOtherModes(): Unit {
        let verify = parseCkbP3CliOptions([
            "ckb-qdrant-snapshot", "verify", "--endpoint", "http://127.0.0.1:1",
            "--collection", "portable-v1", "--candidate-root", "/tmp/candidate",
            "--manifest", "/tmp/manifest.json", "--logical-manifest",
            "/tmp/logical.json"])
        @Expect(verify.diagnostic, "ok")
        @Expect(verify.candidateRoot, "/tmp/candidate")
    }

    // P3SV-HIST-01
    @TestCase
    public func p3SvHist01OtherP3ModeContractsStayUnchanged(): Unit {
        @Expect(parseCkbP3CliOptions([
            "ckb-qdrant-snapshot", "verify", "--endpoint", "http://127.0.0.1:1",
            "--collection", "portable-v1", "--manifest", "/tmp/manifest.json",
            "--logical-manifest", "/tmp/logical.json"]).diagnostic,
            "required_argument_missing:--candidate-root")
        @Expect(parseCkbP3CliOptions([
            "ckb-qdrant-snapshot", "create", "--endpoint", "http://127.0.0.1:1",
            "--collection", "portable-v1", "--logical-manifest", "logical",
            "--vector-proof", "vector", "--output-root", "output",
            "--candidate-root", "candidate"]).diagnostic,
            "argument_not_allowed:create:--candidate-root")
        @Expect(parseCkbP3CliOptions([
            "ckb-qdrant-snapshot", "restore", "--endpoint", "http://127.0.0.1:1",
            "--target-collection", "portable-v1", "--snapshot", "snapshot",
            "--manifest", "manifest"]).diagnostic, "ok")
        @Expect(parseCkbP3CliOptions([
            "ckb-portable-vector-build", "--candidate-root", "candidate",
            "--environment-lock", "environment", "--output-proof", "proof"
        ]).diagnostic, "ok")
        @Expect(parseCkbP3CliOptions([
            "ckb-retrieval-parity", "--mode", "verify", "--manifest", "manifest",
            "--rest-endpoint", "http://127.0.0.1:1", "--mcp-stdio-command", "cmd",
            "--mcp-http-endpoint", "http://127.0.0.1:2"
        ]).diagnostic, "ok")
    }

    // P3SV-NEG-01
    @TestCase
    public func p3SvNeg01MissingAndInvalidCandidateRootsFailClosed(): Unit {
        @Expect(parseCkbP3CliOptions([
            "ckb-qdrant-snapshot", "verify", "--endpoint", "http://127.0.0.1:1",
            "--collection", "portable-v1", "--manifest", "/tmp/manifest.json",
            "--logical-manifest", "/tmp/logical.json"]).diagnostic,
            "required_argument_missing:--candidate-root")
        let fixture = Path("target/p3sv-candidate-root-negative")
        if (exists(fixture)) { remove(fixture, recursive: true) }
        Directory.create(fixture, recursive: true)
        let canonicalFixture = Path(canonicalize(fixture).toString())
        let composition = canonicalFixture.join("composition")
        Directory.create(composition, recursive: false)
        File.writeTo(canonicalFixture.join("not-directory"), "x".toArray())
        let policy = CkbReleasePathPolicy()
        @Expect(ckbReproP3VerifyCandidateRootDiagnostic(
            "", composition.toString(), policy),
            "p3_verify_candidate_root_invalid")
        @Expect(ckbReproP3VerifyCandidateRootDiagnostic(
            canonicalFixture.join("missing").toString(), composition.toString(),
            policy), "p3_verify_candidate_root_invalid")
        @Expect(ckbReproP3VerifyCandidateRootDiagnostic(
            canonicalFixture.join("not-directory").toString(),
            composition.toString(), policy),
            "p3_verify_candidate_root_invalid")
        let empty = canonicalFixture.join("empty-candidate")
        Directory.create(empty, recursive: false)
        @Expect(ckbReproP3FilesystemVerificationProvider(
            empty.toString(), CkbPortablePathContext()).logicalReady(), false)
        remove(fixture, recursive: true)
    }

    // P3SV-BND-01
    @TestCase
    public func p3SvBnd01CandidateRootMustBeCanonicalUnlinkedAndOutsideProtectedRoots(): Unit {
        let fixture = Path("target/p3sv-candidate-root-boundary")
        if (exists(fixture)) { remove(fixture, recursive: true) }
        Directory.create(fixture, recursive: true)
        let canonicalFixture = Path(canonicalize(fixture).toString())
        let candidate = canonicalFixture.join("candidate")
        let composition = canonicalFixture.join("composition")
        Directory.create(candidate, recursive: false)
        Directory.create(composition, recursive: false)
        let policy = CkbReleasePathPolicy()
        @Expect(ckbReproP3VerifyCandidateRootDiagnostic(
            candidate.toString(), composition.toString(), policy), "ok")
        @Expect(ckbReproP3VerifyCandidateRootDiagnostic(
            "${candidate.toString()}/../candidate", composition.toString(),
            policy), "p3_verify_candidate_root_invalid")
        let linked = canonicalFixture.join("candidate-link")
        @Expect(launch("/bin/ln", ["-s", candidate.toString(),
            linked.toString()]).wait(), 0)
        @Expect(ckbReproP3VerifyCandidateRootDiagnostic(
            linked.toString(), composition.toString(), policy),
            "p3_verify_candidate_root_invalid")
        policy.productionStoreRoot = canonicalFixture.toString()
        @Expect(ckbReproP3VerifyCandidateRootDiagnostic(
            candidate.toString(), composition.toString(), policy),
            "p3_verify_candidate_root_forbidden")
        remove(fixture, recursive: true)
    }

    // P3SV-POS-01
    @TestCase
    public func p3SvPos01ProductionVerifyUsesFilesystemCandidateRoot(): Unit {
        let fixture = Path("target/p3sv-production-verify")
        if (exists(fixture)) { remove(fixture, recursive: true) }
        Directory.create(fixture, recursive: true)
        let canonicalFixture = Path(canonicalize(fixture).toString())
        let candidateRoot = canonicalFixture.join("candidate")
        Directory.create(candidateRoot, recursive: false)
        let store = p3SvWriteCandidateStore(candidateRoot.toString(), vectorCount: 1)
        let provider = ckbReproP3FilesystemVerificationProvider(
            candidateRoot.toString(), CkbPortablePathContext())
        @Expect(provider.logicalReady(), true)
        @Expect(provider.visibleRuntimeInput().rawRecords.size, 1)

        let logical = p234LogicalManifest(); logical.vectorCount = 1
        let updatedLogical = buildCkbLogicalSnapshotManifest(logical)
        @Expect(updatedLogical.ok, true)
        logical.manifestHash = updatedLogical.manifestHash
        let remoteReader = P3SVCandidateVectorReader(store)
        let logicalPath = canonicalFixture.join("logical.json")
        File.writeTo(logicalPath,
            renderCkbLogicalSnapshotManifest(logical).toArray())
        let manifest = CkbQdrantSnapshotManifest()
        manifest.schemaVersion = "ckb-qdrant-snapshot-v1"
        manifest.imageDigest = p234Hash("image")
        manifest.qdrantMinorVersion = "1.18"
        manifest.collection = logical.vectorCollection
        manifest.distance = "Cosine"
        manifest.dimension = logical.vectorDimension
        manifest.points = logical.vectorCount
        manifest.snapshotSha256 = p234Hash("snapshot")
        manifest.logicalManifestHash = logical.manifestHash
        manifest.vectorProofHash = logical.p3VectorProofHash
        manifest.payloadCanonicalHash = ckbPortableVectorPayloadCanonicalHash(remoteReader.load(logical.vectorCollection, 1024).records)
        let built = buildCkbQdrantSnapshotManifest(manifest)
        @Expect(built.ok, true)
        let manifestPath = canonicalFixture.join("manifest.json")
        File.writeTo(manifestPath, built.canonicalJson.toArray())
        let adapter: CkbP3CliAdapter = CkbP3ProductionAdapter("verify",
            None, Some<CkbQdrantSnapshotExecutor>(
                P3SVCandidateRootSnapshotDependency(pointCount: 1)), None,
            Some<CkbP3VerificationInputProvider>(provider),
            CkbReleasePathPolicy(), None, None,
            remoteVectorReader: Some<CkbP3RemoteVectorReader>(remoteReader))
        let result = executeCkbP3CliAdapter([
            "ckb-qdrant-snapshot", "verify", "--endpoint", "http://127.0.0.1:1",
            "--collection", logical.vectorCollection, "--candidate-root",
            candidateRoot.toString(), "--manifest", manifestPath.toString(),
            "--logical-manifest", logicalPath.toString()
        ], adapter)
        @Expect(result.ok, true)
        @Expect(result.diagnostic, "ok")
        @Expect(store.loadActiveSnapshot().activeVersion,
            logical.portableKnowledgeVersion)
        remove(fixture, recursive: true)
    }

    @TestCase
    public func p3Pos01CliAdapterRunsRestoreAndParityHumanOutput(): Unit {
        let fake = P234P3CliFake()
        let restore = runCkbP3Cli([
            "ckb-qdrant-snapshot", "restore", "--endpoint", "http://127.0.0.1:1",
            "--target-collection", "new", "--snapshot", "s", "--manifest", "m"
        ], fake)
        @Expect(restore.ok, true)
        @Expect(restore.output.contains("points=7978"), true)
        @Expect(restore.output.contains("\"ok\""), false)
        @Expect(executeCkbP3CliAdapter([
            "ckb-retrieval-parity", "--mode", "verify", "--manifest", "m",
            "--rest-endpoint", "http://127.0.0.1:1", "--mcp-stdio-command", "cmd",
            "--mcp-http-endpoint", "http://127.0.0.1:2"
        ], fake).ok, true)
        let build = parseCkbP3CliOptions([
            "ckb-retrieval-parity", "--mode", "build",
            "--logical-manifest", "/tmp/logical-资料🙂.json",
            "--output", "/tmp/parity-资料🙂.json",
            "--rest-endpoint", "http://127.0.0.1:1",
            "--mcp-stdio-command", "cmd",
            "--mcp-http-endpoint", "http://127.0.0.1:2"])
        @Expect(build.diagnostic, "ok")
        @Expect(build.parityAction, "build")
        @Expect(parseCkbP3CliOptions([
            "ckb-retrieval-parity", "--mode", "invalid"]).diagnostic,
            "invalid_argument_value:--mode")

        let root = Path("target/p234-p3-production")
        if (exists(root)) { remove(root, recursive: true) }
        Directory.create(root, recursive: true)
        let bytes: Array<UInt8> = [0xff, 0x00, 0xfe, 0x41]
        let manifest = CkbQdrantSnapshotManifest()
        manifest.schemaVersion = "ckb-qdrant-snapshot-v1"
        manifest.imageDigest = p234Hash("image")
        manifest.qdrantMinorVersion = "1.18"
        manifest.collection = "source"; manifest.distance = "Cosine"
        manifest.dimension = 1024
        manifest.points = ckbReproReleaseRecordCount()
        manifest.snapshotSha256 = ckbQdrantSnapshotBytesHash(bytes)
        manifest.logicalManifestHash = p234Hash("logical")
        manifest.vectorProofHash = p234Hash("vector")
        manifest.payloadCanonicalHash = p234Hash("payload")
        let built = buildCkbQdrantSnapshotManifest(manifest)
        File.writeTo(root.join("snapshot.bin"), bytes)
        File.writeTo(root.join("manifest.json"), built.canonicalJson.toArray())
        let snapshotDependency = P234SnapshotDependency()
        let production = newCkbP3ProductionAdapter(P234VectorDependency(),
            snapshotDependency, P234ParityDependency(), P234VerificationDependency(),
            CkbReleasePathPolicy())
        let actual = runCkbP3Cli(["ckb-qdrant-snapshot", "restore", "--endpoint",
            "http://127.0.0.1:1", "--target-collection", "restored",
            "--snapshot", root.join("snapshot.bin").toString(), "--manifest",
            root.join("manifest.json").toString()], production)
        @Expect(actual.ok, true); @Expect(snapshotDependency.restored, true)
        remove(root, recursive: true)
    }

    @TestCase
    public func p3Pos02CliAdapterRunsPortableVectorBuild(): Unit {
        let fake = P234P3CliFake()
        let result = executeCkbP3CliAdapter([
            "ckb-portable-vector-build", "--candidate-root", "candidate",
            "--environment-lock", "environment.json", "--output-proof", "proof.json",
            "--json"
        ], fake)
        @Expect(result.ok, true)
        @Expect(result.output.contains("\"ok\":true"), true)
    }

    @TestCase
    public func p3ParityBuildConsumesFrozenLogicalObjectAfterPathDrift(): Unit {
        let root = Path("target/p234-p3-frozen-logical")
        if (exists(root)) { remove(root, recursive: true) }
        Directory.create(root, recursive: true)
        let canonicalRoot = Path(canonicalize(root).toString())
        let logicalPath = canonicalRoot.join("logical.json")
        let outputPath = canonicalRoot.join("parity.json")
        File.writeTo(logicalPath, "drifted-invalid-json".toArray())
        let logical = p234LogicalManifest()
        let backend = P234ParityDependency()
        let noFrozen: CkbP3CliAdapter = CkbP3ProductionAdapter("parity",
            None, None, Some<CkbRetrievalParityBackend>(backend), None,
            CkbReleasePathPolicy(), None, None)
        let args = [
            "ckb-retrieval-parity", "--mode", "build",
            "--logical-manifest", logicalPath.toString(),
            "--output", outputPath.toString(),
            "--rest-endpoint", "http://127.0.0.1:18890/v1/cangjie/syntax-query",
            "--mcp-stdio-command", "/tmp/stdio.json",
            "--mcp-http-endpoint", "http://127.0.0.1:18890/mcp"
        ]
        @Expect(executeCkbP3CliAdapter(args, noFrozen).diagnostic,
            "p3_logical_manifest_authority_required")
        let adapter: CkbP3CliAdapter = CkbP3ProductionAdapter("parity",
            None, None, Some<CkbRetrievalParityBackend>(backend), None,
            CkbReleasePathPolicy(), None,
            Some<CkbLogicalSnapshotManifest>(logical))
        try {
            let result = executeCkbP3CliAdapter(args, adapter)
            @Expect(result.ok, true)
            let persisted = parseCkbRetrievalParityManifest(
                File.readFrom(outputPath))
            @Expect(persisted[0].ok, true)
            @Expect(persisted[1].logicalManifestHash, logical.manifestHash)
            @Expect(persisted[1].knowledgeVersion,
                logical.portableKnowledgeVersion)
        } finally {
            if (exists(root)) { remove(root, recursive: true) }
        }
    }

    @TestCase
    public func p3ProductionBusinessFactoryLeavesOnlyTransportDependencies(): Unit {
        let root = Path("target/p234-p3-business-factory")
        if (exists(root)) { remove(root, recursive: true) }
        Directory.create(root, recursive: true)
        let store = FileKnowledgeStore(root.toString())
        let pathContext = CkbPortablePathContext()
        pathContext.apiRoutes.add("/v1/query")
        let provider = CkbStoreVerificationInputProvider(store, pathContext)
        @Expect(provider.visibleInput("portable").rawRecords.size, 0)
        @Expect(provider.pathContext("portable").apiRoutes[0], "/v1/query")

        let adapter = newCkbP3BusinessProductionAdapter(
            DeterministicEmbeddingProvider(EmbeddingConfig()), store,
            LocalVectorStore(), pathContext,
            P234SnapshotDependency(), P234ParityDependency(),
            CkbReleasePathPolicy())
        @Expect(adapter is CkbP3CliAdapter, true)
        remove(root, recursive: true)
    }

    @TestCase
    public func p3Neg01CliAdapterContainsInvalidUtf8Failure(): Unit {
        let fake = P234P3CliFake(); fake.fail = true
        let result = executeCkbP3CliAdapter([
            "ckb-qdrant-snapshot", "verify", "--endpoint", "http://127.0.0.1:1",
            "--collection", "c", "--candidate-root", "/tmp/candidate",
            "--manifest", "m", "--logical-manifest", "l"
        ], fake)
        @Expect(result.diagnostic, "invalid_response_encoding")
        @Expect(result.output.contains("\"result\""), false)
        fake.fail = false; fake.explode = true
        @Expect(executeCkbP3CliAdapter([
            "ckb-qdrant-snapshot", "verify", "--endpoint", "http://127.0.0.1:1",
            "--collection", "c", "--candidate-root", "/tmp/candidate",
            "--manifest", "m", "--logical-manifest", "l"
        ], fake).diagnostic, "p3_adapter_execution_failed")
    }

    @TestCase
    public func p3Neg02CliAdapterReportsCleanupOnBackendFailure(): Unit {
        let fake = P234P3CliFake(); fake.fail = true
        let result = executeCkbP3CliAdapter([
            "ckb-portable-vector-build", "--candidate-root", "candidate",
            "--environment-lock", "environment.json", "--output-proof", "proof.json"
        ], fake)
        @Expect(result.ok, false)
        @Expect(fake.cleaned, true)
    }

    @TestCase
    public func p4Bnd01CliAdapterRejectsUnknownDuplicateAndImplicitTargets(): Unit {
        let fake = P234P4CliFake()
        @Expect(executeCkbP4CliAdapter([
            "ckb-repro-build", "--output-root", "out", "--temporary-root", "tmp",
            "--unknown", "x"
        ], fake).diagnostic, "unknown_argument:--unknown")
        @Expect(executeCkbP4CliAdapter([
            "ckb-repro-promote", "--production-store", "p"
        ], fake).diagnostic, "required_argument_missing:--qdrant-endpoint")
        @Expect(parseCkbP4CliOptions(["ckb-repro-build"]).diagnostic,
            "required_argument_missing:--output-root")
        let missingRoot = ArrayList<String>()
        for (value in p234PromotionArgs(true)) { missingRoot.add(value) }
        _ = missingRoot.remove(at: 7); _ = missingRoot.remove(at: 7)
        @Expect(parseCkbP4CliOptions(missingRoot.toArray()).diagnostic,
            "required_argument_missing:--unsigned-root")
        let duplicateRoot = ArrayList<String>()
        for (value in p234PromotionArgs(true)) { duplicateRoot.add(value) }
        duplicateRoot.add("--unsigned-root"); duplicateRoot.add("/tmp/other")
        @Expect(parseCkbP4CliOptions(duplicateRoot.toArray()).diagnostic,
            "duplicate_argument:--unsigned-root")
        @Expect(fake.calls, 0)
    }

    @TestCase
    public func p4Pos01CliAdapterRunsBuildWithExplicitRoots(): Unit {
        let fake = P234P4CliFake()
        let result = runCkbP4Cli([
            "ckb-repro-build", "--output-root", "/tmp/out 仓颉🙂",
            "--temporary-root", "/tmp/temp 仓颉🙂"
        ], fake)
        @Expect(result.ok, true)
        @Expect(result.output.contains("仓颉🙂"), true)
        @Expect(result.output.contains("\"ok\""), false)
    }

    @TestCase
    public func p4Pos03CliAdapterRequiresAndRunsApply(): Unit {
        let fake = P234P4CliFake()
        let result = executeCkbP4CliAdapter(p234PromotionArgs(true), fake)
        @Expect(result.ok, true)
        @Expect(fake.calls, 1)

        let root = Path("target/p234-p4-production")
        if (exists(root)) { remove(root, recursive: true) }
        Directory.create(root, recursive: true)
        let promotion = CkbPortablePromotionOptions()
        promotion.candidateVersion = "portable-v1"
        promotion.identity = p234Hash("public-evidence")
        promotion.p8StrictPassed = 151
        let p4Hash = p234Hash("p4-proof")
        let p3 = CkbPortableVectorProof()
        p3.collection = "ckb-portable-v1"
        p3.candidateVersion = promotion.candidateVersion
        p3.p4PortableProofHash = p4Hash; p3.qdrantImageDigest = p234Hash("image")
        p3.embeddingProvider = "provider"; p3.embeddingModel = "model"
        p3.count = ckbReproReleaseRecordCount()
        p3.dimension = 1024; p3.distance = "Cosine"
        p3.payloadCanonicalHash = p234Hash("payload")
        p3.vectorProofHash = ckbPortableVectorProofHash(p3)
        let p2Text = "{\"sourceState\":\"portableVectorCandidate\"," +
            "\"portableKnowledgeVersion\":\"${promotion.candidateVersion}\"," +
            "\"p4PortableProofHash\":\"${p4Hash}\"," +
            "\"pathMachineFindingCount\":0,\"pathUnmappedFindingCount\":0," +
            "\"contaminationProofHash\":\"${promotion.identity}\"," +
            "\"activePointerHash\":\"${p234Hash("pointer")}\"}"
        let p3Text = renderCkbPortableVectorProof(p3)
        let reference = p234PortableReference(promotion.candidateVersion,
            p3.vectorProofHash)
        let referenceValidation = validateCkbReproReferenceManifest(reference)
        @Expect(referenceValidation.ok, true)
        let p8aText = referenceValidation.canonicalJson
        let p5 = CkbPublicEvidenceExportManifest()
        p5.schemaVersion = "ckb-public-evidence-export-v1"
        p5.referenceManifestHash = referenceValidation.manifestHash
        p5.privateResultsHash = reference.resultsHash
        p5.publicEvidenceHash = promotion.identity
        p5.runId = reference.runId
        p5.knowledgeVersion = reference.knowledgeVersion
        p5.providerFingerprint = reference.providerFingerprint
        p5.modelFingerprint = reference.modelFingerprint
        p5.runManifestHash = p234Hash("run-manifest")
        p5.vectorProofHash = reference.vectorProofHash
        p5.certifiedRunInputHash = reference.certifiedRunInputHash
        @Expect(validateCkbPublicEvidenceExportManifest(p5).ok, true)
        let p5Text = renderCkbPublicEvidenceExportManifest(p5)
        Directory.create(root.join("reproducibility/manifests"), recursive: true)
        File.writeTo(root.join("portable-logical-proof.json"), p2Text.toArray())
        File.writeTo(root.join("portable-vector-proof.json"), p3Text.toArray())
        File.writeTo(root.join("public-evidence-export.json"), p5Text.toArray())
        File.writeTo(root.join("reproducibility/manifests/reference-run.json"),
            p8aText.toArray())
        promotion.p2ProofHash = benchmarkGapSha256(p2Text)
        promotion.p3ProofHash = benchmarkGapSha256(p3Text)
        promotion.p5ProofHash = benchmarkGapSha256(p5Text)
        promotion.p8AProofHash = benchmarkGapSha256(p8aText)
        promotion.candidateManifestHash =
            ckbPortableCandidateManifestHash(promotion)
        let verification = p234VerificationReport(
            referenceValidation.manifestHash, reference)
        let verificationText = renderCkbReproVerificationReport(verification)
        p234WritePromotionManifests(root, promotion,
            reportText: verificationText)
        let productionRoot = root.parent.join(root.fileName + "-production")
        if (exists(productionRoot)) { remove(productionRoot, recursive: true) }
        Directory.create(productionRoot, recursive: true)
        let dependency = P234PromotionDependency()
        let production = newCkbP4ProductionAdapter(CkbReproBuildRequest(),
            P234BuildDependency(), dependency)
        let actual = runCkbP4Cli(["ckb-repro-promote", "--production-store",
            canonicalize(productionRoot).toString(), "--qdrant-endpoint",
            "http://127.0.0.1:6333", "--expected-active-version", "old",
            "--unsigned-root", canonicalize(root).toString(),
            "--candidate-manifest", root.join("promotion-candidate.json").toString(),
            "--p8-b-report", p234ReportPath(root).toString(), "--apply"], production)
        @Expect(actual.ok, true); @Expect(dependency.commits, 1)
        for (driftedP2 in [
            p2Text.replace("}", ",\"unknown\":true}"),
            p2Text.replace("\"sourceState\":\"portableVectorCandidate\",", "")
        ]) {
            File.writeTo(root.join("portable-logical-proof.json"),
                driftedP2.toArray())
            promotion.p2ProofHash = benchmarkGapSha256(driftedP2)
            promotion.candidateManifestHash = ckbPortableCandidateManifestHash(promotion)
            p234WritePromotionManifests(root, promotion,
                reportText: verificationText)
            let strict = p234RunPromotion(root, productionRoot)
            @Expect(strict[0].ok, false); @Expect(strict[1], Int64(0))
        }
        File.writeTo(root.join("portable-logical-proof.json"), p2Text.toArray())
        promotion.p2ProofHash = benchmarkGapSha256(p2Text)
        for (driftedP3 in [
            p3Text.replace("}", ",\"unknown\":true}"),
            p3Text.replace("\"collection\":\"ckb-portable-v1\",", ""),
            p3Text.replace("\"proofReal\":true", "\"proofReal\":false"),
            p3Text.replace("\"vectorState\":\"READY\"", "\"vectorState\":\"FAILED\""),
            p3Text.replace("\"count\":${ckbReproReleaseRecordCount()}",
                "\"count\":${ckbReproReleaseRecordCount() - 1}")
        ]) {
            File.writeTo(root.join("portable-vector-proof.json"),
                driftedP3.toArray())
            promotion.p3ProofHash = benchmarkGapSha256(driftedP3)
            promotion.candidateManifestHash = ckbPortableCandidateManifestHash(promotion)
            p234WritePromotionManifests(root, promotion,
                reportText: verificationText)
            let strict = p234RunPromotion(root, productionRoot)
            @Expect(strict[0].ok, false); @Expect(strict[1], Int64(0))
        }
        File.writeTo(root.join("portable-vector-proof.json"), p3Text.toArray())
        promotion.p3ProofHash = benchmarkGapSha256(p3Text)
        promotion.candidateManifestHash = ckbPortableCandidateManifestHash(promotion)
        p234WritePromotionManifests(root, promotion,
            reportText: verificationText)
        let goodReport = File.readFrom(p234ReportPath(root))
        let originalP5Hash = promotion.p5ProofHash
        File.writeTo(root.join("public-evidence-export.json"),
            (p5Text + "\n").toArray())
        promotion.p5ProofHash = benchmarkGapSha256(p5Text + "\n")
        promotion.candidateManifestHash = ckbPortableCandidateManifestHash(promotion)
        p234WritePromotionManifests(root, promotion,
            reportText: verificationText)
        File.writeTo(p234ReportPath(root), goodReport)
        let crossDependency = P234PromotionDependency()
        let cross = runCkbP4Cli(["ckb-repro-promote", "--production-store",
            canonicalize(productionRoot).toString(), "--qdrant-endpoint",
            "http://127.0.0.1:6333", "--expected-active-version", "old",
            "--unsigned-root", canonicalize(root).toString(),
            "--candidate-manifest", root.join("promotion-candidate.json").toString(),
            "--p8-b-report", p234ReportPath(root).toString(), "--apply"],
            newCkbP4ProductionAdapter(CkbReproBuildRequest(),
                P234BuildDependency(), crossDependency))
        @Expect(cross.ok, false); @Expect(crossDependency.commits, 0)
        File.writeTo(root.join("public-evidence-export.json"), p5Text.toArray())
        promotion.p5ProofHash = originalP5Hash
        promotion.candidateManifestHash = ckbPortableCandidateManifestHash(promotion)
        p234WritePromotionManifests(root, promotion,
            reportText: verificationText)

        p234RewritePromotionManifest(root,
            wrongPath: "promotion-candidate.json", wrongRole: "p5_public_evidence")
        let roleDependency = P234PromotionDependency()
        let roleResult = runCkbP4Cli(["ckb-repro-promote", "--production-store",
            canonicalize(productionRoot).toString(), "--qdrant-endpoint",
            "http://127.0.0.1:6333", "--expected-active-version", "old",
            "--unsigned-root", canonicalize(root).toString(),
            "--candidate-manifest", root.join("promotion-candidate.json").toString(),
            "--p8-b-report", p234ReportPath(root).toString(), "--apply"],
            newCkbP4ProductionAdapter(CkbReproBuildRequest(),
                P234BuildDependency(), roleDependency))
        @Expect(roleResult.ok, false); @Expect(roleDependency.commits, 0)
        p234WritePromotionManifests(root, promotion,
            reportText: verificationText)

        let candidateWithUnknown = String.fromUtf8(
            File.readFrom(root.join("promotion-candidate.json"))).replace(
                "}", ",\"unknown\":true}")
        File.writeTo(root.join("promotion-candidate.json"),
            candidateWithUnknown.toArray())
        p234RewritePromotionManifest(root)
        let unknownDependency = P234PromotionDependency()
        let unknown = runCkbP4Cli(["ckb-repro-promote", "--production-store",
            canonicalize(productionRoot).toString(), "--qdrant-endpoint",
            "http://127.0.0.1:6333", "--expected-active-version", "old",
            "--unsigned-root", canonicalize(root).toString(),
            "--candidate-manifest", root.join("promotion-candidate.json").toString(),
            "--p8-b-report", p234ReportPath(root).toString(), "--apply"],
            newCkbP4ProductionAdapter(CkbReproBuildRequest(),
                P234BuildDependency(), unknownDependency))
        @Expect(unknown.ok, false); @Expect(unknownDependency.commits, 0)
        p234WritePromotionManifests(root, promotion,
            reportText: verificationText)
        @Expect(loadCkbPortablePromotionCliInputs(canonicalize(root).toString(),
            root.join("promotion-candidate.json").toString(),
            p234ReportPath(root).toString(), P234DriftingBundleBackend())[0].ok,
            false)
        p234WritePromotionManifests(root, promotion)
        @Expect(loadCkbPortablePromotionCliInputs(
            root.join("promotion-candidate.json").toString(),
            p234ReportPath(root).toString())[0].diagnostic,
            "promotion_p8_b_report_invalid")
        p234WritePromotionManifests(root, promotion,
            reportText: verificationText)
        for (drift in [
            (verification.referenceManifestHash, p234Hash("wrong-reference")),
            (verification.certifiedRunInputHash, p234Hash("wrong-certified")),
            (verification.runCriticalTreeHash, p234Hash("wrong-tree")),
            (verification.verifiedReleaseInputSetHash, "sha256:bad"),
            (verification.bundleProofSetHash, "sha256:bad"),
            (verification.releaseCommit, "not-a-commit"),
            (verification.authorityHash, "sha256:bad"),
            ("\"runnerCalls\":0", "\"runnerCalls\":1"),
            ("\"restoreOk\":true", "\"restoreOk\":false"),
            ("\"rebuildOk\":true", "\"rebuildOk\":false"),
            ("\"publicEvidenceOk\":true", "\"publicEvidenceOk\":false"),
            ("\"documentationOk\":true", "\"documentationOk\":false")
        ]) {
            File.writeTo(p234ReportPath(root),
                verificationText.replace(drift[0], drift[1]).toArray())
            @Expect(loadCkbPortablePromotionCliInputs(
                root.join("promotion-candidate.json").toString(),
                p234ReportPath(root).toString())[0].diagnostic,
                "promotion_p8_b_report_invalid")
        }
        File.writeTo(p234ReportPath(root), verificationText.toArray())
        let authorityVersion = promotion.candidateVersion
        let authorityIdentity = promotion.identity
        for (drift in ["version", "identity", "score"]) {
            if (drift == "version") {
                promotion.candidateVersion = "caller-forged-version"
            } else if (drift == "identity") {
                promotion.identity = p234Hash("caller-forged-identity")
            } else {
                promotion.p8StrictPassed = 150
            }
            promotion.candidateManifestHash =
                ckbPortableCandidateManifestHash(promotion)
            p234WritePromotionManifests(root, promotion,
                reportText: verificationText)
            @Expect(loadCkbPortablePromotionCliInputs(
                root.join("promotion-candidate.json").toString(),
                p234ReportPath(root).toString())[0].diagnostic,
                "promotion_typed_artifact_invalid")
            promotion.candidateVersion = authorityVersion
            promotion.identity = authorityIdentity
            promotion.p8StrictPassed = 151
        }
        promotion.candidateManifestHash =
            ckbPortableCandidateManifestHash(promotion)
        p234WritePromotionManifests(root, promotion,
            reportText: verificationText)
        File.writeTo(root.join("portable-vector-proof.json"), "p3-tampered".toArray())
        @Expect(loadCkbPortablePromotionCliInputs(
            root.join("promotion-candidate.json").toString(),
            p234ReportPath(root).toString())[0].diagnostic,
            "promotion_bundle_invalid")
        p234WritePromotionManifests(root, promotion,
            reportText: verificationText)
        File.writeTo(p234InvalidReportPath(root), [UInt8(0xff), UInt8(0xfe)])
        @Expect(loadCkbPortablePromotionCliInputs(
            root.join("promotion-candidate.json").toString(),
            p234InvalidReportPath(root).toString())[0].diagnostic,
            "invalid_response_encoding")
        let legacyP5Hash = benchmarkGapSha256("ckb-contamination-proof-v1|" +
            p234LegacyFields([promotion.candidateVersion, promotion.identity,
                "true", "0"]))
        let legacyP8AHash = benchmarkGapSha256("ckb-portable-p8-a-proof-v1|" +
            p234LegacyFields([promotion.candidateVersion, promotion.identity,
                "164", "151", "0"]))
        let legacyP2 = p2Text.replace(promotion.identity, legacyP5Hash)
        let legacyP5Text = "{\"schemaVersion\":\"ckb-contamination-proof-v1\"," +
            "\"candidateVersion\":\"${promotion.candidateVersion}\"," +
            "\"identity\":\"${promotion.identity}\",\"clean\":true," +
            "\"findingCount\":0,\"proofHash\":\"${legacyP5Hash}\"}"
        let legacyP8AText = "{\"schemaVersion\":\"ckb-p8-a-proof-v1\"," +
            "\"candidateVersion\":\"${promotion.candidateVersion}\"," +
            "\"identity\":\"${promotion.identity}\",\"totalCases\":164," +
            "\"strictPassed\":151,\"transportUnresolved\":0," +
            "\"proofHash\":\"${legacyP8AHash}\"}"
        File.writeTo(root.join("portable-logical-proof.json"), legacyP2.toArray())
        File.writeTo(root.join("portable-vector-proof.json"), p3Text.toArray())
        File.writeTo(root.join("public-evidence-export.json"), legacyP5Text.toArray())
        File.writeTo(root.join("reproducibility/manifests/reference-run.json"),
            legacyP8AText.toArray())
        promotion.p2ProofHash = benchmarkGapSha256(legacyP2)
        promotion.p5ProofHash = benchmarkGapSha256(legacyP5Text)
        promotion.p8AProofHash = benchmarkGapSha256(legacyP8AText)
        promotion.candidateManifestHash = ckbPortableCandidateManifestHash(promotion)
        p234WritePromotionManifests(root, promotion)
        @Expect(loadCkbPortablePromotionCliInputs(
            root.join("promotion-candidate.json").toString(),
            p234ReportPath(root).toString())[0].diagnostic,
            "promotion_p8_b_report_invalid")

        let transport = P234SnapshotDependency()
        let business = newCkbP4BusinessProductionAdapter(
            CkbReproBuildRequest(), FileKnowledgeStore(productionRoot.toString()),
            FileKnowledgeStore(productionRoot.toString()), Array<UInt8>(),
            CkbQdrantSnapshotManifest(), CkbLogicalSnapshotManifest(),
            "portable-staging", transport, CkbPortablePathContext())
        @Expect(business is CkbP4CliAdapter, true)
        let concretePromotion = CkbPortableProductionPromotionBackend(
            FileKnowledgeStore(productionRoot.toString()),
            FileKnowledgeStore(productionRoot.toString()), Array<UInt8>(),
            CkbQdrantSnapshotManifest(), CkbLogicalSnapshotManifest(),
            "portable-staging", transport, CkbPortablePathContext())
        concretePromotion.cleanupStaging()
        @Expect(transport.restored, true)
        remove(root, recursive: true)
    }

    @TestCase
    public func p4Neg03CliAdapterNeverExecutesWithoutApplyAndContainsFailure(): Unit {
        let fake = P234P4CliFake()
        @Expect(executeCkbP4CliAdapter(
            p234PromotionArgs(false), fake).diagnostic, "promotion_apply_required")
        @Expect(fake.calls, 0)
        fake.fail = true
        let failed = executeCkbP4CliAdapter(p234PromotionArgs(true), fake)
        @Expect(failed.ok, false)
        @Expect(fake.cleaned, true)
        fake.fail = false; fake.explode = true
        @Expect(executeCkbP4CliAdapter(p234PromotionArgs(true), fake).diagnostic,
            "p4_adapter_execution_failed")
    }
}

private func p234LongControlSummary(): String {
    var out = "仓颉🙂\tAuthorization=secret"
    for (_ in 0..300) { out += "界" }
    out
}

private func p234Hash(value: String): String { benchmarkGapSha256(value) }

private func p234LogicalManifest(): CkbLogicalSnapshotManifest {
    let value = CkbLogicalSnapshotManifest()
    value.schemaVersion = "ckb-logical-snapshot-v1"
    value.sourceState = CkbLogicalSnapshotSourceStates.PORTABLE_VECTOR_ARTIFACT
    value.portableKnowledgeVersion = "portable-资料🙂-v1"
    value.p4PortableProofHash = p234Hash("p4")
    value.p3VectorProofHash = p234Hash("vector")
    value.vectorState = EmbeddingProviderState.READY
    value.vectorCollection = "portable-v1"
    value.vectorCount = ckbReproReleaseRecordCount()
    value.vectorDimension = 1024
    value.rawCount = 1; value.normalizedCount = 1
    value.normalizedChecksum = p234Hash("normalized")
    value.indexCount = 1; value.graphNodeCount = 0; value.graphEdgeCount = 0
    value.activePointerHash = p234Hash("pointer")
    value.contaminationProofHash = p234Hash("contamination")
    let asset = CkbLogicalSnapshotAsset()
    asset.relativePath = "transactions/portable/COMMIT"
    asset.size = 1; asset.sha256 = p234Hash("asset")
    value.assets.add(asset)
    let built = buildCkbLogicalSnapshotManifest(value)
    if (!built.ok) { return CkbLogicalSnapshotManifest() }
    value
}

private func p3SvWriteCandidateStore(root: String, missingVectors!: Bool = false,
    vectorCount!: Int64 = ckbReproReleaseRecordCount()): FileKnowledgeStore {
    let store = FileKnowledgeStore(root)
    let version = "portable-资料🙂-v1"
    let raw = RawRecord()
    raw.sourceId = "p3sv-rune"
    raw.title = "Rune iteration"
    raw.content = "按 Rune 遍历字符串"
    raw.contentHash = p234Hash(raw.content)
    raw.metadata.knowledgeVersion = version
    raw.metadata.targetVersion = "1.0.0"
    let normalized = NormalizedRecord()
    normalized.sourceId = raw.sourceId
    normalized.recordKind = "knowledge_atom"
    normalized.title = raw.title
    normalized.chunk = raw.content
    normalized.citation = "https://docs.cangjie-lang.cn/docs/1.0.0/"
    normalized.metadata = raw.metadata
    let raws = ArrayList<RawRecord>()
    raws.add(raw)
    let records = ArrayList<NormalizedRecord>()
    records.add(normalized)
    let status = KnowledgeStatus()
    status.activeKnowledgeVersion = version
    status.activeStateSource = "portable_candidate"
    status.storage.rawCount = 1
    status.storage.normalizedCount = 1
    status.storage.indexCount = 1
    status.storage.textIndexCount = 1
    status.storage.vectorIndexCount = if (missingVectors) { 0 } else { vectorCount }
    status.storage.vectorBackend = "qdrant"
    status.storage.vectorState = if (missingVectors) { EmbeddingProviderState.DEGRADED }
        else { EmbeddingProviderState.READY }
    if (missingVectors) { status.storage.vectorDegradedReason = "vector_snapshot_missing" }
    status.storage.vectorCollection = "portable-v1"
    status.storage.vectorActiveCollection = "portable-v1"
    status.storage.vectorCandidateCollection = "portable-v1-candidate"
    status.storage.vectorDimension = 1024
    status.storage.graphBackend = "local"
    status.storage.graphState = EmbeddingProviderState.READY
    let committed = store.writeActiveSnapshotTransaction(status, raws, records,
        records, ArrayList<VectorRecord>(), "portable-v1",
        GraphBuildResult(), persistVectorFile: false)
    if (!committed.ok) {
        throw Exception("p3sv_candidate_store_fixture_failed")
    }
    store
}

private func p234LegacyFields(values: Array<String>): String {
    var out = ""
    for (value in values) { out += "${value.toArray().size}:${value}" }
    out
}

private func p234PortableReference(knowledgeVersion: String,
    vectorProofHash: String): CkbReproReferenceManifest {
    let manifest = CkbReproReferenceManifest()
    manifest.schemaVersion = "ckb-repro-reference-v1"
    manifest.baselineKind = "portable_release"
    manifest.evidenceStatus = "complete"
    manifest.releaseRepository = "l3gi0nXXXX/CangjieCommunityKnowledgeBase"
    manifest.releaseRepositoryUrl =
        "https://github.com/l3gi0nXXXX/CangjieCommunityKnowledgeBase"
    manifest.releaseBranch = "main"
    manifest.observedRemote =
        "https://github.com/l3gi0nXXXX/CangjieCommunityKnowledgeBase.git"
    manifest.runId = "portable-promotion"
    manifest.knowledgeVersion = knowledgeVersion
    manifest.vectorProofHash = vectorProofHash
    manifest.datasetVersion = "dataset-v1"
    manifest.runnerCommit = "0123456789012345678901234567890123456789"
    manifest.claudeCodeVersion = "2.1.179"
    manifest.model = "GLM-5.2"
    manifest.modelFingerprint = "claude-code-glm-5.2"
    manifest.providerFingerprint = p234Hash("provider")
    manifest.experimentGroup = "D-ckb-mcp-http"
    manifest.toolTransport = "streamable_http"
    manifest.mcpTransport = "mcp_http"
    manifest.ckbRequired = true
    manifest.localDocsPolicy = "disabled"
    manifest.modelEffort = "fixed"
    manifest.modelBudget = "fixed"
    manifest.timeoutSeconds = 3600
    manifest.transportRetryBudget = 10
    manifest.promptHash = p234Hash("prompt")
    manifest.resultsHash = p234Hash("private-results")
    manifest.runCriticalTreeHash = p234Hash("critical-tree")
    manifest.certifiedRunInputHash = p234Hash("certified-input")
    manifest.totalCases = 164; manifest.rawPassed = 158
    manifest.strictPassed = 151; manifest.strictFailed = 13
    manifest.businessFailed = 3; manifest.protocolInvalid = 10
    manifest.transportUnresolved = 0
    manifest
}

private func p234WritePromotionManifests(root: Path,
    promotion: CkbPortablePromotionOptions,
    reportText!: String = ""): Unit {
    let candidate = "{\"candidateVersion\":\"${promotion.candidateVersion}\"," +
        "\"candidateManifestHash\":\"${promotion.candidateManifestHash}\"," +
        "\"p2ProofHash\":\"${promotion.p2ProofHash}\"," +
        "\"p3ProofHash\":\"${promotion.p3ProofHash}\"," +
        "\"p5ProofHash\":\"${promotion.p5ProofHash}\"," +
        "\"p8AProofHash\":\"${promotion.p8AProofHash}\"," +
        "\"p2ProofPath\":\"portable-logical-proof.json\"," +
        "\"p3ProofPath\":\"portable-vector-proof.json\"," +
        "\"p5ProofPath\":\"public-evidence-export.json\"," +
        "\"p8AProofPath\":\"reproducibility/manifests/reference-run.json\"," +
        "\"identity\":\"${promotion.identity}\",\"p8StrictPassed\":" +
        "${promotion.p8StrictPassed}}"
    let p8b = "{\"ready\":true," +
        "\"candidateVersion\":\"${promotion.candidateVersion}\"," +
        "\"identity\":\"${promotion.identity}\"," +
        "\"candidateManifestHash\":\"${promotion.candidateManifestHash}\"," +
        "\"p2ProofHash\":\"${promotion.p2ProofHash}\"," +
        "\"p3ProofHash\":\"${promotion.p3ProofHash}\"," +
        "\"p5ProofHash\":\"${promotion.p5ProofHash}\"," +
        "\"p8AProofHash\":\"${promotion.p8AProofHash}\"," +
        "\"p8BProofHash\":\"${p234Hash("legacy-p8b")}\"}"
    File.writeTo(root.join("promotion-candidate.json"), candidate.toArray())
    if (!exists(root.join("release"))) {
        Directory.create(root.join("release"), recursive: true)
    }
    let releaseCommit = "0123456789012345678901234567890123456789"
    File.writeTo(root.join("release/release-commit.txt"),
        releaseCommit.toArray())
    p234RewritePromotionManifest(root)
    var finalReport = reportText
    if (reportText != "") {
        let parsed = parseCkbReproVerificationReport(reportText.toArray())
        let loaded = validateCkbReproBundleManifest(canonicalize(root).toString(),
            CkbReproFilesystemBundleReadBackend())
        parsed[1].verifiedReleaseInputSetHash = loaded.manifest.inputSetHash
        parsed[1].bundleProofSetHash = loaded.proofSetHash
        parsed[1].authorityHash = computeCkbReproReleaseAuthorityHash(loaded,
            parsed[1].referenceManifestHash,
            File.readFrom(root.join("reproducibility/manifests/reference-run.json")).size,
            releaseCommit)
        finalReport = renderCkbReproVerificationReport(parsed[1])
    }
    File.writeTo(p234ReportPath(root),
        if (finalReport == "") { p8b.toArray() } else { finalReport.toArray() })
}

private func p234RewritePromotionManifest(root: Path,
    wrongPath!: String = "", wrongRole!: String = ""): Unit {
    let required = ckbReproReleaseAuthorityRequiredLayout("public_rebuild")
    for (entry in required) {
        let path = root.join(entry[0])
        if (!exists(path)) {
            if (!exists(path.parent)) { Directory.create(path.parent, recursive: true) }
            File.writeTo(path, "fixture:${entry[0]}".toArray())
        }
    }
    let assets = ArrayList<CkbReproBundleAsset>()
    for (entry in required) {
        assets.add(p234BundleAsset(entry[0],
            if (entry[0] == wrongPath) { wrongRole } else { entry[1] },
            File.readFrom(root.join(entry[0]))))
    }
    File.writeTo(root.join("RELEASE-MANIFEST.json"),
        writeCkbReproReleaseManifest(assets).toArray())
}

private func loadCkbPortablePromotionCliInputs(candidatePath: String,
    reportPath: String): (CkbReproContractResult, CkbPortablePromotionOptions) {
    let root = canonicalize(Path(candidatePath).parent).toString()
    loadCkbPortablePromotionCliInputs(root, candidatePath, reportPath,
        CkbReproFilesystemBundleReadBackend())
}

private func p234BundleAsset(path: String, role: String,
    bytes: Array<UInt8>): CkbReproBundleAsset {
    let asset = CkbReproBundleAsset()
    asset.relativePath = path; asset.bytes = bytes; asset.size = bytes.size
    asset.sha256 = ckbReproBundleHash(bytes); asset.inputKind = "verified_input"
    asset.role = role; asset.logicalAsset = path; asset.partIndex = 0
    asset.partCount = 1; asset.logicalSize = asset.size
    asset.logicalSha256 = asset.sha256
    asset
}

private func p234ReportPath(root: Path): Path {
    Path(root.toString() + "-p8b.json")
}

private func p234InvalidReportPath(root: Path): Path {
    Path(root.toString() + "-p8b-invalid.json")
}

private func p234VerificationReport(referenceManifestHash: String,
    reference: CkbReproReferenceManifest): CkbReproReleaseVerificationResult {
    let report = CkbReproReleaseVerificationResult()
    report.ok = true; report.diagnostic = "verified"
    report.verifiedReleaseInputSetHash = p234Hash("release-input-set")
    report.bundleProofSetHash = p234Hash("bundle-proof-set")
    report.releaseCommit = "0123456789012345678901234567890123456789"
    report.certifiedRunInputHash = reference.certifiedRunInputHash
    report.runCriticalTreeHash = reference.runCriticalTreeHash
    report.referenceManifestHash = referenceManifestHash
    report.authorityHash = p234Hash("authority")
    report.restored.ok = true; report.restored.diagnostic = "ok"
    report.rebuilt.ok = true; report.rebuilt.diagnostic = "ok"
    report.publicEvidence.ok = true; report.publicEvidence.diagnostic = "ok"
    report.documentation.ok = true; report.documentation.diagnostic = "ok"
    report.runnerCalls = 0
    report
}

private func p234PromotionArgs(apply: Bool): Array<String> {
    let values = ArrayList<String>()
    for (value in ["ckb-repro-promote", "--production-store", "/tmp/production",
        "--qdrant-endpoint", "http://127.0.0.1:6333",
        "--expected-active-version", "old", "--unsigned-root", "/tmp/unsigned",
        "--candidate-manifest", "candidate.json",
        "--p8-b-report", "p8-b.json"]) { values.add(value) }
    if (apply) { values.add("--apply") }
    values.toArray()
}

private func p234RunPromotion(root: Path, productionRoot: Path):
    (CkbP4CliExecution, Int64) {
    let dependency = P234PromotionDependency()
    let result = runCkbP4Cli(["ckb-repro-promote", "--production-store",
        canonicalize(productionRoot).toString(), "--qdrant-endpoint",
        "http://127.0.0.1:6333", "--expected-active-version", "old",
        "--unsigned-root", canonicalize(root).toString(),
        "--candidate-manifest", root.join("promotion-candidate.json").toString(),
        "--p8-b-report", p234ReportPath(root).toString(), "--apply"],
        newCkbP4ProductionAdapter(CkbReproBuildRequest(),
            P234BuildDependency(), dependency))
    (result, dependency.commits)
}
