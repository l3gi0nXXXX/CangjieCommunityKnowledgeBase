package cangjie_community_knowledge_base_test

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

private class P3FakeVectorBuildBackend <: CkbPortableVectorBuildBackend {
    public var existing: Bool = false
    public var failRebuild: Bool = false
    public var count: Int64 = 7818
    public var dimension: Int64 = 1024
    public var distance: String = "Cosine"
    public var machinePathCount: Int64 = 0
    public var created: Int64 = 0
    public var deleted: Int64 = 0
    public init() {}
    public func collectionExists(collection: String): Bool { this.existing }
    public func createEmpty(collection: String, dimension: Int64,
        distance: String): CkbReproContractResult {
        this.created += 1
        let out = CkbReproContractResult()
        out.ok = true; out.diagnostic = "ok"; out
    }
    public func stagedRebuild(collection: String):
        CkbPortableVectorBuildEvidence {
        let out = CkbPortableVectorBuildEvidence()
        out.ready = !this.failRebuild
        out.diagnostic = if (this.failRebuild) {
            "staged_rebuild_failed"
        } else { "ok" }
        out.collection = collection
        out.count = this.count
        out.dimension = this.dimension
        out.distance = this.distance
        out.payloadCanonicalHash = p3VectorHash("payload")
        out.machinePathCount = this.machinePathCount
        out
    }
    public func deleteCollection(collection: String): Unit {
        this.deleted += 1
    }
}

private class P3VectorSnapshotExecutor <: CkbQdrantSnapshotExecutor {
    public var snapshotBytes: Array<UInt8> = [0x50, 0x33, 0xff, 0x00]
    public var restored: Bool = false
    public init() {}
    public func execute(request: CkbQdrantSnapshotRequest):
        CkbQdrantSnapshotResponse {
        let out = CkbQdrantSnapshotResponse()
        if (request.method == "GET" && request.path == "/") {
            out.statusCode = 200
            out.bodyBytes =
                "{\"title\":\"Qdrant\",\"version\":\"1.18.0\",\"commit\":\"fixture\"}".toArray()
        } else if (request.method == "POST" && request.path.endsWith("/snapshots")) {
            out.statusCode = 200
            out.bodyBytes =
                "{\"result\":{\"name\":\"portable.snapshot\"}}".toArray()
        } else if (request.method == "GET" &&
            request.path.contains("/snapshots/portable.snapshot")) {
            out.statusCode = 200
            out.bodyBytes = this.snapshotBytes.clone()
        } else if (request.method == "GET") {
            out.statusCode = 404
        } else if (request.method == "POST" &&
            request.path.endsWith("/snapshots/upload")) {
            this.restored = request.bodyBytes == this.snapshotBytes
            out.statusCode = 200
            out.bodyBytes = "{\"status\":\"ok\"}".toArray()
        }
        out
    }
}

@Test
public class CkbPortableVectorBuildTest {
    @TestCase
    public func p3DerivedCountsFollowCanonicalP4Proof(): Unit {
        for (count in [Int64(2), Int64(7818), Int64(7819)]) {
            let proof = p3CountBoundBuildProof(count: count)
            @Expect(parseCkbReproBuildProof(renderCkbReproBuildProof(proof).toArray())[0].ok, true)
            let options = p3VectorOptions()
            options.p4PortableProofHash = proof.preservationHash
            let backend = P3FakeVectorBuildBackend(); backend.count = count
            let result = buildCkbPortableReferenceVectors(options, proof, p3Environment(), backend)
            @Expect(result.ready, true)
            @Expect(result.proof.count, count)
            @Expect(backend.created, 1)
            @Expect(backend.deleted, 0)
        }
    }

