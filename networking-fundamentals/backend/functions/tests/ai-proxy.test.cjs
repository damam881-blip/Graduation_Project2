/**
 * N5-05 - trusted AI proxy unit tests.
 *
 * These tests run without the Firebase emulators by injecting the Firestore
 * and FastAPI seams. One test uses a local HTTP server to exercise the real
 * fetch client, internal token header, timeout, outage and malformed-response
 * handling.
 */

const {test} = require("node:test");
const assert = require("node:assert/strict");
const http = require("node:http");

const {
  createRateLimiter,
  invokeAi,
  parseAiRequest,
} = require("../lib/ai.js");

const UID = "student-1";

function view(overrides = {}) {
  return {
    answer: "Based on the approved course content:\n\nA LAN covers a small area.",
    language: "en",
    mode: "general",
    contentVersion: "v003",
    grounded: true,
    citations: [
      {
        sourceId: "lesson-01-01#sec-03",
        courseId: "course-01",
        lessonId: "lesson-01-01",
        sectionId: "sec-03",
        lessonTitle: "What is a Network?",
        courseTitle: "Networking Foundations",
      },
    ],
    model: "grounded-retrieval-v1",
    ...overrides,
  };
}

function baseDeps(overrides = {}) {
  const calls = {service: [], activeQuiz: [], courseAllowed: []};
  const deps = {
    now: () => 1000,
    rateLimiter: createRateLimiter(20, 60000),
    readActiveVersion: async () => "v003",
    hasActiveQuiz: async (uid, nowMs) => {
      calls.activeQuiz.push({uid, nowMs});
      return false;
    },
    isCourseAllowed: async (uid, version, courseId, lessonId) => {
      calls.courseAllowed.push({uid, version, courseId, lessonId});
      return true;
    },
    callService: async (payload) => {
      calls.service.push(payload);
      return {ok: true, data: view({language: payload.language, mode: payload.mode})};
    },
    ...overrides,
  };
  return {deps, calls};
}

test("parseAiRequest normalizes a valid general request", () => {
  const parsed = parseAiRequest({
    question: "  What is a LAN?  ",
    language: "en",
    history: [
      {role: "user", content: "Hi"},
      {role: "assistant", content: "Hello"},
    ],
  });

  assert.equal(parsed.ok, true);
  assert.equal(parsed.request.question, "What is a LAN?");
  assert.equal(parsed.request.mode, "general");
  assert.equal(parsed.request.history.length, 2);
  assert.equal("courseId" in parsed.request, false);
});

test("parseAiRequest rejects malformed or out-of-budget input", () => {
  const invalid = [
    null,
    [],
    {},
    {question: "   "},
    {question: "x".repeat(1001)},
    {question: "hi", language: "fr"},
    {question: "hi", mode: "exam"},
    {question: "hi", mode: "course"},
    {question: "hi", lessonId: "lesson-01-01"},
    {question: "hi", courseId: "../etc"},
    {question: "hi", lessonId: "bad"},
    {question: "hi", contentVersion: "v3"},
    {question: "hi", history: "nope"},
    {question: "hi", history: [{role: "system", content: "x"}]},
    {question: "hi", history: [{role: "user", content: ""}]},
    {
      question: "hi",
      history: Array.from({length: 11}, () => ({role: "user", content: "x"})),
    },
  ];

  for (const body of invalid) {
    const parsed = parseAiRequest(body);
    assert.equal(parsed.ok, false, JSON.stringify(body));
    assert.equal(parsed.code, "INVALID_REQUEST");
  }

  const course = parseAiRequest({
    question: "What is VLSM?",
    mode: "course",
    courseId: "course-03",
    lessonId: "lesson-03-02",
    contentVersion: "v003",
  });
  assert.equal(course.ok, true);
  assert.equal(course.request.courseId, "course-03");
  assert.equal(course.request.lessonId, "lesson-03-02");
});

test("createRateLimiter allows up to the limit inside one window", () => {
  const limiter = createRateLimiter(2, 1000);

  assert.equal(limiter.allow(UID, 0), true);
  assert.equal(limiter.allow(UID, 100), true);
  assert.equal(limiter.allow(UID, 200), false);
  assert.equal(limiter.allow("other-user", 200), true);
  assert.equal(limiter.allow(UID, 1001), true);
});

