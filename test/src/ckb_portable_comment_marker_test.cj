package cangjie_community_knowledge_base_test

import std.unittest.*
import std.unittest.testmacro.*

private func commentMarkerRecord(content: String): RawRecord {
    let record = RawRecord()
    record.sourceId = "knowledge-atom-synthetic-comment"
    record.title = "Reviewed syntax fact"
    record.content = content
    record.contentHash = cangjieTypedRecordContentHash(record.sourceId, content)
    record.metadata.sourceId = record.sourceId
    record.metadata.sourceType = SourceTypes.DERIVED
    record.metadata.sourceSet = CangjieSourceSets.KNOWLEDGE_ATOMS
    record.metadata.targetVersion = "1.0.0"
    record.metadata.knowledgeVersion = "synthetic-active"
    record.metadata.candidateVersion = "synthetic-candidate"
    record.metadata.reviewState = ReviewStates.REVIEWED
    record.metadata.trustLevel = TrustLevels.OFFICIAL
    record.metadata.path = "knowledge-atom/KC-01/synthetic-comment"
    record.metadata.license = "MIT"
    record.metadata.contentSize = content.size
    record
}

private func commentMarkerMaterial(record: RawRecord): CkbReproReviewedKnowledgeMaterial {
    makeCkbReproReviewedKnowledgeMaterial(record, benchmarkGapSha256("synthetic-candidate"),
        benchmarkGapSha256("synthetic-frozen"), "independent")
}

@Test public class CkbPortableCommentMarkerTest {
    @TestCase public func pcm01ReviewedExampleRetainsItsLineComment(): Unit {
        let control = commentMarkerRecord("Example: let count: Int64 = 3")
        @Expect(validateCkbReproReviewedKnowledgeMaterial(commentMarkerMaterial(control)).ok, true)
        let record = commentMarkerRecord("Example: let count: Int64 = 3 // expected value")
        let portable = normalizeCkbRawRecordPortablePaths(record, CkbPortablePathContext())
        @Expect(portable.ok, true)
        @Expect(portable.record.content == record.content, true)
        @Expect(portable.changedCount, 0)
        @Expect(ckbReproValidatedPublicRawRecordIdentity(portable.record, CkbPortablePathContext()).ok, true)
        @Expect(validateCkbReproReviewedKnowledgeMaterial(commentMarkerMaterial(record)).ok, true)
    }

    @TestCase public func pcm02StandaloneMarkerIsTextInKnowledgeFields(): Unit {
        for (field in ["content", "title", "code", "heading", "chunk", "example", "command"]) {
            let result = classifyCkbPathOccurrence("//", field, "synthetic", CkbPortablePathContext())
            @Expect(result.ok, true)
            @Expect(result.category, "non_filesystem_slash_text")
            @Expect(result.value, "//")
            @Expect(result.changed, false)
        }
    }

    @TestCase public func pcm03LocatorFieldsStillRejectAbsoluteMarker(): Unit {
        for (field in ["path", "repo", "sourceUrl", "derivedFrom", "metadata.path",
            "metadata.repo", "metadata.sourceUrl", "metadata.derivedFrom"]) {
            let result = classifyCkbPathOccurrence("//", field, "synthetic", CkbPortablePathContext())
            @Expect(result.ok, false)
            @Expect(result.diagnostic, "unmapped_absolute_path")
        }
        let record = commentMarkerRecord("Example: let count = 3 // value")
        record.metadata.path = "//"
        @Expect(validateCkbPortableMetadata(record.metadata, CkbPortablePathContext()).ok, false)
    }

    @TestCase public func pcm04AttachedPathsAndPathsInsideCommentsAreStillNormalized(): Unit {
        for (path in ["//server/share", "\\\\server\\share", "/etc/synthetic.conf", "file:///tmp/demo"]) {
            let result = classifyCkbPathOccurrence(path, "content", "synthetic", CkbPortablePathContext())
            @Expect(result.ok, true)
            @Expect(result.changed, true)
            @Expect(result.value != path, true)
        }
        let result = normalizeCkbKnowledgeText("// /home/alice/synthetic.cj", "content",
            "synthetic", CkbPortablePathContext())
        @Expect(result.ok, true)
        @Expect(result.value, "// {{CKB_PATH:USER_HOME}}/synthetic.cj")
        @Expect(result.changedCount, 1)
    }

    @TestCase public func pcm05ChineseEmojiLongAndMalformedJsonShapedTextStayWhole(): Unit {
        let longText = String(Array<Rune>(4096, repeat: r'中')) + "🙂"
        for (text in ["示例 // 中文🙂", "// {broken 中文🙂", longText + " // " + longText]) {
            let result = normalizeCkbKnowledgeText(text, "content", "synthetic", CkbPortablePathContext())
            @Expect(result.ok, true)
            @Expect(result.value == text, true)
            @Expect(result.changedCount, 0)
        }
    }

    @TestCase public func pcm06UrlsAndEncodingContractsAreUnchanged(): Unit {
        for (text in ["https://example.invalid/docs", "ckb-source://official/module", "module/path"]) {
            let result = normalizeCkbKnowledgeText(text, "content", "synthetic", CkbPortablePathContext())
            @Expect(result.ok, true)
            @Expect(result.value == text, true)
            @Expect(result.changedCount, 0)
        }
        @Expect(parseCkbPortableLocalRootMap([0xff, 0xfe])[0].diagnostic, "invalid_response_encoding")
        @Expect(parseCkbPortableLocalRootMap("{broken".toArray())[0].ok, false)
    }

    @TestCase public func pcm07NormalizationIsStableAndDoesNotMutateTheOriginal(): Unit {
        let record = commentMarkerRecord("Example: let text = \"中文🙂\" // description")
        let original = canonicalCkbPortableRawRecord(record)
        let first = normalizeCkbRawRecordPortablePaths(record, CkbPortablePathContext())
        let second = normalizeCkbRawRecordPortablePaths(first.record, CkbPortablePathContext())
        @Expect(first.ok && second.ok, true)
        @Expect(canonicalCkbPortableRawRecord(record) == original, true)
        @Expect(canonicalCkbPortableRawRecord(first.record) == original, true)
        @Expect(canonicalCkbPortableRawRecord(second.record) == original, true)
        @Expect(first.record.contentHash, record.contentHash)
        @Expect(ckbReproValidatedPublicRawRecordIdentity(second.record, CkbPortablePathContext()).ok, true)
    }
}