    @TestCase
    public func p3P4CountTamperingStopsBeforeCreate(): Unit {
        for (kind in ["tampered", "zero", "negative", "invalid-source", "negative-excluded", "overflow"]) {
            let proof = p3BuildProof()
            if (kind == "tampered") { proof.selectedCount += 1 }
            else if (kind == "zero") {
                proof.selectedCount = 0; proof.typedCount = 0
                proof.preservationHash = ckbReproBuildPreservationHash(proof)
            } else if (kind == "negative") {
                proof.selectedCount = -1; proof.typedCount = -1
                proof.preservationHash = ckbReproBuildPreservationHash(proof)
            } else if (kind == "negative-excluded") {
                proof.excludedCount = -1; proof.selectedCount += 2
                proof.preservationHash = ckbReproBuildPreservationHash(proof)
            } else if (kind == "overflow") {
                proof.typedCount = 9223372036854775807
                proof.rawCount = 9223372036854775807
                proof.preservationHash = ckbReproBuildPreservationHash(proof)
            } else {
                proof.sourceLockHash = "invalid"
                proof.preservationHash = ckbReproBuildPreservationHash(proof)
            }
            let options = p3VectorOptions(); options.p4PortableProofHash = proof.preservationHash
            let backend = P3FakeVectorBuildBackend()
            @Expect(buildCkbPortableReferenceVectors(options, proof, p3Environment(), backend).ready, false)
            @Expect(backend.created, 0)
            @Expect(backend.deleted, 0)
        }
    }

    @TestCase
    public func p3DerivedBackendCountsMustMatchCurrentP4(): Unit {
        let proof = p3CountBoundBuildProof(count: 2)
        for (count in [Int64(1), Int64(3)]) {
            let options = p3VectorOptions(); options.p4PortableProofHash = proof.preservationHash
            let backend = P3FakeVectorBuildBackend(); backend.count = count
            @Expect(buildCkbPortableReferenceVectors(options, proof, p3Environment(), backend).diagnostic,
                "portable_vector_count_mismatch")
            @Expect(backend.created, 1)
            @Expect(backend.deleted, 1)
        }
    }

    @TestCase
    public func p3Pos02LockedLogicalCandidateBuildsReferenceVectors(): Unit {
        let backend = P3FakeVectorBuildBackend()
        let result = buildCkbPortableReferenceVectors(
            p3VectorOptions(), p3BuildProof(), p3Environment(), backend)
        @Expect(result.ready, true)
        @Expect(result.proof.count, ckbReproReleaseRecordCount())
        @Expect(result.proof.dimension, 1024)
        @Expect(result.proof.distance, "Cosine")
        @Expect(result.proof.vectorProofHash.startsWith("sha256:"), true)
        @Expect(backend.created, 1)
        @Expect(backend.deleted, 0)

        let executor = P3VectorSnapshotExecutor()
        let identity = CkbQdrantSnapshotIdentity()
        identity.collection = result.proof.collection
        identity.logicalManifestHash = p3VectorHash("logical")
        identity.vectorProofHash = result.proof.vectorProofHash
        let created = createCkbQdrantSnapshot(identity, executor)
        @Expect(created.ok, true)
        let downloaded = downloadCkbQdrantSnapshot(
            identity, created.snapshotName, executor)
        @Expect(downloaded.ok, true)
        let manifest = CkbQdrantSnapshotManifest()
        manifest.schemaVersion = "ckb-qdrant-snapshot-v1"
        manifest.imageDigest = result.proof.qdrantImageDigest
        manifest.qdrantMinorVersion = "1.18"
        manifest.collection = result.proof.collection
        manifest.distance = result.proof.distance
        manifest.dimension = result.proof.dimension
        manifest.points = result.proof.count
        manifest.snapshotSha256 = downloaded.sha256
        manifest.logicalManifestHash = identity.logicalManifestHash
        manifest.vectorProofHash = identity.vectorProofHash
        manifest.payloadCanonicalHash = result.proof.payloadCanonicalHash
        @Expect(buildCkbQdrantSnapshotManifest(manifest).ok, true)
        @Expect(restoreCkbQdrantSnapshot(
            "portable-second", downloaded.bytes, manifest,
            executor).ok, true)
        @Expect(executor.restored, true)
    }

