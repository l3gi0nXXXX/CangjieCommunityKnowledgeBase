package cangjie_community_knowledge_base_test

import std.unittest.*
import std.unittest.testmacro.*

@Test
public class CkbPortableCountBindingTest {
    @TestCase
    public func candidateCountsMatchCanonicalP4Proof(): Unit {
        let proof = p3CountBoundBuildProof(count: 1, version: "portable-资料🙂")
        let snapshot = ActiveSnapshot(); snapshot.valid = true
        snapshot.activeVersion = proof.candidateVersion
        snapshot.rawRecords.add(RawRecord())
        snapshot.normalizedRecords.add(NormalizedRecord())
        snapshot.activeIndex.add(NormalizedRecord())
        let metadata = StoreMetadataStatus()
        metadata.activeVersion = proof.candidateVersion
        metadata.rawCount = 1; metadata.normalizedCount = 1; metadata.indexCount = 1
        @Expect(validateCkbPortableP4CandidateBinding(snapshot, metadata, proof).ok, true)
        metadata.indexCount = 2
        @Expect(validateCkbPortableP4CandidateBinding(snapshot, metadata, proof).ok, false)
        metadata.indexCount = 1; metadata.activeVersion = "another-version"
        @Expect(validateCkbPortableP4CandidateBinding(snapshot, metadata, proof).ok, false)
        metadata.activeVersion = proof.candidateVersion
        snapshot.rawRecords.add(RawRecord())
        @Expect(validateCkbPortableP4CandidateBinding(snapshot, metadata, proof).ok, false)
        snapshot.rawRecords.clear(); snapshot.rawRecords.add(RawRecord())
        snapshot.normalizedRecords.clear()
        @Expect(validateCkbPortableP4CandidateBinding(snapshot, metadata, proof).ok, false)
        snapshot.normalizedRecords.add(NormalizedRecord()); snapshot.activeIndex.clear()
        @Expect(validateCkbPortableP4CandidateBinding(snapshot, metadata, proof).ok, false)
        snapshot.activeIndex.add(NormalizedRecord()); snapshot.valid = false
        @Expect(validateCkbPortableP4CandidateBinding(snapshot, metadata, proof).ok, false)
        snapshot.valid = true; metadata.valid = false
        @Expect(validateCkbPortableP4CandidateBinding(snapshot, metadata, proof).ok, false)
        metadata.valid = true; proof.selectedCount += 1
        @Expect(validateCkbPortableP4CandidateBinding(snapshot, metadata, proof).ok, false)
    }
}

// Shared synthetic P4 identity; every count is bound by the native proof hash.
public func p3CountBoundBuildProof(count!: Int64 = 7818,
    version!: String = "portable-v1"): CkbReproBuildProof {
    let proof = CkbReproBuildProof()
    proof.logicalReady = true; proof.diagnostic = "ok"
    proof.sourceLockHash = benchmarkGapSha256("synthetic-count-source")
    proof.typedCount = count; proof.rawCount = 1
    proof.selectedCount = count; proof.excludedCount = 1
    proof.candidateVersion = version
    proof.typedPairAggregateHash = benchmarkGapSha256("synthetic-typed-pairs")
    proof.rawPairAggregateHash = benchmarkGapSha256("synthetic-raw-pairs")
    proof.preservationHash = ckbReproBuildPreservationHash(proof)
    proof
}
