# Dependency Risk Review — 2026-12-15

## Scope and result

Initial command: `npm audit --omit=dev` from `backend/functions` (Node 24.15.0,
npm 11.12.1). Initial result: **9 production-tree advisory entries, 2
critical and 7 moderate**. A controlled remediation was then applied:
`firebase-admin` was updated from pinned `14.5.0` to compatible pinned
`14.6.0`, followed by normal lockfile resolution and `npm install`; no
overrides, `npm audit fix --force`, or manual lockfile edits were used.
Final `npm audit --omit=dev`: **0 vulnerabilities**. The separate `backend`
package audit remains zero; this report concerns `backend/functions`.

These were transitive dependencies of `firebase-admin@14.5.0`, apart from the
development-only `cross-spawn` copy. The runtime library chain is principally
`firebase-admin` → `@google-cloud/firestore`/`@google-cloud/storage` →
Google client libraries and `faye-websocket`.

| Package | Severity | Installed path / chain | Advisory summary | Risk treatment |
|---|---|---|---|---|
| `cross-spawn@7.0.6` | Critical | `firebase-admin` → Firestore API → `google-gax` → `rimraf` → `glob` → `foreground-child` → `cross-spawn`; another copy is also under ESLint | Windows command injection / argument injection | It is present in the production dependency tree, although not a direct application import. Avoid passing untrusted command strings to process launchers. Update the dependency graph in a reviewed non-force change. |
| `websocket-driver@0.7.5` | Critical | `firebase-admin` → `@firebase/database-compat` → `faye-websocket` | Multiple malformed-frame/header denial-of-service and memory-exhaustion cases | Production dependency tree. Local emulator is not an internet-facing service; do not expose it to untrusted networks. Upgrade the owning Firebase dependency only after compatibility tests. |
| `fast-xml-parser@5.11.2` | Moderate | `firebase-admin` → `@google-cloud/storage` | XML validator/parser quadratic-time denial of service | Production dependency tree. Do not parse untrusted XML through this dependency; review patched compatible storage-client release. |
| `glob@10.5.0` | Moderate | `firebase-admin` → Firestore API → `google-gax` → `rimraf` | Cancellation timeout bypass and ignore-pattern behavior | Production transitive tooling/runtime tree. Review patched compatible Google client versions. |
| `gaxios@7.1.3` | Moderate | Firestore API → `google-auth-library` | Audit chain carries advisory through vulnerable `rimraf` | Production transitive. Prefer updating the parent Google client graph as a unit. |
| `gcp-metadata@8.1.4` | Moderate | Firestore API → Google auth → `gaxios` | Transitive advisory chain | Production transitive. Prefer parent-chain update and tests. |
| `google-gax@5.0.8` | Moderate | Firestore API | Depends on vulnerable `rimraf` chain | Production transitive. Evaluate compatible Firebase Admin / Firestore API graph. |
| `minimatch@9.0.9` | Moderate | `rimraf` → `glob`; additional `minimatch@10.2.6` is tooling | Glob-parts amplification DoS and escaping semantics | Production transitive copy plus separate dev copies. Update parent graph; do not blanket-force overrides. |
| `rimraf@5.0.10` | Moderate | Firestore API and Google client chain | Dependency of vulnerable `glob` chain | Production transitive. Update parent graph with compatibility tests. |

`npm ls` confirmed the final graph, including `websocket-driver@0.8.3`,
`fast-xml-parser@5.12.1`, updated Firestore API/Google client parents, and no
production advisory nodes. Compatibility evidence: `npm run build`, `npm run
lint`, content validation, and the complete explicit backend suite all passed
after the update. This removes the nine previously reported production-tree
findings for the local working tree; it is not a claim of general production
readiness because the project remains emulator-only and other operational risks
below remain.

## Other security boundaries still requiring deployment/owner review

- Firebase token revocation and disabled-account propagation windows.
- Account deletion partial-failure / retry behavior and retention obligations.
- No abuse-rate limiting; local emulator ports and HTTP asset serving must not
  be exposed to untrusted networks.
- Local SVG URLs use cleartext HTTP by design; production requires HTTPS and a
  production storage/CDN policy.
- Rules/indexes/storage configuration has only local emulator evidence; no
  production deployment was made or tested.
- Lesson JSON is persistently cached locally; SVG/image assets are not cached.
  Cache contains public lesson content, not private profiles, progress, or
  answer keys.
