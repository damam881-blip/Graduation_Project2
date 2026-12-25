/**
 * N5 - local v004 AI snapshot builder.
 *
 * Reads the server-only AI sections exported for a published content version
 * from the local Firestore emulator, chains per-section checksums into one
 * deterministic snapshot, and writes it to the AI service's ignored `.local`
 * directory. The Python snapshot loader validates the same format and fails
 * closed on any mismatch, tampering, missing field, or wrong version.
 *
 * Contract: backend/docs/ai-export-n3.md and RUN_LOCAL.md.
 */

"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const {getAdminDb} = require("./content-import.cjs");

const POINTER_PATH = "system/publishedContentVersion";
const SNAPSHOT_FORMAT_VERSION = 1;
const MODEL_NAME = "grounded-retrieval-v1";
const REQUIRED_VERSION = "v004";
const VERSION_RE = /^v\d{3}$/;
const AI_SECTION_ID_RE = /^ai-c\d{2}-(?:l\d{2}|course)-\d{3}$/;
const COURSE_ID_RE = /^course-\d{2}$/;
const LESSON_ID_RE = /^lesson-\d{2}-\d{2}$/;
const HEX64_RE = /^[0-9a-f]{64}$/;
const LANGUAGES = ["en", "ar"];
const LOCAL_EMULATOR_RE = /^(?:127\.0\.0\.1|localhost|\[::1\])(?::\d+)?$/;
const FORBIDDEN_VALUE_PATTERNS = [
  /quiz-c0[1-6]-(?:l\d{2}|final)/i,
  /\bcorrectOption(?:Ids?)?\b/i,
  /\bcorrect\s+answers?\b/i,
  /\bcorrectAnswers?\b/i,
  /\bexplanation\b/i,
];
const DEFAULT_OUTPUT = path.resolve(
  __dirname,
  "..",
  "..",
  "..",
  "ai_service",
  ".local",
  "ai-sections-v004.json",
);

/**
 * Recursively sorts object keys so canonical JSON does not depend on key order.
 *
 * @param {unknown} value - JSON value.
 * @return {unknown} Canonicalized value.
 */
function canonicalize(value) {
  if (Array.isArray(value)) return value.map(canonicalize);
  if (value && typeof value === "object") {
    const out = {};
    for (const key of Object.keys(value).sort()) {
      out[key] = canonicalize(value[key]);
    }
    return out;
  }
  return value;
}

/**
 * Serializes a value the same way Python's json.dumps(sort_keys=True,
 * separators=(",", ":"), ensure_ascii=False) does for snapshot payloads.
 *
 * @param {unknown} value - JSON value.
 * @return {string} Canonical JSON text.
 */
function canonicalJson(value) {
  return JSON.stringify(canonicalize(value));
}

/**
 * Computes a lowercase SHA-256 hex digest over UTF-8 canonical JSON.
 *
 * @param {unknown} value - JSON value.
 * @return {string} Digest.
 */
function sha256Json(value) {
  return crypto.createHash("sha256").update(canonicalJson(value), "utf8").digest("hex");
}

/**
 * Fails unless FIRESTORE_EMULATOR_HOST points at a local emulator address.
 *
 * @param {object} env - Environment variables.
 * @return {string} The validated emulator host.
 */
function assertEmulatorEnv(env = process.env) {
  const host = env.FIRESTORE_EMULATOR_HOST;
  if (typeof host !== "string" || !LOCAL_EMULATOR_RE.test(host)) {
    throw new Error(
      "FIRESTORE_EMULATOR_HOST must point to the local Firestore emulator (127.0.0.1:8080)",
    );
  }
  return host;
}

/**
 * Checks a bilingual title object.
 *
 * @param {unknown} value - Candidate value.
 * @param {string} where - Error location.
 * @param {object[]} errors - Accumulator.
 * @return {object|null} Normalized title, or null.
 */
function readBilingualTitle(value, where, errors) {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    errors.push({code: "MISSING_FIELD", where, message: "bilingual title required"});
    return null;
  }
  if (Object.keys(value).sort().join(",") !== "ar,en") {
    errors.push({code: "MISSING_FIELD", where, message: "title must contain exactly en and ar"});
    return null;
  }
  const out = {};
  for (const language of LANGUAGES) {
    const text = value[language];
    if (typeof text !== "string" || !text.trim()) {
      errors.push({code: "MISSING_FIELD", where: `${where}.${language}`, message: "title must be non-empty"});
      return null;
    }
    out[language] = text.trim();
  }
  return out;
}

/**
 * Scans a generated section for protected assessment tokens.
 *
 * @param {unknown} value - Value to scan.
 * @param {string} where - Location.
 * @param {object[]} errors - Accumulator.
 * @return {void}
 */
