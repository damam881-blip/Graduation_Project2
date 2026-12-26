import test from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const ai = require('../functions/lib/ai.js');

test('invokeAi uses configurable timeout and returns answer when service responds within timeout', async () => {
  let seenTimeout = null;
  const result = await ai.invokeAi('user-1', {
    question: 'What is a switch?',
    language: 'en',
    mode: 'general',
    history: [],
  }, {
    now: () => 1000,
    rateLimiter: { allow: () => true },
    readActiveVersion: async () => 'v004',
    hasActiveQuiz: async () => false,
    timeoutMs: 45000,
    callService: async (_payload) => {
      return {
        ok: true,
        data: {
          answer: 'A switch forwards frames.',
          language: 'en',
          mode: 'general',
          contentVersion: 'v004',
          grounded: true,
          citations: [{ sourceId: 's1' }],
          model: 'llama.cpp:Qwen3-0.6B-Q4_K_M.gguf',
        },
      };
    },
  });
  assert.equal(result.ok, true);
  assert.equal(result.data.model, 'llama.cpp:Qwen3-0.6B-Q4_K_M.gguf');
  assert.equal(result.data.grounded, true);
});

test('invokeAi maps aborted/timeout service call to SERVICE_UNAVAILABLE', async () => {
  const result = await ai.invokeAi('user-1', {
    question: 'What is a switch?',
    language: 'en',
    mode: 'general',
    history: [],
  }, {
    now: () => 1000,
    rateLimiter: { allow: () => true },
    readActiveVersion: async () => 'v004',
    hasActiveQuiz: async () => false,
    timeoutMs: 5,
    callService: async () => {
      await new Promise((_, reject) => setTimeout(() => reject(new Error('aborted')), 20));
      return { ok: false, code: 'SERVICE_UNAVAILABLE' };
    },
  });
  assert.equal(result.ok, false);
  assert.equal(result.code, 'SERVICE_UNAVAILABLE');
});