    @TestCase
    public func p3Neg02OldNonemptyWrongIdentityAndFailureAreCleaned(): Unit {
        let backend = P3FakeVectorBuildBackend()
        backend.existing = true
        @Expect(buildCkbPortableReferenceVectors(
            p3VectorOptions(), p3BuildProof(), p3Environment(),
            backend).diagnostic, "portable_vector_collection_exists")
        @Expect(backend.created, 0)

        backend.existing = false
        let wrongEmbedding = p3Environment()
        wrongEmbedding.embeddingDimension = 1023
        @Expect(buildCkbPortableReferenceVectors(
            p3VectorOptions(), p3BuildProof(), wrongEmbedding,
            backend).diagnostic, "portable_vector_environment_invalid")

        let wrongProof = p3BuildProof()
        wrongProof.preservationHash = p3VectorHash("other")
        @Expect(buildCkbPortableReferenceVectors(
            p3VectorOptions(), wrongProof, p3Environment(),
            backend).diagnostic, "portable_vector_p4_proof_mismatch")
        let wrongCandidate = p3BuildProof()
        wrongCandidate.candidateVersion = "portable-candidate-a"
        @Expect(buildCkbPortableReferenceVectors(
            p3VectorOptions(), wrongCandidate, p3Environment(),
            backend).diagnostic, "portable_vector_p4_proof_mismatch")

        backend.count = 7816
        @Expect(buildCkbPortableReferenceVectors(
            p3VectorOptions(), p3BuildProof(), p3Environment(),
            backend).diagnostic, "portable_vector_count_mismatch")
        @Expect(backend.deleted, 1)
        backend.count = ckbReproReleaseRecordCount()
        backend.machinePathCount = 1
        @Expect(buildCkbPortableReferenceVectors(
            p3VectorOptions(), p3BuildProof(), p3Environment(),
            backend).diagnostic, "portable_vector_payload_path_finding")
        @Expect(backend.deleted, 2)
        backend.machinePathCount = 0
        backend.failRebuild = true
        @Expect(buildCkbPortableReferenceVectors(
            p3VectorOptions(), p3BuildProof(), p3Environment(),
            backend).diagnostic, "staged_rebuild_failed")
        @Expect(backend.deleted, 3)
    }

    @TestCase
    public func p3Bnd01RuntimeMustBeExactlyMissingVectorState(): Unit {
        for (state in ["READY", "DOWN", "degraded"]) {
            let options = p3VectorOptions()
            options.runtimeVectorState = state
            @Expect(validateCkbPortableVectorBuildInputs(
                options, p3BuildProof(), p3Environment()).ok, false)
        }
        let reason = p3VectorOptions()
        reason.runtimeVectorDegradedReason = "other"
        @Expect(validateCkbPortableVectorBuildInputs(
            reason, p3BuildProof(), p3Environment()).diagnostic,
            "portable_vector_runtime_state_invalid")
        let count = p3VectorOptions()
        count.runtimeVectorCount = 1
        @Expect(validateCkbPortableVectorBuildInputs(
            count, p3BuildProof(), p3Environment()).diagnostic,
            "portable_vector_runtime_state_invalid")
    }

    @TestCase
    public func p3Reg01CollectionIdentityIsDeterministicAndBoundToProof(): Unit {
        let first = p3VectorOptions()
        let second = p3VectorOptions()
        @Expect(ckbPortableVectorCollectionName(first),
            ckbPortableVectorCollectionName(second))
        second.p4PortableProofHash = p3VectorHash("different")
        @Expect(ckbPortableVectorCollectionName(first) ==
            ckbPortableVectorCollectionName(second), false)
    }

