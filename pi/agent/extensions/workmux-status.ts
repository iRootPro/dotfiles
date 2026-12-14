/**
 * Workmux status tracking extension for pi.
 *
 * Reports agent status to workmux for tmux window status display.
 * See: https://workmux.raine.dev/guide/status-tracking
 */

import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";

type AssistantState = { stopReason?: string; errorMessage?: string };

export default function (pi: ExtensionAPI) {
  let sessionActive = false;
  let parentWorking = false;
  let activeCount: number | undefined;
  let subscriptions: Array<() => void> = [];
  let questionWaits = 0;
  const permissionWaits = new Set<string>();
  let writes = Promise.resolve();
  let lastStatus: string | undefined;

  function setStatus(status: string) {
    const deduplicate = activeCount !== undefined;
    // Event bus callbacks are not awaited by pi. Serialize external writes so an
    // older command cannot finish after a newer status and overwrite it.
    writes = writes.then(async () => {
      if (deduplicate && status === lastStatus) return;
      try {
        const { code } = await pi.exec("workmux", ["set-window-status", status]);
        lastStatus = code === 0 ? status : undefined;
      } catch {
        lastStatus = undefined;
      }
    });
    return writes;
  }

  function isWorking() {
    return parentWorking || (activeCount ?? 0) > 0;
  }

  function isWaiting() {
    return questionWaits > 0 || permissionWaits.size > 0;
  }

  function reportActivity() {
    // A human-facing prompt needs attention even if sibling agents still work.
    if (isWaiting()) return setStatus("waiting");
    return setStatus(isWorking() ? "working" : "done");
  }

  function unsubscribe() {
    for (const dispose of subscriptions) dispose();
    subscriptions = [];
  }

  function requestId(data: unknown): string | undefined {
    if (!data || typeof data !== "object") return;
    const id = (data as { requestId?: unknown }).requestId;
    return typeof id === "string" && id.length > 0 ? id : undefined;
  }

  function latestAssistantWasAborted(ctx: ExtensionContext) {
    const branch = ctx.sessionManager.getBranch() as Array<{
      type?: string;
      message?: AssistantState & { role?: string };
    }>;
    for (let index = branch.length - 1; index >= 0; index--) {
      const entry = branch[index];
      if (entry?.type !== "message" || entry.message?.role !== "assistant") {
        continue;
      }
      return (
        entry.message.stopReason === "aborted" ||
        (entry.message.stopReason === "error" &&
          /\boperation was aborted\b/i.test(entry.message.errorMessage ?? ""))
      );
    }
    return false;
  }

  pi.on("session_start", async (_event, ctx) => {
    unsubscribe();
    sessionActive = false;
    await writes;
    questionWaits = 0;
    permissionWaits.clear();
    activeCount = undefined;
    lastStatus = undefined;
    parentWorking = !ctx.isIdle();
    await pi.exec("workmux", ["register-agent"]).catch(() => {});
    sessionActive = true;
    subscriptions = [
      pi.events.on("suba:activity", (data) => {
        if (!sessionActive || !data || typeof data !== "object") return;
        const count = (data as { activeCount?: unknown }).activeCount;
        if (typeof count !== "number" || !Number.isSafeInteger(count) || count < 0) return;
        activeCount = count;
        return reportActivity();
      }),
      pi.events.on("rpiv:ask-user:blocked", (data) => {
        if (!sessionActive || !data || typeof data !== "object") return;
        const active = (data as { active?: unknown }).active;
        if (typeof active !== "boolean") return;
        // The installed questionnaire emits one true/false pair per UI wait.
        questionWaits = Math.max(0, questionWaits + (active ? 1 : -1));
        return reportActivity();
      }),
      pi.events.on("permissions:ui_prompt", (data) => {
        if (!sessionActive) return;
        const id = requestId(data);
        if (!id) return;
        permissionWaits.add(id);
        return reportActivity();
      }),
      pi.events.on("permissions:decision", (data) => {
        if (!sessionActive) return;
        const id = requestId(data);
        // Auto-allowed requests must not clear another pending dialog.
        if (!id || !permissionWaits.delete(id)) return;
        return reportActivity();
      }),
    ];
    // The publisher may have restored children before this handler subscribed.
    pi.events.emit("suba:activity:request", {});
    await writes;
  });

  pi.on("agent_start", async () => {
    if (!sessionActive) return;
    parentWorking = true;
    await reportActivity();
  });

  pi.on("agent_settled", async (_event, ctx) => {
    if (!sessionActive) return;
    const wasAborted = latestAssistantWasAborted(ctx);
    parentWorking = !ctx.isIdle() || wasAborted;
    if (activeCount !== undefined || isWaiting()) {
      await reportActivity();
    } else if (!wasAborted) {
      await setStatus("done");
    }
  });

  pi.on("session_shutdown", async () => {
    unsubscribe();
    const shouldClearStatus = sessionActive && (parentWorking || activeCount !== undefined || isWaiting());
    sessionActive = false;
    if (shouldClearStatus) await setStatus("done");
    questionWaits = 0;
    permissionWaits.clear();
    await writes;
  });
}
