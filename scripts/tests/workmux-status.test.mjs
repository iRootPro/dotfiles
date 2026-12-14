import assert from "node:assert/strict";
import { EventEmitter } from "node:events";
import { setImmediate } from "node:timers/promises";
import test from "node:test";
import workmuxStatus from "../../pi/agent/extensions/workmux-status.ts";

// Only the extension is loaded: no Pi runtime, session files or real workmux.
async function harness({ activeCount, exec } = {}) {
  const bus = new EventEmitter();
  const handlers = new Map();
  const commands = [];
  let idle = true;
  let aborted = false;
  const ctx = {
    cwd: "/test",
    isIdle: () => idle,
    sessionManager: {
      getBranch: () => [{
        type: "message",
        message: { role: "assistant", stopReason: aborted ? "aborted" : "stop" },
      }],
    },
  };
  const pi = {
    events: {
      on(channel, handler) {
        bus.on(channel, handler);
        return () => bus.off(channel, handler);
      },
      emit: (channel, data) => bus.emit(channel, data),
    },
    on: (event, handler) => handlers.set(event, handler),
    async exec(command, args) {
      commands.push([command, ...args]);
      return exec ? exec(command, args) : { code: 0 };
    },
  };
  if (activeCount !== undefined) {
    bus.on("suba:activity:request", () => bus.emit("suba:activity", { activeCount }));
  }
  workmuxStatus(pi);
  const call = (event, data = {}) => handlers.get(event)(data, ctx);
  await call("session_start");
  return {
    bus,
    call,
    commands,
    statuses: () => commands.filter((entry) => entry[1] === "set-window-status").map((entry) => entry[2]),
    async emit(channel, data) {
      bus.emit(channel, data);
      // Production event-bus callbacks are not awaited; let queued writes drain.
      await setImmediate();
    },
    async start() {
      idle = false;
      await call("agent_start");
    },
    async settle({ abort = false } = {}) {
      idle = true;
      aborted = abort;
      await call("agent_settled");
    },
  };
}

for (const activeCount of [undefined, 0]) {
  test(`question waits and resumes (activity publisher: ${activeCount !== undefined})`, async () => {
    const h = await harness({ activeCount });
    await h.start();
    await h.emit("rpiv:ask-user:blocked", { active: true });
    assert.equal(h.statuses().at(-1), "waiting");
    // Answer, cancel and error all end with the same documented false event.
    await h.emit("rpiv:ask-user:blocked", { active: false });
    assert.equal(h.statuses().at(-1), "working");
    await h.settle();
    assert.equal(h.statuses().at(-1), "done");
  });
}

test("overlapping questionnaires keep waiting until both close", async () => {
  const h = await harness();
  await h.start();
  await h.emit("rpiv:ask-user:blocked", { active: true });
  await h.emit("rpiv:ask-user:blocked", { active: true });
  await h.emit("rpiv:ask-user:blocked", { active: false });
  assert.equal(h.statuses().at(-1), "waiting");
  await h.emit("rpiv:ask-user:blocked", { active: false });
  assert.equal(h.statuses().at(-1), "working");
});

test("permission waits are matched by request ID, not tool or decision outcome", async () => {
  const h = await harness({ activeCount: 0 });
  await h.start();
  await h.emit("permissions:ui_prompt", { requestId: "one" });
  await h.emit("permissions:ui_prompt", { requestId: "one" }); // repeated broadcast
  await h.emit("permissions:ui_prompt", { requestId: "two", forwarding: { requesterSessionId: "child" } });
  assert.equal(h.statuses().at(-1), "waiting");
  await h.emit("permissions:decision", { requestId: "unrelated", resolution: "policy_allow" });
  await h.emit("permissions:decision", { requestId: "one", result: "deny" });
  assert.equal(h.statuses().at(-1), "waiting");
  await h.emit("permissions:decision", { requestId: "two", result: "allow" });
  assert.equal(h.statuses().at(-1), "working");
});

test("question and permission waits do not clear one another", async () => {
  const h = await harness();
  await h.start();
  await h.emit("rpiv:ask-user:blocked", { active: true });
  await h.emit("permissions:ui_prompt", { requestId: "approval" });
  await h.emit("rpiv:ask-user:blocked", { active: false });
  assert.equal(h.statuses().at(-1), "waiting");
  await h.emit("permissions:decision", { requestId: "approval", resolution: "prompt_unanswered" });
  assert.equal(h.statuses().at(-1), "working");
});