    @TestCase
    public func p3Reg02NormalizedEvidenceMatchesMaterializedPayload(): Unit {
        let normalized = NormalizedRecord()
        normalized.sourceId = "source-1"
        normalized.title = "title"
        normalized.chunk = "chunk"
        normalized.citation = "citation"
        normalized.metadata.path = "docs/example.md"
        normalized.metadata.sourceType = "official-doc"
        normalized.metadata.license = "Apache-2.0"
        normalized.metadata.derivedFrom = ["source-b", "source-a"]
        let normalizedRecords = ArrayList<NormalizedRecord>()
        normalizedRecords.add(normalized)

        let vector = VectorRecord()
        vector.id = normalized.sourceId
        vector.pointId = ckbVectorPointId(normalized)
        vector.title = normalized.title
        vector.chunk = normalized.chunk
        vector.citation = normalized.citation
        vector.metadata = normalized.metadata
        vector.vector.add(1.0)
        let vectorRecords = ArrayList<VectorRecord>()
        vectorRecords.add(vector)

        @Expect(ckbPortableVectorPayloadCanonicalHashFromNormalized(
            normalizedRecords), ckbPortableVectorPayloadCanonicalHash(vectorRecords))
    }

    @TestCase
    public func p3Reg03CandidateBindingRequiresExactReadyIdentity(): Unit {
        let snapshot = ActiveSnapshot()
        snapshot.valid = true
        snapshot.activeVersion = "portable-v1"
        snapshot.vectorActiveCollection = "portable-vector"
        let metadata = StoreMetadataStatus()
        metadata.valid = true
        metadata.activeVersion = snapshot.activeVersion
        metadata.vectorState = EmbeddingProviderState.READY
        metadata.vectorCollection = snapshot.vectorActiveCollection
        metadata.vectorActiveCollection = snapshot.vectorActiveCollection
        metadata.vectorIndexCount = ckbReproReleaseRecordCount()
        metadata.vectorDimension = 1024
        @Expect(validateCkbPortableVectorCandidateBinding(snapshot, metadata,
            "portable-v1", "portable-vector", ckbReproReleaseRecordCount(), 1024).ok, true)

        metadata.vectorState = EmbeddingProviderState.DEGRADED
        @Expect(validateCkbPortableVectorCandidateBinding(snapshot, metadata,
            "portable-v1", "portable-vector", ckbReproReleaseRecordCount(), 1024).diagnostic,
            "portable_vector_candidate_binding_invalid")
        metadata.vectorState = EmbeddingProviderState.READY
        @Expect(validateCkbPortableVectorCandidateBinding(snapshot, metadata,
            "portable-v1", "other", ckbReproReleaseRecordCount(), 1024).ok, false)
        @Expect(validateCkbPortableVectorCandidateBinding(snapshot, metadata,
            "other-version", "portable-vector", ckbReproReleaseRecordCount(), 1024).ok, false)
    }
}

private func p3VectorOptions(): CkbPortableVectorBuildOptions {
    let value = CkbPortableVectorBuildOptions()
    value.candidateVersion = "portable-v1"
    value.p4PortableProofHash = p3BuildProof().preservationHash
    value.runtimeVectorState = "DEGRADED"
    value.runtimeVectorDegradedReason = "vector_snapshot_missing"
    value.runtimeVectorCount = 0
    value.distance = "Cosine"
    value
}

private func p3BuildProof(): CkbReproBuildProof {
    p3CountBoundBuildProof()
}

private func p3Environment(): CkbReproEnvironmentLock {
    let value = CkbReproEnvironmentLock()
    value.schemaVersion = "ckb-repro-environment-v1"
    value.identityStatus = "frozen"
    value.qdrantImageDigest = p3VectorHash("image")
    value.embeddingProvider = "ollama"
    value.embeddingModel = "qwen3-embedding"
    value.embeddingDimension = 1024
    value
}

private func p3VectorHash(value: String): String {
    benchmarkGapSha256(value)
}
