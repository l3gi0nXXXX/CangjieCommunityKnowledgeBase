package cangjie_community_knowledge_base_test
import std.collection.*
import std.fs.*
import std.unittest.*
import std.unittest.testmacro.*

private class RpStatusExecutor <: CkbQdrantSnapshotExecutor {
    public var statusCode: Int64 = 200
    public var statusBytes: Array<UInt8> = ("{\"result\":{\"status\":\"green\",\"points_count\":1," +
        "\"config\":{\"params\":{\"vectors\":{\"size\":1024,\"distance\":\"Cosine\"}}}}}").toArray()
    public func execute(request: CkbQdrantSnapshotRequest): CkbQdrantSnapshotResponse {
        let out = CkbQdrantSnapshotResponse()
        out.statusCode = if (request.path == "/") { 200 } else { this.statusCode }
        out.bodyBytes = if (request.path == "/") {
            "{\"title\":\"Qdrant\",\"version\":\"1.18.0\",\"commit\":\"fixture\"}".toArray()
        } else { this.statusBytes }
        out
    }
}

private class RpVisibleProvider <: CkbP3VerificationInputProvider {
    public func visibleInput(collection: String): CkbStudentVisiblePathInput { CkbStudentVisiblePathInput() }
    public func pathContext(collection: String): CkbPortablePathContext { CkbPortablePathContext() }
}

private func rpRecord(): VectorRecord {
    let record = VectorRecord()
    record.id = "rp-source"; record.pointId = "rp-point"
    record.title = "\u{4ed3}\u{9889} \u{1f680}"
    var text = ""
    for (_ in 0..1200) { text += "\u{4ed3}\u{9889} \u{1f680}\n" }
    record.chunk = text; record.citation = "https://example.test/doc"
    for (_ in 0..1024) { record.vector.add(0.1) }
    record.metadata.sourceId = record.id; record.metadata.sourceType = "doc"
    record.metadata.sourceUrl = "https://example.test/doc"
    record.metadata.path = "docs/example.md"; record.metadata.license = "MIT"
    record.metadata.derivedFrom = ["public-source"]
    record
}

private func rpRun(tag: String, adapter: CkbP3CliAdapter,
    collection!: String = "rp-collection"): CkbP3CliExecution {
    let root = Path("target/ckb-rp-" + tag)
    if (exists(root)) { remove(root, recursive: true) }
    Directory.create(root, recursive: true)
    try {
        let logical = CkbLogicalSnapshotManifest()
        logical.schemaVersion = "ckb-logical-snapshot-v1"
        logical.sourceState = CkbLogicalSnapshotSourceStates.PORTABLE_VECTOR_ARTIFACT
        logical.portableKnowledgeVersion = "rp-v1"
        logical.p4PortableProofHash = benchmarkGapSha256("p4")
        logical.p3VectorProofHash = benchmarkGapSha256("p3")
        logical.vectorState = EmbeddingProviderState.READY
        logical.vectorCollection = "rp-collection"; logical.vectorCount = 1; logical.vectorDimension = 1024
        logical.rawCount = 1; logical.normalizedCount = 1; logical.indexCount = 1
        logical.normalizedChecksum = benchmarkGapSha256("normalized")
        logical.activePointerHash = benchmarkGapSha256("pointer")
        logical.contaminationProofHash = benchmarkGapSha256("contamination")
        let asset = CkbLogicalSnapshotAsset()
        asset.relativePath = "transactions/portable/COMMIT"; asset.size = 1; asset.sha256 = benchmarkGapSha256("asset")
        logical.assets.add(asset)
        let logicalBuilt = buildCkbLogicalSnapshotManifest(logical)
        if (!logicalBuilt.ok) { throw Exception("rp_logical_fixture_invalid") }
        logical.manifestHash = logicalBuilt.manifestHash
        let manifest = CkbQdrantSnapshotManifest()
        manifest.schemaVersion = "ckb-qdrant-snapshot-v1"; manifest.imageDigest = benchmarkGapSha256("image")
        manifest.qdrantMinorVersion = "1.18"; manifest.collection = logical.vectorCollection
        manifest.distance = "Cosine"; manifest.dimension = 1024; manifest.points = 1
        manifest.snapshotSha256 = benchmarkGapSha256("snapshot")
        manifest.logicalManifestHash = logical.manifestHash; manifest.vectorProofHash = logical.p3VectorProofHash
        let records = ArrayList<VectorRecord>(); records.add(rpRecord())
        manifest.payloadCanonicalHash = ckbPortableVectorPayloadCanonicalHash(records)
        let built = buildCkbQdrantSnapshotManifest(manifest)
        if (!built.ok) { throw Exception("rp_snapshot_fixture_invalid") }
        let manifestPath = root.join("manifest.json"); let logicalPath = root.join("logical.json")
        File.writeTo(manifestPath, built.canonicalJson.toArray())
        File.writeTo(logicalPath, renderCkbLogicalSnapshotManifest(logical).toArray())
        executeCkbP3CliAdapter(["ckb-qdrant-snapshot", "verify", "--endpoint", "http://qdrant.test",
            "--collection", collection, "--candidate-root", root.toString(),
            "--manifest", manifestPath.toString(), "--logical-manifest", logicalPath.toString()], adapter)
    } finally { remove(root, recursive: true) }
}

