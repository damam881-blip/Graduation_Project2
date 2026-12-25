/**
 * N5 - local v004 AI snapshot builder tests.
 *
 * Proves the snapshot is deterministic, chains per-section and snapshot
 * checksums, carries provenance, and fails closed when the version/pointer
 * state is not a validated published version or when the exported sections
 * are incomplete or tampered. Prerequisite: Firestore emulator on
 * 127.0.0.1:8080 for the persistence cases.
 */

import {test, after} from "node:test";
import assert from "node:assert/strict";
import {createRequire} from "node:module";
import {mkdtempSync, readFileSync, rmSync} from "node:fs";
import {tmpdir} from "node:os";
import {join} from "node:path";

import {initializeTestEnvironment} from "@firebase/rules-unit-testing";

const require = createRequire(import.meta.url);
const aiExport = require("../functions/scripts/ai-export.cjs");
const snapshot = require("../functions/scripts/ai-snapshot.cjs");

const PROJECT_ID = "demo-networking-aisnapshot";
const VERSION = "v004";

const env = await initializeTestEnvironment({
  projectId: PROJECT_ID,
  firestore: {host: "127.0.0.1", port: 8080},
});
const db = aiExport.getAdminDb({projectId: PROJECT_ID});
const tempDir = mkdtempSync(join(tmpdir(), "ai-snapshot-test-"));

const COURSE = {
  courseId: "course-01",
  order: 1,
  title: {en: "Networking Basics", ar: "أساسيات الشبكات"},
  description: {en: "Networks.", ar: "الشبكات."},
  status: "approved",
  contentVersion: VERSION,
};

const LESSON = {
  lessonId: "lesson-01-01",
  courseId: "course-01",
  order: 1,
  title: {en: "Nodes and Links", ar: "العقد والروابط"},
  summary: {en: "Devices exchange data.", ar: "تتبادل الأجهزة البيانات."},
  sections: [
    {
      sectionId: "sec-01",
      order: 1,
      type: "text",
      text: {en: "A network connects devices.", ar: "تربط الشبكة الأجهزة."},
    },
    {
      sectionId: "sec-02",
      order: 2,
      type: "image",
      alt: {en: "Two connected nodes", ar: "عقدتان متصلتان"},
      caption: {en: "A simple link", ar: "رابط بسيط"},
    },
  ],
  status: "approved",
  contentVersion: VERSION,
};

function exportedSections() {
  const built = aiExport.buildAiSections({
    courses: [COURSE],
    lessons: [LESSON],
    version: VERSION,
  });
  assert.equal(built.ok, true, JSON.stringify(built.errors));
  return built;
}

after(async () => {
  await env.clearFirestore();
  await env.cleanup();
  rmSync(tempDir, {recursive: true, force: true});
});