test("activity updates, agent start and settle cannot overwrite a pending prompt", async () => {
  const h = await harness({ activeCount: 0 });
  await h.emit("permissions:ui_prompt", { requestId: "approval" });
  await h.start();
  await h.emit("suba:activity", { activeCount: 2 });
  await h.settle();
  assert.equal(h.statuses().at(-1), "waiting");
  await h.emit("permissions:decision", { requestId: "approval" });
  assert.equal(h.statuses().at(-1), "working"); // children still active
  await h.emit("suba:activity", { activeCount: 0 });
  assert.equal(h.statuses().at(-1), "done");
});

test("a forwarded permission prompt while parent is idle restores done", async () => {
  const h = await harness();
  await h.emit("permissions:ui_prompt", { requestId: "forwarded" });
  await h.emit("permissions:decision", { requestId: "forwarded" });
  assert.deepEqual(h.statuses(), ["waiting", "done"]);
});

test("malformed broadcasts and unrelated decisions do not change status", async () => {
  const h = await harness();
  await h.start();
  for (const data of [null, {}, { requestId: 1 }, { requestId: "" }]) {
    await h.emit("permissions:ui_prompt", data);
    await h.emit("permissions:decision", data);
  }
  for (const data of [null, {}, { active: "true" }]) {
    await h.emit("rpiv:ask-user:blocked", data);
  }
  await h.emit("permissions:decision", { requestId: "unseen" });
  assert.deepEqual(h.statuses(), ["working"]);
});

test("shutdown clears working without an activity publisher", async () => {
  const h = await harness();
  await h.start();
  assert.equal(h.statuses().at(-1), "working");
  await h.call("session_shutdown");
  assert.equal(h.statuses().at(-1), "done");
});

test("shutdown clears waiting without an activity publisher and unsubscribes", async () => {
  const h = await harness();
  await h.start();
  await h.emit("rpiv:ask-user:blocked", { active: true });
  await h.call("session_shutdown");
  assert.equal(h.statuses().at(-1), "done");
  const before = h.statuses().length;
  await h.emit("permissions:ui_prompt", { requestId: "stale" });
  await h.emit("rpiv:ask-user:blocked", { active: true });
  assert.equal(h.statuses().length, before);
  assert.equal(h.bus.listenerCount("rpiv:ask-user:blocked"), 0);
});

test("session start resets waits and replaces listeners rather than duplicating them", async () => {
  const h = await harness({ activeCount: 0 });
  await h.emit("permissions:ui_prompt", { requestId: "old" });
  await h.emit("rpiv:ask-user:blocked", { active: true });
  await h.call("session_start");
  assert.equal(h.statuses().at(-1), "done");
  assert.equal(h.bus.listenerCount("permissions:ui_prompt"), 1);
  assert.equal(h.bus.listenerCount("rpiv:ask-user:blocked"), 1);
  await h.start();
  await h.emit("rpiv:ask-user:blocked", { active: true });
  await h.emit("rpiv:ask-user:blocked", { active: false });
  assert.equal(h.statuses().at(-1), "working");
});

test("aborted-run behavior remains unchanged", async () => {
  const h = await harness();
  await h.start();
  await h.settle({ abort: true });
  assert.deepEqual(h.statuses(), ["working"]);
});

test("status writes remain ordered and a failed write is retried", async () => {
  let release;
  let failWaiting = true;
  const h = await harness({
    activeCount: 0,
    exec: async (_command, args) => {
      if (args[1] === "working") await new Promise((resolve) => { release = resolve; });
      if (args[1] === "waiting" && failWaiting) {
        failWaiting = false;
        return { code: 1 };
      }
      return { code: 0 };
    },
  });
  const started = h.start();
  await setImmediate();
  h.bus.emit("rpiv:ask-user:blocked", { active: true });
  assert.deepEqual(h.statuses(), ["done", "working"]);
  release();
  await started;
  await setImmediate();
  assert.equal(h.statuses().at(-1), "waiting");
  await h.emit("suba:activity", { activeCount: 1 });
  assert.deepEqual(h.statuses().slice(-2), ["waiting", "waiting"]);
});