private class RpRemoteReader <: CkbP3RemoteVectorReader {
    public let records = ArrayList<VectorRecord>()
    public var calls: Int64 = 0
    public var valid: Bool = true
    public var diagnostic: String = "ok"
    public var returnedCollection: String = "rp-collection"
    public init() { this.records.add(rpRecord()) }
    public func load(collection: String, dimension: Int64): VectorBackup {
        this.calls += 1
        let out = VectorBackup(); out.collection = this.returnedCollection
        out.valid = this.valid; out.diagnostic = this.diagnostic
        for (record in this.records) { out.records.add(record) }
        out
    }
}

private func rpAdapter(reader: CkbP3RemoteVectorReader,
    status!: RpStatusExecutor = RpStatusExecutor()): CkbP3CliAdapter {
    CkbP3ProductionAdapter("verify", None,
        Some<CkbQdrantSnapshotExecutor>(status), None,
        Some<CkbP3VerificationInputProvider>(RpVisibleProvider()), CkbReleasePathPolicy(), None, None,
        remoteVectorReader: Some<CkbP3RemoteVectorReader>(reader))
}

private class RpChangingHttp <: HttpRequestExecutor {
    public var calls: Int64 = 0
    public func execute(request: HttpExecutionRequest): HttpExecutionResponse {
        this.calls += 1
        let response = HttpExecutionResponse(); response.statusCode = 200; response.status = "http_200"
        response.body = "{\"status\":\"ok\",\"result\":{\"points\":[{\"id\":1,\"vector\":[0.1]," +
            "\"payload\":{\"ckb_id\":\"source\",\"pointId\":\"point\",\"title\":\"title\",\"chunk\":\"changed-${this.calls}\",\"citation\":\"\"}}],\"next_page_offset\":null}}"
        response
    }
    public func get(request: HttpExecutionRequest): HttpExecutionResponse { this.execute(request) }
}

@Test
public class CkbP3RemotePayloadVerificationTest {
    @TestCase
    public func verificationRequiresActualRemoteReader(): Unit {
        let adapter: CkbP3CliAdapter = CkbP3ProductionAdapter("verify", None,
            Some<CkbQdrantSnapshotExecutor>(RpStatusExecutor()), None,
            Some<CkbP3VerificationInputProvider>(RpVisibleProvider()), CkbReleasePathPolicy(), None, None)
        let result = rpRun("missing-reader", adapter)
        @Expect(result.ok, false)
        @Expect(result.diagnostic, "p3_remote_vector_reader_required")
    }
    // RP-01
    @TestCase
    public func actualRemotePayloadMatchesFrozenManifest(): Unit {
        let reader = RpRemoteReader()
        let result = rpRun("positive", rpAdapter(reader))
        @Expect(result.ok, true); @Expect(result.diagnostic, "ok")
        @Expect(reader.calls, 1)
        @Expect(result.output.contains("\"ok\""), false)
    }

