#!/usr/bin/env node
/* 离线验证 revenge-plugin/index.js：mock vendetta 命名空间 -> 灌入假消息 -> 点按钮看复制内容 */
const fs = require("fs");
const path = require("path");

const root = path.dirname(__dirname);

// ---- mock 运行时 ----
const clipboard = { value: null, setString(s) { this.value = s; }, getString() { return this.value; } };
const toastsLog = [];
let dispatchHandler = null;

const fakeStore = { messages: {} };
const MessageStore = {
  getMessages(cid) { return fakeStore.messages[cid] || { toArray: () => [] }; },
};
const SelectedChannelStore = { getChannelId: () => "chan-1" };

global.vendetta = {
  metro: {
    findByProps(...names) {
      if (names.includes("dispatch")) return { dispatch() { }, subscribe() { }, unsubscribe() { } };
      if (names.includes("setString")) return clipboard;
      return null;
    },
    findByStoreName(name) {
      if (name === "MessageStore") return MessageStore;
      if (name === "SelectedChannelStore") return SelectedChannelStore;
      return null;
    },
  },
  "metro.metro": null,
  patcher: {
    before(name, obj, cb) { dispatchHandler = cb; return () => { dispatchHandler = null; }; },
    after() { return () => { }; },
  },
  plugin: { storage: {} },
  storage: { useProxy() { } },
  ui: {
    components: { Forms: {} },
    toasts: { showToast(m) { toastsLog.push(m); } },
    assets: { getAssetIDByName: () => 1 },
  },
  commands: { registerCommand() { } },
};
global.vendetta.metro.common = {
  React: {
    Fragment: "Fragment",
    createElement(type, props, ...children) {
      return { type, props: props || {}, children: children.flat().filter((c) => c != null) };
    },
  },
  ReactNative: { View: "View", Text: "Text", ScrollView: "ScrollView", TouchableOpacity: "TouchableOpacity" },
  Clipboard: clipboard,
};

// ---- 载入插件 ----
const code = fs.readFileSync(path.join(root, "revenge-plugin", "index.js"), "utf8");
const exportsObj = eval(code);
const plugin = exportsObj.default;

if (typeof plugin.onLoad !== "function") throw new Error("onLoad missing");
if (typeof plugin.settings !== "function") throw new Error("settings missing");

plugin.onLoad();
if (!dispatchHandler) throw new Error("dispatcher not patched");

// ---- 假消息 ----
function msg({ id, name = "Inst.mp3", url, extraField }) {
  const fields = [];
  if (id) fields.push({ name: "Audio ID", value: String(id) });
  if (name) fields.push({ name: "Audio Name", value: name });
  if (extraField) fields.push(extraField);
  return {
    id: "msg-" + (id || "x"),
    author: { bot: true, username: "Sound Downloader" },
    embeds: [{ title: "⏳ Audio Download Ready", fields }],
    attachments: url ? [{ filename: name || "audio.mp3", url }] : [],
  };
}

const ids = fs.readFileSync(path.join(root, "audio", "ids.txt"), "utf8").split(/\s+/).filter(Boolean);
if (!code.includes(ids[0])) throw new Error("ids 未注入到 index.js");
console.log("expected ids:", ids.length);

const first = ids[0], second = ids[1], third = ids[2];
const cases = [
  ["正常格式", msg({ id: first, url: "https://cdn.discordapp.com/attachments/1/2/Inst.mp3?ex=abc" })],
  ["粗体 Audio ID", { embeds: [{ description: "**Audio ID:** " + second }], attachments: [{ filename: "x.mp3", url: "https://cdn/X.mp3" }] }],
  ["两个附件取音频", { embeds: [{ fields: [{ name: "Audio ID:", value: third }] }], attachments: [{ filename: "a.png", url: "https://cdn/a.png" }, { filename: "b.ogg", url: "https://cdn/b.ogg" }] }],
  ["非目标 id 忽略", msg({ id: "999999999999", url: "https://cdn/zzz.mp3" })],
  ["有 id 无附件 (失败)", msg({ id: ids[3], url: null })],
];

let captured = 0;
for (const [label, m] of cases) {
  const before = plugin.settings && null;
  dispatchHandler([{ type: "MESSAGE_CREATE", message: m }]);
  console.log("  dispatched:", label);
}

// ---- 渲染 settings 并点按钮 ----
function walk(node, fn) {
  if (!node || typeof node !== "object") return;
  fn(node);
  (node.children || []).forEach((c) => walk(c, fn));
}
// 展开函数组件（mock React 不渲染，手动调用）
function expand(node) {
  if (node == null) return null;
  if (typeof node === "string") return node;
  if (typeof node.type === "function") return expand(node.type(node.props));
  return Object.assign({}, node, { children: (node.children || []).map(expand).filter(Boolean) });
}
const tree = expand(plugin.settings());
const buttons = [];
walk(tree, (n) => { if (n.type === "TouchableOpacity") buttons.push(n); });
console.log("buttons:", buttons.map((b) => b.children[0].children[0]));

clipboard.value = null;
buttons[0].props.onPress();
const text = clipboard.value || "";
const lines = text.split("\n").filter(Boolean);
console.log("\n--- 复制内容 (" + lines.length + " 行) ---");
console.log(text.slice(0, 300));

// ---- 断言 ----
const ok = [];
ok.push(["捕获 3 条（非目标 id 被忽略）", lines.length === 3]);
ok.push(["行格式 id+空格+url", lines.every((l) => /^\d{6,25} https:\/\//.test(l))]);
ok.push(["失败 id 没进列表", !lines.some((l) => l.startsWith(ids[3] + " "))]);
ok.push(["两个附件优先取音频", text.includes("https://cdn/b.ogg")]);
ok.push(["粗体格式解析成功", text.includes(second + " https://cdn/X.mp3")]);

// 缺失 id 按钮
clipboard.value = null;
const missingBtn = buttons.find((b) => String(b.children[0].children[0]).startsWith("复制缺失"));
missingBtn.props.onPress();
const missing = clipboard.value.trim().split(" ").filter(Boolean);
ok.push(["缺失列表 = 133-3", missing.length === ids.length - 3]);

// 清空按钮
const clearBtn = buttons.find((b) => String(b.children[0].children[0]).includes("清空"));
clearBtn.props.onPress();
clipboard.value = null;
buttons[0].props.onPress();
ok.push(["清空后复制为空提示", clipboard.value === null || clipboard.value === ""]);

let bad = 0;
for (const [name, pass] of ok) { console.log((pass ? "PASS " : "FAIL ") + name); if (!pass) bad++; }
console.log(bad === 0 ? "\nALL PASS" : "\n" + bad + " FAILED");
process.exit(bad === 0 ? 0 : 1);