function scanForbiddenValues(value, where, errors) {
  if (typeof value === "string") {
    for (const pattern of FORBIDDEN_VALUE_PATTERNS) {
      if (pattern.test(value)) {
        errors.push({
          code: "PROTECTED_LEAK",
          where,
          message: "forbidden assessment token in snapshot section",
        });
      }
    }
    return;
  }
  if (Array.isArray(value)) {
    value.forEach((item, index) => scanForbiddenValues(item, `${where}[${index}]`, errors));
    return;
  }
  if (value && typeof value === "object") {
    for (const [key, child] of Object.entries(value)) {
      scanForbiddenValues(child, `${where}.${key}`, errors);
    }
  }
}

/**
 * Chain-hashes one snapshot section without its own `checksum` field.
 *
 * @param {object} section - Snapshot section.
 * @return {string} SHA-256 hex digest.
 */
function sectionChecksum(section) {
  const payload = {};
  for (const [key, value] of Object.entries(section)) {
    if (key !== "checksum") payload[key] = value;
  }
  return sha256Json(payload);
}

/**
 * Chain-hashes a snapshot document without its own `snapshotChecksum` field.
 *
 * @param {object} document - Snapshot document.
 * @return {string} SHA-256 hex digest.
 */
function snapshotChecksum(document) {
  return sha256Json({
    snapshotFormatVersion: document.snapshotFormatVersion,
    contentVersion: document.contentVersion,
    model: document.model,
    sectionCount: document.sectionCount,
    sections: document.sections,
  });
}

/**
 * Builds and validates the deterministic snapshot from exported AI sections.
 *
 * @param {object} options - Build options.
 * @param {string} options.version - Published version ID (`v004`).
 * @param {object[]} options.aiSections - Firestore aiSections documents.
 * @return {object} Build result `{ok, errors, document, summary}`.
 */
