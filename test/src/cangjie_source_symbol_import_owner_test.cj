package cangjie_community_knowledge_base_test

import std.fs.{Directory, File, Path, exists, remove}
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class CangjieSourceSymbolImportOwnerTest {
    @TestCase
    public func unicodeExtensionUsesDeclaringPackage(): Unit {
        let result = r7ImportOwnerExtract("std/unicode/string.cj", """
package std.unicode
import std.collection.*
import std.core.*
extend String {
    public func toLower(): String {}
}
""")
        let card = r7ImportOwnerCard(result, "String.toLower")
        @Expect(result.ok, true)
        @Expect(card.content.contains("importLine=import std.unicode.*\n"), true)
        @Expect(card.content.contains("importCandidates=import std.collection.*; import std.core.*\n"), true)
        @Expect(card.content.contains("receiver=String\n"), true)
        @Expect(card.content.contains("signature=public func toLower(): String\n"), true)
        @Expect(card.citation.endsWith("src/std/unicode/string.cj#String.toLower"), true)
    }

    @TestCase
    public func collectionDoesNotExportItsImplementationDependency(): Unit {
        let result = r7ImportOwnerExtract("std/collection/hashmap.cj", """
package std.collection
import std.regex.*
public class HashMap<K, V> {
    public func get(key: K): ?V {}
}
""")
        let card = r7ImportOwnerCard(result, "HashMap.get")
        @Expect(result.ok, true)
        @Expect(card.content.contains("importLine=import std.collection.*\n"), true)
        @Expect(card.content.contains("importCandidates=import std.regex.*\n"), true)
        @Expect(card.content.contains("signature=public func get(key: K): ?V\n"), true)
    }

    @TestCase
    public func coreIsImplicitAndStdxNeedsItsOwnPackage(): Unit {
        let core = r7ImportOwnerCard(r7ImportOwnerExtract("std/core/string.cj",
            "package std.core\nimport std.collection.*\npublic struct String {}\n"), "String")
        let stdx = extractCangjieSourceSymbolRecords("src/stdx/encoding/json/value.cj",
            "package stdx.encoding.json\npublic class JsonValue {}\n", CangjieSourceSets.STDX,
            resolveCangjieVersion(cangjieVersionSelector(targetVersion: "1.0.0",
                sourceSet: CangjieSourceSets.STDX), defaultCangjieVersionManifest()))
        @Expect(core.content.contains("importLine=\n"), true)
        @Expect(r7ImportOwnerCard(stdx, "JsonValue").content.contains(
            "importLine=import stdx.encoding.json.*\n"), true)
    }

    @TestCase
    public func longUnicodeAndJsonShapedCommentDoNotChangeOwnership(): Unit {
        let comment = String(Array<Rune>(5000, repeat: r'中')) +
            String(Array<Rune>(5000, repeat: r'🙂'))
        let result = r7ImportOwnerExtract("std/unicode/string.cj",
            "// {\"broken\": [\n// ${comment}\npackage std.unicode\n" +
            "import std.collection.*\nextend String {\npublic func toLower(): String {}\n}\n")
        @Expect(result.ok, true)
        @Expect(r7ImportOwnerCard(result, "String.toLower").content.contains(
            "importLine=import std.unicode.*\n"), true)
    }

    @TestCase
    public func invalidSourceBytesAreIsolated(): Unit {
        let root = Path("target/r7-source-import-owner-fixture")
        @Expect(exists(root), false)
        if (exists(root)) { return }
        Directory.create(root.join("src/std/unicode"), recursive: true)
        try {
            File.writeTo(root.join("src/std/unicode/string.cj"),
                ("package std.unicode\nimport std.collection.*\n" +
                "extend String {\npublic func toLower(): String {}\n}\n").toArray())
            File.writeTo(root.join("src/std/unicode/binary.cj"),
                [UInt8(0xff), UInt8(0xfe), UInt8(0), UInt8(0x80)])
            let result = scanCangjieSourceSymbolsRoot(root.toString(), CangjieSourceSets.STD,
                resolveCangjieVersion(cangjieVersionSelector(targetVersion: "1.0.0",
                    sourceSet: CangjieSourceSets.STD), defaultCangjieVersionManifest()))
            @Expect(result.ok, true)
            @Expect(r7ImportOwnerCard(result, "String.toLower").content.contains(
                "importLine=import std.unicode.*\n"), true)
            var invalidEncoding = false
            for (diagnostic in result.diagnostics) {
                if (diagnostic.startsWith("invalid_source_symbol_encoding:")) { invalidEncoding = true }
            }
            @Expect(invalidEncoding, true)
        } finally { remove(root, recursive: true) }
        @Expect(exists(root), false)
    }
}

private func r7ImportOwnerExtract(path: String, content: String): CangjieTypedRecordResult {
    extractCangjieSourceSymbolRecords("src/${path}", content, CangjieSourceSets.STD,
        resolveCangjieVersion(cangjieVersionSelector(targetVersion: "1.0.0",
            sourceSet: CangjieSourceSets.STD), defaultCangjieVersionManifest()))
}

private func r7ImportOwnerCard(result: CangjieTypedRecordResult, symbol: String): CangjieTypedRecord {
    for (record in result.records) {
        if (record.recordKind == CangjieTypedRecordKinds.SYMBOL_CARD && record.symbol == symbol) {
            return record
        }
    }
    CangjieTypedRecord()
}