test("invokeAi forwards a validated request with the active content version", async () => {
  const {deps, calls} = baseDeps();

  const result = await invokeAi(
    UID,
    {
      question: "What is a LAN?",
      language: "en",
      mode: "general",
      courseId: "course-01",
      lessonId: "lesson-01-01",
      contentVersion: "v003",
      history: [{role: "user", content: "Hello"}],
    },
    deps
  );

  assert.equal(result.ok, true);
  assert.equal(result.data.grounded, true);
  assert.equal(result.data.citations[0].sourceId, "lesson-01-01#sec-03");
  assert.equal(calls.service.length, 1);
  const payload = calls.service[0];
  assert.equal(payload.contentVersion, "v003");
  assert.equal(payload.question, "What is a LAN?");
  assert.equal(payload.history.length, 1);
  // General mode never forwards course/lesson scoping.
  assert.equal("courseId" in payload, false);
  assert.equal("lessonId" in payload, false);
  assert.deepEqual(calls.activeQuiz, [{uid: UID, nowMs: 1000}]);
  assert.equal(calls.courseAllowed.length, 0);
});

test("invokeAi blocks while a quiz attempt is active", async () => {
  const {deps, calls} = baseDeps({hasActiveQuiz: async () => true});

  const result = await invokeAi(UID, {question: "What is a LAN?"}, deps);

  assert.deepEqual(result, {
    ok: false,
    code: "STATE_CONFLICT",
    details: {reason: "ACTIVE_QUIZ"},
  });
  assert.equal(calls.service.length, 0);
});

test("invokeAi rejects a stale content version before calling the service", async () => {
  const {deps, calls} = baseDeps();

  const result = await invokeAi(
    UID,
    {question: "What is a LAN?", contentVersion: "v001"},
    deps
  );

  assert.deepEqual(result, {
    ok: false,
    code: "STATE_CONFLICT",
    details: {reason: "CONTENT_VERSION_MISMATCH", currentContentVersion: "v003"},
  });
  assert.equal(calls.service.length, 0);
});

test("invokeAi enforces the per-user rate limit", async () => {
  const {deps, calls} = baseDeps({rateLimiter: createRateLimiter(1, 60000)});

  const first = await invokeAi(UID, {question: "What is a LAN?"}, deps);
  const second = await invokeAi(UID, {question: "What is a LAN?"}, deps);

  assert.equal(first.ok, true);
  assert.deepEqual(second, {
    ok: false,
    code: "SERVICE_UNAVAILABLE",
    details: {reason: "RATE_LIMITED"},
  });
  assert.equal(calls.service.length, 1);
});

test("invokeAi checks course access and lesson membership in course mode", async () => {
  const allowed = baseDeps();
  const ok = await invokeAi(
    UID,
    {
      question: "What is VLSM?",
      mode: "course",
      courseId: "course-03",
      lessonId: "lesson-03-02",
    },
    allowed.deps
  );

  assert.equal(ok.ok, true);
  assert.deepEqual(allowed.calls.courseAllowed, [
    {uid: UID, version: "v003", courseId: "course-03", lessonId: "lesson-03-02"},
  ]);
  assert.equal(allowed.calls.service[0].courseId, "course-03");
  assert.equal(allowed.calls.service[0].lessonId, "lesson-03-02");

  const denied = baseDeps({isCourseAllowed: async () => false});
  const rejected = await invokeAi(
    UID,
    {question: "What is VLSM?", mode: "course", courseId: "course-06"},
    denied.deps
  );
  assert.deepEqual(rejected, {
    ok: false,
    code: "FORBIDDEN",
    details: {reason: "COURSE_NOT_ALLOWED"},
  });
  assert.equal(denied.calls.service.length, 0);
});