function buildSnapshot({version, aiSections = []} = {}) {
  const errors = [];
  if (!VERSION_RE.test(version || "")) {
    return {ok: false, errors: [{code: "INVALID_VERSION", where: "version", message: "expected ^v\\d{3}$"}]};
  }
  if (!Array.isArray(aiSections) || aiSections.length === 0) {
    return {ok: false, errors: [{code: "NO_SECTIONS", where: "aiSections", message: "no exported AI sections"}]};
  }

  const mapped = [];
  for (const [index, item] of aiSections.entries()) {
    const where = `aiSections[${index}]`;
    if (!item || typeof item !== "object") {
      errors.push({code: "INVALID_SECTION", where, message: "section must be an object"});
      continue;
    }
    scanForbiddenValues(item, where, errors);
    const aiSectionId = item.sectionId || item.aiSectionId;
    if (typeof aiSectionId !== "string" || !AI_SECTION_ID_RE.test(aiSectionId)) {
      errors.push({code: "INVALID_ID", where, message: "invalid aiSectionId"});
      continue;
    }
    if (item.approved !== true) {
      errors.push({code: "NOT_APPROVED", where, message: "approved must be true"});
      continue;
    }
    if (!COURSE_ID_RE.test(item.courseId || "") || !LESSON_ID_RE.test(item.lessonId || "")) {
      errors.push({code: "INVALID_ID", where, message: "invalid courseId/lessonId"});
      continue;
    }
    if (item.lessonId.split("-")[1] !== item.courseId.split("-")[1]) {
      errors.push({code: "BROKEN_REFERENCE", where, message: "lesson does not belong to course"});
      continue;
    }
    if (!LANGUAGES.includes(item.language)) {
      errors.push({code: "INVALID_LANGUAGE", where, message: "language must be en or ar"});
      continue;
    }
    const suffix = item.language === "en" ? "-001" : "-002";
    if (!aiSectionId.endsWith(suffix)) {
      errors.push({code: "INVALID_ID", where, message: "aiSectionId suffix does not match language"});
      continue;
    }
    if (item.sourceRef !== `${item.lessonId}#sections`) {
      errors.push({code: "INVALID_SOURCE_REF", where, message: "unexpected sourceRef"});
      continue;
    }
    if (typeof item.body !== "string" || !item.body.trim()) {
      errors.push({code: "MISSING_FIELD", where: `${where}.body`, message: "body must be non-empty"});
      continue;
    }
    if (!Array.isArray(item.sourceSectionRefs) || item.sourceSectionRefs.length === 0) {
      errors.push({
        code: "MISSING_FIELD",
        where: `${where}.sourceSectionRefs`,
        message: "sourceSectionRefs is required",
      });
      continue;
    }
    const refRe = new RegExp(`^${item.lessonId.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}#sec-\\d{2}$`);
    const seenRefs = new Set();
    let refsValid = true;
    for (const ref of item.sourceSectionRefs) {
      if (typeof ref !== "string" || !refRe.test(ref) || seenRefs.has(ref)) {
        errors.push({
          code: "INVALID_SOURCE_REF",
          where: `${where}.sourceSectionRefs`,
          message: "invalid or duplicate source section ref",
        });
        refsValid = false;
        break;
      }
      seenRefs.add(ref);
    }
    if (!refsValid) continue;
    if (!Number.isInteger(item.order) || item.order < 1) {
      errors.push({code: "INVALID_ORDER", where: `${where}.order`, message: "order must be a positive integer"});
      continue;
    }
    if (typeof item.checksum !== "string" || !HEX64_RE.test(item.checksum)) {
      errors.push({code: "INVALID_CHECKSUM", where: `${where}.checksum`, message: "invalid source checksum"});
      continue;
    }
    const courseTitle = readBilingualTitle(item.courseTitle, `${where}.courseTitle`, errors);
    const lessonTitle = readBilingualTitle(item.lessonTitle, `${where}.lessonTitle`, errors);
    if (!courseTitle || !lessonTitle) continue;

    const base = {
      aiSectionId,
      contentVersion: version,
      courseId: item.courseId,
      courseTitle,
      lessonId: item.lessonId,
      lessonTitle,
      language: item.language,
      body: item.body,
      sourceRef: item.sourceRef,
      sourceSectionRefs: [...item.sourceSectionRefs],
      order: item.order,
      approved: true,
      sourceChecksum: item.checksum,
    };
    mapped.push({...base, checksum: sectionChecksum(base)});
  }

  if (errors.length > 0) return {ok: false, errors};

  mapped.sort((left, right) =>
    left.order - right.order || left.aiSectionId.localeCompare(right.aiSectionId));

  const seenIds = new Set();
  const seenLessonLanguage = new Set();
  const courseTitles = new Map();
  const lessonTitles = new Map();
  const lessonCourse = new Map();
  const lessonLanguages = new Map();
  for (const [index, section] of mapped.entries()) {
    const where = `sections[${index}]`;
    if (seenIds.has(section.aiSectionId)) {
      errors.push({code: "DUPLICATE_ID", where, message: `duplicate ${section.aiSectionId}`});
    }
    seenIds.add(section.aiSectionId);

    const lessonLanguage = `${section.lessonId}/${section.language}`;
    if (seenLessonLanguage.has(lessonLanguage)) {
      errors.push({code: "DUPLICATE_ID", where, message: `duplicate ${lessonLanguage}`});
    }
    seenLessonLanguage.add(lessonLanguage);

    const courseTitleKey = JSON.stringify(section.courseTitle);
    if (courseTitles.has(section.courseId) && courseTitles.get(section.courseId) !== courseTitleKey) {
      errors.push({code: "INCONSISTENT_TITLE", where, message: `inconsistent courseTitle for ${section.courseId}`});
    }
    courseTitles.set(section.courseId, courseTitleKey);

    const lessonTitleKey = JSON.stringify(section.lessonTitle);
    if (lessonTitles.has(section.lessonId) && lessonTitles.get(section.lessonId) !== lessonTitleKey) {
      errors.push({code: "INCONSISTENT_TITLE", where, message: `inconsistent lessonTitle for ${section.lessonId}`});
    }
    lessonTitles.set(section.lessonId, lessonTitleKey);

    if (lessonCourse.has(section.lessonId) && lessonCourse.get(section.lessonId) !== section.courseId) {
      errors.push({code: "BROKEN_REFERENCE", where, message: `${section.lessonId} attached to multiple courses`});
    }
    lessonCourse.set(section.lessonId, section.courseId);

    if (!lessonLanguages.has(section.lessonId)) lessonLanguages.set(section.lessonId, new Set());
    lessonLanguages.get(section.lessonId).add(section.language);
  }
  for (const [lessonId, languages] of lessonLanguages) {
    if (languages.size !== LANGUAGES.length) {
      errors.push({
        code: "INCOMPLETE_BILINGUAL",
        where: lessonId,
        message: `${lessonId} must have both en and ar sections`,
      });
    }
  }
  if (errors.length > 0) return {ok: false, errors};

  const document = {
    snapshotFormatVersion: SNAPSHOT_FORMAT_VERSION,
    contentVersion: version,
    model: MODEL_NAME,
    sectionCount: mapped.length,
    sections: mapped,
    snapshotChecksum: "",
  };
  document.snapshotChecksum = snapshotChecksum(document);

  return {
    ok: true,
    errors: [],
    document,
    summary: {
      contentVersion: version,
      model: MODEL_NAME,
      sectionCount: mapped.length,
      sectionIds: mapped.map((section) => section.aiSectionId),
      snapshotChecksum: document.snapshotChecksum,
    },
  };
}