    // RP-02
    @TestCase
    public func sameCountPayloadTamperingIsRejected(): Unit {
        for (field in 0..7) {
            let reader = RpRemoteReader(); let record = reader.records[0]
            match (field) {
                case 0 => record.title += " changed"
                case 1 => record.chunk += " changed"
                case 2 => record.citation += "/changed"
                case 3 => record.metadata.path = "docs/changed.md"
                case 4 => record.metadata.sourceType = "derived"
                case 5 => record.metadata.license = "changed"
                case _ => record.metadata.derivedFrom = ["changed"]
            }
            let result = rpRun("tampering", rpAdapter(reader))
            @Expect(result.ok, false); @Expect(result.diagnostic, "qdrant_payload_hash_mismatch")
        }
    }

    // RP-03
    @TestCase
    public func actualRemoteCountDimensionAndCollectionAreBound(): Unit {
        for (kind in 0..4) {
            let reader = RpRemoteReader()
            let expected = match (kind) {
                case 0 => reader.records.clear(); "qdrant_payload_count_mismatch"
                case 1 => reader.records.add(rpRecord()); "qdrant_payload_count_mismatch"
                case 2 => reader.records[0].vector.clear(); reader.records[0].vector.add(0.1); "qdrant_payload_dimension_mismatch"
                case _ => reader.returnedCollection = "other"; "qdrant_payload_collection_mismatch"
            }
            let result = rpRun("counts", rpAdapter(reader))
            @Expect(result.ok, false); @Expect(result.diagnostic, expected)
        }
        let replayed = RpRemoteReader(); replayed.returnedCollection = "other"
        let replay = rpRun("signed-collection", rpAdapter(replayed), collection: "other")
        // Restoring the same signed payload under a new target name is supported.
        @Expect(replay.ok, true); @Expect(replay.diagnostic, "ok")

    }

    // RP-04
    @TestCase
    public func invalidStatusAndReadNeverBecomeProof(): Unit {
        for ((bytes, code, expected) in [
            ([UInt8(0xff), UInt8(0xfe)], Int64(200), "invalid_response_encoding"),
            ("{broken".toArray(), Int64(200), "qdrant_snapshot_status_response_invalid"),
            (RpStatusExecutor().statusBytes, Int64(500), "qdrant_snapshot_status_unavailable")]) {
            let reader = RpRemoteReader(); let status = RpStatusExecutor()
            status.statusBytes = bytes; status.statusCode = code
            let result = rpRun("invalid-status", rpAdapter(reader, status: status))
            @Expect(result.ok, false); @Expect(result.diagnostic, expected); @Expect(reader.calls, 0)
        }
        for (diagnostic in ["malformed_json", "invalid_response_encoding", ""]) {
            let reader = RpRemoteReader(); reader.valid = false; reader.diagnostic = diagnostic
            let result = rpRun("invalid-read", rpAdapter(reader))
            @Expect(result.ok, false)
            @Expect(result.diagnostic, if (diagnostic == "") { "qdrant_remote_payload_read_failed" } else { diagnostic })
        }
    }

    // RP-05
    @TestCase
    public func nativeReaderObservesEveryRemoteReadWithoutCache(): Unit {
        let http = RpChangingHttp()
        let reader = CkbP3NativeRemoteVectorReader("http://qdrant.test", http)
        let first = reader.load("rp-collection", 1)
        let second = reader.load("rp-collection", 1)
        @Expect(first.valid, true); @Expect(second.valid, true)
        @Expect(first.records.size, 1); @Expect(second.records.size, 1)
        if (first.records.size == 1 && second.records.size == 1) {
            @Expect(first.records[0].chunk, "changed-1"); @Expect(second.records[0].chunk, "changed-2")
            @Expect(ckbPortableVectorPayloadCanonicalHash(first.records) != ckbPortableVectorPayloadCanonicalHash(second.records), true)
        }
        @Expect(http.calls, 2)
    }

    // RP-07
    @TestCase
    public func actualRemoteMetadataIsIncludedInPathAudit(): Unit {
        let reader = RpRemoteReader()
        reader.records[0].metadata.sourceUrl = "/Users/synthetic-owner/private-doc"
        let result = rpRun("remote-path", rpAdapter(reader))
        @Expect(result.ok, false); @Expect(result.diagnostic, "qdrant_payload_path_finding")
        @Expect(result.output.contains("synthetic-owner"), false)
    }

}