test("invokeAi hides service failures and version drift as unavailable", async () => {
  const failure = baseDeps({
    callService: async () => ({ok: false, code: "SERVICE_UNAVAILABLE"}),
  });
  assert.deepEqual(
    await invokeAi(UID, {question: "What is a LAN?"}, failure.deps),
    {ok: false, code: "SERVICE_UNAVAILABLE"}
  );

  const drift = baseDeps({
    callService: async () => ({ok: true, data: view({contentVersion: "v002"})}),
  });
  assert.deepEqual(
    await invokeAi(UID, {question: "What is a LAN?"}, drift.deps),
    {ok: false, code: "SERVICE_UNAVAILABLE"}
  );

  const thrown = baseDeps({
    callService: async () => {
      throw new Error("socket hang up");
    },
  });
  assert.deepEqual(
    await invokeAi(UID, {question: "What is a LAN?"}, thrown.deps),
    {ok: false, code: "SERVICE_UNAVAILABLE"}
  );

  const noVersion = baseDeps({readActiveVersion: async () => null});
  assert.deepEqual(
    await invokeAi(UID, {question: "What is a LAN?"}, noVersion.deps),
    {ok: false, code: "SERVICE_UNAVAILABLE"}
  );

  const readFailure = baseDeps({
    readActiveVersion: async () => {
      throw new Error("firestore down");
    },
  });
  assert.deepEqual(
    await invokeAi(UID, {question: "What is a LAN?"}, readFailure.deps),
    {ok: false, code: "SERVICE_UNAVAILABLE"}
  );
});

test("invokeAi rejects invalid input without touching dependencies", async () => {
  const {deps, calls} = baseDeps();

  const result = await invokeAi(UID, {question: "", mode: "course"}, deps);

  assert.equal(result.ok, false);
  assert.equal(result.code, "INVALID_REQUEST");
  assert.equal(calls.activeQuiz.length, 0);
  assert.equal(calls.service.length, 0);
});

async function withServer(handler, run) {
  const server = http.createServer(handler);
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const address = server.address();
  try {
    await run(`http://127.0.0.1:${address.port}`);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
}

test("invokeAi calls the FastAPI contract with the internal token", async () => {
  let received = null;
  await withServer(
    (req, res) => {
      let body = "";
      req.on("data", (chunk) => {
        body += chunk;
      });
      req.on("end", () => {
        received = {
          method: req.method,
          url: req.url,
          token: req.headers["x-internal-token"],
          body: JSON.parse(body),
        };
        res.writeHead(200, {"Content-Type": "application/json"});
        res.end(JSON.stringify(view({language: "ar", mode: "course"})));
      });
    },
    async (url) => {
      const {deps} = baseDeps({
        callService: undefined,
        serviceUrl: url,
        internalToken: "secret-token",
      });
      const result = await invokeAi(
        UID,
        {
          question: "ما هو VLSM؟",
          language: "ar",
          mode: "course",
          courseId: "course-03",
        },
        deps
      );

      assert.equal(result.ok, true);
      assert.equal(result.data.language, "ar");
      assert.equal(received.method, "POST");
      assert.equal(received.url, "/v1/chat");
      assert.equal(received.token, "secret-token");
      assert.equal(received.body.contentVersion, "v003");
      assert.equal(received.body.courseId, "course-03");
    }
  );
});

test("invokeAi degrades on service outage, bad status, malformed JSON and timeout", async () => {
  await withServer(
    (req, res) => {
      if (req.url === "/slow/v1/chat") {
        setTimeout(() => {
          res.writeHead(200, {"Content-Type": "application/json"});
          res.end(JSON.stringify(view()));
        }, 200);
        return;
      }
      if (req.url === "/badjson/v1/chat") {
        res.writeHead(200, {"Content-Type": "application/json"});
        res.end("{not json");
        return;
      }
      res.writeHead(500, {"Content-Type": "application/json"});
      res.end(JSON.stringify({detail: "down"}));
    },
    async (url) => {
      for (const [path, timeoutMs] of [
        ["", 1000],
        ["/badjson", 1000],
        ["/slow", 20],
      ]) {
        const {deps} = baseDeps({
          callService: undefined,
          serviceUrl: `${url}${path}`,
          internalToken: "secret-token",
          timeoutMs,
        });
        const result = await invokeAi(UID, {question: "What is a LAN?"}, deps);
        assert.deepEqual(
          result,
          {ok: false, code: "SERVICE_UNAVAILABLE"},
          path
        );
      }
    }
  );

  const {deps} = baseDeps({
    callService: undefined,
    serviceUrl: "http://127.0.0.1:1",
  });
  const unreachable = await invokeAi(UID, {question: "What is a LAN?"}, deps);
  assert.deepEqual(unreachable, {ok: false, code: "SERVICE_UNAVAILABLE"});
});