/**
 * Reads the published v004 source and AI sections from Firestore and writes
 * the validated snapshot. Fails closed if the pointer/version/sections are not
 * published for the requested version.
 *
 * @param {object} db - Admin Firestore.
 * @param {object} options - Generation options.
 * @param {string} options.version - Required published version.
 * @param {string} options.outputPath - Snapshot output path.
 * @param {boolean} [options.write] - Whether to write the snapshot file.
 * @return {Promise<object>} Result with errors, summary and file status.
 */
async function generateSnapshot(db, {version = REQUIRED_VERSION, outputPath = DEFAULT_OUTPUT, write = true} = {}) {
  const errors = [];
  if (!VERSION_RE.test(version || "")) {
    return {ok: false, errors: [{code: "INVALID_VERSION", where: "version", message: "expected ^v\\d{3}$"}]};
  }
  if (!outputPath) {
    return {ok: false, errors: [{code: "MISSING_OUTPUT", where: "output", message: "output path required"}]};
  }

  const pointerSnap = await db.doc(POINTER_PATH).get();
  const pointerVersion = pointerSnap.exists ? pointerSnap.data().contentVersion || null : null;
  if (!pointerSnap.exists || !pointerVersion) {
    errors.push({code: "POINTER_MISSING", where: POINTER_PATH, message: "published pointer missing"});
  } else if (pointerVersion !== version) {
    errors.push({
      code: "POINTER_MISMATCH",
      where: POINTER_PATH,
      message: `active contentVersion ${pointerVersion} does not match retained ${version}`,
    });
  }

  const versionSnap = await db.doc(`contentVersions/${version}`).get();
  if (!versionSnap.exists) {
    errors.push({code: "VERSION_MISSING", where: `contentVersions/${version}`, message: "version document missing"});
  } else {
    const versionData = versionSnap.data();
    if (versionData.contentVersion !== version) {
      errors.push({
        code: "VERSION_MISMATCH",
        where: `contentVersions/${version}`,
        message: "version document contentVersion differs",
      });
    }
    if (versionData.status !== "published") {
      errors.push({
        code: "NOT_PUBLISHED",
        where: `contentVersions/${version}`,
        message: `version status is ${versionData.status || "missing"}`,
      });
    }
    if (!versionData.validation || versionData.validation.ok !== true) {
      errors.push({
        code: "NOT_VALIDATED",
        where: `contentVersions/${version}`,
        message: "version validation must be ok before snapshot",
      });
    }
  }
  if (errors.length > 0) return {ok: false, errors};

  const sectionsSnap = await db.collection(`contentVersions/${version}/aiSections`).get();
  const aiSections = sectionsSnap.docs.map((doc) => ({...doc.data(), sectionId: doc.id}));
  const built = buildSnapshot({version, aiSections});
  if (!built.ok) return built;

  const text = `${JSON.stringify(built.document, null, 2)}\n`;
  let file = {path: outputPath, requested: write, written: false, unchanged: false};
  if (write) {
    fs.mkdirSync(path.dirname(outputPath), {recursive: true});
    const existing = fs.existsSync(outputPath) ? fs.readFileSync(outputPath, "utf8") : null;
    if (existing === text) {
      file = {...file, unchanged: true};
    } else {
      const tempPath = `${outputPath}.tmp-${process.pid}`;
      fs.writeFileSync(tempPath, text, "utf8");
      fs.renameSync(tempPath, outputPath);
      file = {...file, written: true};
    }
  }
  return {
    ok: true,
    errors: [],
    version,
    pointerVersion,
    summary: built.summary,
    document: built.document,
    file,
  };
}

/**
 * Loads the Admin SDK handle for the local emulator project.
 *
 * @param {object} options - Project options.
 * @param {string} [options.projectId] - Firebase project ID.
 * @return {object} Firestore instance.
 */
function getLocalAdminDb({projectId = process.env.GCLOUD_PROJECT || "demo-networking-p1"} = {}) {
  assertEmulatorEnv(process.env);
  return getAdminDb({projectId});
}

module.exports = {
  DEFAULT_OUTPUT,
  MODEL_NAME,
  POINTER_PATH,
  REQUIRED_VERSION,
  SNAPSHOT_FORMAT_VERSION,
  assertEmulatorEnv,
  buildSnapshot,
  canonicalJson,
  generateSnapshot,
  getLocalAdminDb,
  sha256Json,
  snapshotChecksum,
};