test("N5 v004 AI snapshot", async (t) => {
  await t.test("builds a deterministic snapshot with checksums and provenance", () => {
    const built = exportedSections();
    const aiSections = built.entries.map(([path, document]) => ({
      ...document,
      sectionId: path.split("/").pop(),
    }));
    const first = snapshot.buildSnapshot({version: VERSION, aiSections});
    const second = snapshot.buildSnapshot({version: VERSION, aiSections: [...aiSections].reverse()});
    assert.equal(first.ok, true, JSON.stringify(first.errors));
    assert.equal(second.ok, true, JSON.stringify(second.errors));
    assert.equal(first.document.snapshotChecksum, second.document.snapshotChecksum);
    assert.deepEqual(first.document, second.document);
    assert.equal(first.document.contentVersion, VERSION);
    assert.equal(first.document.model, "grounded-retrieval-v1");
    assert.equal(first.document.sectionCount, 2);
    assert.match(first.document.snapshotChecksum, /^[0-9a-f]{64}$/);
    for (const section of first.document.sections) {
      assert.match(section.checksum, /^[0-9a-f]{64}$/);
      assert.equal(section.checksum, snapshot.sha256Json(
        Object.fromEntries(Object.entries(section).filter(([key]) => key !== "checksum")),
      ));
      assert.equal(section.contentVersion, VERSION);
      assert.ok(section.sourceSectionRefs.includes("lesson-01-01#sec-01"));
      assert.ok(section.sourceSectionRefs.includes("lesson-01-01#sec-02"));
      assert.deepEqual(section.courseTitle, COURSE.title);
      assert.deepEqual(section.lessonTitle, LESSON.title);
      assert.equal(section.sourceChecksum.length, 64);
    }
    assert.equal(
      first.document.snapshotChecksum,
      snapshot.sha256Json({
        snapshotFormatVersion: 1,
        contentVersion: VERSION,
        model: "grounded-retrieval-v1",
        sectionCount: first.document.sectionCount,
        sections: first.document.sections,
      }),
    );
  });

  await t.test("rejects missing sections, version mismatch, and bad provenance", () => {
    const built = exportedSections();
    const aiSections = built.entries.map(([path, document]) => ({
      ...document,
      sectionId: path.split("/").pop(),
    }));

    assert.equal(snapshot.buildSnapshot({version: "v003", aiSections: []}).ok, false);
    const missing = snapshot.buildSnapshot({
      version: VERSION,
      aiSections: aiSections.slice(0, 1),
    });
    assert.equal(missing.ok, false);
    assert.ok(missing.errors.some((item) => item.code === "INCOMPLETE_BILINGUAL"));

    const brokenRefs = structuredClone(aiSections);
    brokenRefs[0].sourceSectionRefs = ["lesson-01-01#sections"];
    const badRefs = snapshot.buildSnapshot({version: VERSION, aiSections: brokenRefs});
    assert.equal(badRefs.ok, false);
    assert.ok(badRefs.errors.some((item) => item.code === "INVALID_SOURCE_REF"));

    const unapproved = structuredClone(aiSections);
    unapproved[1].approved = false;
    assert.equal(snapshot.buildSnapshot({version: VERSION, aiSections: unapproved}).ok, false);

    const leaked = structuredClone(aiSections);
    leaked[0].body += "\ncorrectOptionId: a";
    assert.equal(snapshot.buildSnapshot({version: VERSION, aiSections: leaked}).ok, false);
  });

  await t.test("refuses to run without a local emulator host", () => {
    assert.throws(() => snapshot.assertEmulatorEnv({}), /FIRESTORE_EMULATOR_HOST/);
    assert.throws(
      () => snapshot.assertEmulatorEnv({FIRESTORE_EMULATOR_HOST: "firestore.googleapis.com"}),
      /FIRESTORE_EMULATOR_HOST/,
    );
    assert.equal(
      snapshot.assertEmulatorEnv({FIRESTORE_EMULATOR_HOST: "127.0.0.1:8080"}),
      "127.0.0.1:8080",
    );
  });

  await t.test("generates the snapshot only from a published validated v004", async () => {
    await env.clearFirestore();
    const built = exportedSections();
    await db.doc("system/publishedContentVersion").set({
      contentVersion: VERSION,
      status: "published",
    });
    await db.doc(`contentVersions/${VERSION}`).set({
      contentVersion: VERSION,
      formatVersion: 1,
      status: "published",
      validation: {ok: true, errors: []},
      checksum: "published-checksum",
    });
    for (const [path, document] of built.entries) {
      await db.doc(path).set(document);
    }

    const outputPath = join(tempDir, "ai-sections-v004.json");
    const result = await snapshot.generateSnapshot(db, {version: VERSION, outputPath});
    assert.equal(result.ok, true, JSON.stringify(result.errors));
    assert.equal(result.file.written, true);
    assert.equal(result.summary.sectionCount, 2);
    const onDisk = JSON.parse(readFileSync(outputPath, "utf8"));
    assert.equal(onDisk.snapshotChecksum, result.summary.snapshotChecksum);

    const again = await snapshot.generateSnapshot(db, {version: VERSION, outputPath});
    assert.equal(again.ok, true);
    assert.equal(again.file.unchanged, true);
    assert.equal(again.file.written, false);

    // Pointer drift fails closed.
    await db.doc("system/publishedContentVersion").set({contentVersion: "v003"});
    const drifted = await snapshot.generateSnapshot(db, {version: VERSION, outputPath: join(tempDir, "x.json")});
    assert.equal(drifted.ok, false);
    assert.ok(drifted.errors.some((item) => item.code === "POINTER_MISMATCH"));

    // Non-published version fails closed.
    await db.doc("system/publishedContentVersion").set({contentVersion: VERSION});
    await db.doc(`contentVersions/${VERSION}`).update({status: "staging"});
    const staging = await snapshot.generateSnapshot(db, {version: VERSION, outputPath: join(tempDir, "x.json")});
    assert.equal(staging.ok, false);
    assert.ok(staging.errors.some((item) => item.code === "NOT_PUBLISHED"));

    // Failed validation document fails closed.
    await db.doc(`contentVersions/${VERSION}`).update({
      status: "published",
      validation: {ok: false, errors: ["boom"]},
    });
    const invalid = await snapshot.generateSnapshot(db, {version: VERSION, outputPath: join(tempDir, "x.json")});
    assert.equal(invalid.ok, false);
    assert.ok(invalid.errors.some((item) => item.code === "NOT_VALIDATED"));
  });
});
