"use strict";

const bridge = window.webkit?.messageHandlers?.demo;
const mode = document.querySelector("#mode");
const run = document.querySelector("#run");
const permission = document.querySelector("#permission");
const test = document.querySelector("#test");
const status = document.querySelector("#status");
const result = document.querySelector("#result");
let reading = false;

function show(state) {
  const labels = {
    idle: "可以开始了。",
    running: "正在请求。可切回桌面测试，稍后回到 App 查看。",
    pending: "上一次请求被中断。点击按钮重试。",
    failed: "请求失败。检查网络和站点部署后重试。",
    done: "回复已保存。"
  };
  status.textContent = labels[state.status] ?? "状态未知。";
  result.textContent = state.reply ?? "";
  run.disabled = state.status === "running";
}

async function refresh() {
  if (!bridge || document.hidden || reading) return;
  reading = true;
  try {
    show(await bridge.postMessage({ command: "status" }));
  } catch {
    status.textContent = "读取原生状态失败。";
  } finally {
    reading = false;
  }
}

async function trigger(command) {
  try {
    const message = await bridge.postMessage({ command });
    status.textContent = message.note ?? "";
  } catch {
    status.textContent = "操作失败。请检查系统设置后重试。";
  }
}

mode.textContent = bridge ? "iOS App · Swift 原生请求" : "网页模式 · Safari 或主屏幕网页";
if (bridge) {
  permission.hidden = false;
  test.hidden = false;
  permission.addEventListener("click", () => trigger("permission"));
  test.addEventListener("click", () => trigger("testNotification"));
  document.addEventListener("visibilitychange", refresh);
  window.addEventListener("pageshow", refresh);
  // 只在等待回复时刷新，避免覆盖通知权限操作的反馈。
  setInterval(() => { if (run.disabled) refresh(); }, 900);
  refresh();
} else {
  try {
    const saved = localStorage.getItem("demoReply");
    if (saved !== null) show({ status: "done", reply: saved });
  } catch {
    status.textContent = "此浏览器暂时无法读取本地记录。";
  }
}

run.addEventListener("click", async () => {
  run.disabled = true;
  try {
    if (bridge) {
      show(await bridge.postMessage({ command: "request" }));
    } else {
      status.textContent = "正在请求…";
      const response = await fetch("sample.json", { cache: "no-store" });
      if (!response.ok) throw new Error("HTTP " + response.status);
      const { reply } = await response.json();
      if (typeof reply !== "string") throw new Error("Invalid reply");
      result.textContent = reply;
      localStorage.setItem("demoReply", reply);
      show({ status: "done", reply });
    }
  } catch {
    run.disabled = false;
    status.textContent = "请求或保存失败。请检查网络与存储设置。";
  }
});
