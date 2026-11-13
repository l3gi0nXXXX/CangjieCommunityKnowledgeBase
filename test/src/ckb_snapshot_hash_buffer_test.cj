package cangjie_community_knowledge_base_test

import std.collection.ArrayList
import std.fs.*
import std.time.DateTime
import std.unittest.testmacro.*

private class HashBufferFixtureSink <: CkbStagedRebuildStageSink {
    let root: String
    var txId: String = ""
    public var rawDirectory: String = ""
    public init(root: String) { this.root = root }
    public func onStagedRebuildStage(progress: CkbStagedRebuildStageProgress): Unit {
        if (progress.txId != "") { this.txId = progress.txId }
        if (progress.stage != "active_snapshot_tx_raw_after") { return }
        if (this.txId == "") { throw Exception("hash_buffer_fixture_transaction_missing") }
        this.rawDirectory = "${this.root}/transactions/${this.txId}/raw"
        for (size in [0, 1, 31, 65535, 65536, 65537, 131073]) {
            File.writeTo(Path("${this.rawDirectory}/bytes-${size}.bin"),
                Array<Byte>(size, repeat: 0x41u8))
        }
        File.writeTo(Path("${this.rawDirectory}/中文🙂.bin"),
            (String(Array<Rune>(40000, repeat: r'中')) + "🙂").toArray())
        File.writeTo(Path("${this.rawDirectory}/malformed-json.bin"), "{\"中文🙂\":".toArray())
        File.writeTo(Path("${this.rawDirectory}/invalid-utf8.bin"), [0xffu8, 0xfeu8, 0x00u8, 0x80u8])
    }
}

private func hashBufferFixture(name: String): (FileKnowledgeStore, String) {
    let root = "target/hash-buffer-${name}-${DateTime.now().toUnixTimeStamp().toMilliseconds()}"
    let store = FileKnowledgeStore(root)
    let sink = HashBufferFixtureSink(root)
    let status = KnowledgeStatus()
    status.activeKnowledgeVersion = "hash-buffer-v1"
    status.activeStateSource = "benchmark_gap_staging_init"
    status.storage.vectorActiveCollection = "hash-buffer-active"
    let result = store.writeActiveSnapshotTransaction(status,
        ArrayList<RawRecord>(), ArrayList<NormalizedRecord>(),
        ArrayList<NormalizedRecord>(), ArrayList<VectorRecord>(),
        status.storage.vectorActiveCollection, GraphBuildResult(),
        persistVectorFile: false, stageSink: sink)
    if (!result.ok) { throw Exception("hash_buffer_fixture_commit_failed") }
    return (store, sink.rawDirectory)
}

@Test public class CkbSnapshotHashBufferTest {
    @TestCase public func h1301BoundaryUnicodeAndBinaryPayloadsStayValid(): Unit {
        let (store, _) = hashBufferFixture("boundaries")
        @Expect(store.loadActiveSnapshotPointer().valid, true)
        @Expect(FileKnowledgeStore(store.root.toString()).loadActiveSnapshotPointer().valid, true)
    }
    @TestCase public func h1302SameLengthMutationIsRejectedAndRestoreAccepted(): Unit {
        let (store, raw) = hashBufferFixture("same-size")
        let path = Path("${raw}/bytes-31.bin")
        let original = File.readFrom(path)
        let changed = original.clone(); changed[0] = 0x42u8
        File.writeTo(path, changed)
        @Expect(store.loadActiveSnapshotPointer().valid, false)
        File.writeTo(path, original)
        @Expect(store.loadActiveSnapshotPointer().valid, true)
    }
    @TestCase public func h1303AppendedTailBeyondBlockIsRejected(): Unit {
        let (store, raw) = hashBufferFixture("tail")
        let path = Path("${raw}/bytes-65537.bin")
        let original = File.readFrom(path)
        File.writeTo(path, Array<Byte>(65538, repeat: 0x41u8))
        @Expect(store.loadActiveSnapshotPointer().valid, false)
        File.writeTo(path, original)
        @Expect(store.loadActiveSnapshotPointer().valid, true)
    }
    @TestCase public func h1304EmptyFileAndPathIdentityRemainProtected(): Unit {
        let (store, raw) = hashBufferFixture("path")
        let empty = Path("${raw}/bytes-0.bin")
        remove(empty)
        @Expect(store.loadActiveSnapshotPointer().valid, false)
        File.writeTo(empty, Array<Byte>())
        @Expect(store.loadActiveSnapshotPointer().valid, true)
        let original = "${raw}/invalid-utf8.bin"
        let renamed = "${raw}/renamed.bin"
        rename(original, to: renamed, overwrite: false)
        @Expect(store.loadActiveSnapshotPointer().valid, false)
        rename(renamed, to: original, overwrite: false)
        @Expect(store.loadActiveSnapshotPointer().valid, true)
    }
}
