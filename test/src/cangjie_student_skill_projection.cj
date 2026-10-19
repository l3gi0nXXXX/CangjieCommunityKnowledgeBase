public package cangjie_community_knowledge_base_test

import std.collection.ArrayList
import std.sort.*
import stdx.encoding.json.*

public func studentSkillProjectionPolicyValid(policy: String): Bool {
    policy == "full-skill-v1" || policy == "id-title-applicability-procedure-v1"
}

// Keep the entire procedure byte-for-byte; only audit frontmatter stays in the artifact.
public func renderStudentSkillProjectedEntry(id: String, title: String,
    applicability: String, procedure: String): String {
    "## ${id}: ${title}\nApplicability: ${applicability}\n\n${procedure}\n\n"
}

public func renderStudentSkillModelProjection(skills: ArrayList<CkbStudentSkillCandidate>): String {
    let ids = ArrayList<String>()
    for (skill in skills) { ids.add(skill.id) }
    let ordered = ids.toArray()
    sort(ordered)
    var prompt = ""
    for (id in ordered) {
        for (skill in skills) {
            if (skill.id == id) {
                prompt += renderStudentSkillProjectedEntry(skill.id, skill.title,
                    skill.applicability, skill.procedure)
            }
        }
    }
    prompt
}

// Callers validate the complete bundle separately before trusting its assets.
public func studentSkillProjectionPolicyFromJson(raw: String): String {
    let root = JsonValue.fromStr(raw.trimAscii()).asObject()
    let schema = root.get("schemaVersion").getOrThrow().asString().getValue()
    if (schema == "ckb-student-skill-bundle-v1" && root.getFields().size == 6) {
        return "full-skill-v1"
    }
    if (schema == "ckb-student-skill-bundle-v2" && root.getFields().size == 9 &&
        root.get("projectionPolicy").getOrThrow().asString().getValue() ==
        "id-title-applicability-procedure-v1") {
        return "id-title-applicability-procedure-v1"
    }
    throw IllegalArgumentException("skill_projection_policy_invalid")
}
