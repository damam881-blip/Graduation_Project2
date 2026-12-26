/**
 * N5 CLI: build the local AI snapshot from exported v004 AI sections.
 *
 * Run from backend/functions after the v004 content is published and its AI
 * sections are exported to the local Firestore emulator:
 *
 *   node scripts/export-ai-snapshot.cjs --version v004
 *
 * The snapshot is written to ai_service/.local/ai-sections-v004.json (ignored
 * by git) so it can be shipped to the device test environment without ever
 * committing approved lesson prose into the AI service.
 */

"use strict";

const path = require("node:path");
const snapshot = require("./ai-snapshot.cjs");

/**
 * Parses --key value and --flag arguments.
 *
 * @param {string[]} argv - Raw arguments.
 * @return {object} Parsed arguments.
 */
function parseArgs(argv) {
  const args = {};
  for (let index = 0; index < argv.length; index += 1) {
    const token = argv[index];
    if (!token.startsWith("--")) continue;
    const key = token.slice(2).replace(/-([a-z])/g, (_, letter) => letter.toUpperCase());
    const next = argv[index + 1];
    if (next !== undefined && !next.startsWith("--")) {
      args[key] = next;
      index += 1;
    } else {
      args[key] = true;
    }
  }
  return args;
}

/**
 * Runs the snapshot generator.
 *
 * @return {Promise<void>} Resolves when the command completes.
 */
async function main() {
  const args = parseArgs(process.argv.slice(2));
  const version = typeof args.version === "string" ? args.version : snapshot.REQUIRED_VERSION;
  const outputPath = typeof args.output === "string" ?
    path.resolve(args.output) :
    snapshot.DEFAULT_OUTPUT;
  const db = snapshot.getLocalAdminDb({projectId: args.project || undefined});
  const result = await snapshot.generateSnapshot(db, {
    version,
    outputPath,
    write: args.noWrite !== true,
  });

  if (!result.ok) {
    console.error(JSON.stringify({
      command: "snapshot",
      version,
      ok: false,
      errors: result.errors,
    }, null, 2));
    process.exitCode = 2;
    return;
  }

  console.log(JSON.stringify({
    command: "snapshot",
    ok: true,
    version: result.version,
    pointerVersion: result.pointerVersion,
    ...result.summary,
    file: result.file,
  }, null, 2));
}

main().catch((error) => {
  console.error(`${error.message}`);
  process.exitCode = 1;
});
