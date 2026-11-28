#!/usr/bin/env node
/* 按 Revenge 1.12.1 的两条加载通道，逐字复刻其包裹模板，验证同一份 index.js 两边都能出插件实例。
 *
 *  旧通道 src/core/vendetta/plugins.ts:
 *      vendetta=>{return <文件>}   →   raw = tpl(vendettaApi)
 *      ret = typeof raw === "function" ? raw() : raw
 *      return ret?.default ?? ret ?? {}
 *
 *  新通道 src/lib/addons/plugins/index.ts:
 *      (bunny,definePlugin)=>{<文件>;return plugin?.default ?? plugin;}
 *      然后 pluginInstance.start?.()、getPluginSettingsComponent() 读 SettingsComponent
 */
const fs = require("fs");
const path = require("path");

const root = path.dirname(__dirname);
const js = fs.readFileSync(path.join(root, "revenge-plugin", "index.js"), "utf8");

const clipboard = { value: null, setString(s) { this.value = s; }, getString() { return this.value; } };
const alerts = [];
const toasts = [];
let dispatched = null;

function makeVendetta() {
	return {
		metro: {
			findByProps(...n) {
				if (n.includes("dispatch")) return { dispatch() { }, subscribe() { }, unsubscribe() { } };
				if (n.includes("setString")) return clipboard;
				return null;
			},
			findByStoreName: () => null,
		},
		patcher: { before(name, obj, cb) { dispatched = cb; return () => { }; }, after: () => () => { } },
		plugin: { id: "test", manifest: {}, storage: {} },
		storage: { useProxy() { } },
		ui: {
			components: { Forms: {} },
			toasts: { showToast(m) { toasts.push(m); } },
			assets: { getAssetIDByName: () => 1 },
			alerts: { showConfirmationAlert(o) { alerts.push(o.title + ": " + String(o.content).split("\n")[0]); } },
		},
		commands: { registerCommand(c) { (this._reg = this._reg || []).push(c.name); } },
	};
}

const results = [];
function check(name, cond, extra) { results.push([name, !!cond, extra || ""]); }

// ---------- 通道 A: 旧 vendetta ----------
delete globalThis.plugin;
const vA = makeVendetta();
global.vendetta = vA;
let instA, errA = null;
try {
	const tpl = `vendetta=>{return ${js}}\n//# sourceURL=legacy-test`;
	const raw = (0, eval)(tpl)(vA);
	const ret = typeof raw === "function" ? raw() : raw;
	instA = ret?.default ?? ret ?? {};
} catch (e) { errA = e; }
check("旧通道: 不抛异常", !errA, errA && errA.message);
check("旧通道: 得到实例", instA && instA !== undefined && Object.keys(instA || {}).length > 0);
check("旧通道: onLoad 是函数", typeof (instA || {}).onLoad === "function");
check("旧通道: settings 是函数", typeof (instA || {}).settings === "function");

// ---------- 通道 B: 新 addon ----------
delete globalThis.plugin;
const vB = makeVendetta();
global.vendetta = vB;
let instB, errB = null;
try {
	const tpl = `(bunny,definePlugin)=>{${js};return plugin?.default ?? plugin;}\n//# sourceURL=addon-test`;
	const f = (0, eval)(tpl);
	instB = f({ object: vB }, (p) => Object.assign(p, { manifest: {} }));
} catch (e) { errB = e; }
check("新通道: 不抛异常", !errB, errB && errB.message);
check("新通道: 得到实例", !!instB && typeof instB === "object");
check("新通道: start 是函数", typeof (instB || {}).start === "function");
check("新通道: SettingsComponent 是函数", typeof (instB || {}).SettingsComponent === "function");

// ---------- 实际跑一次生命周期 ----------
try { (instB || instA).start ? (instB || instA).start() : (instB || instA).onLoad(); } catch (e) { check("生命周期执行", false, e.message); }
check("patcher 挂钩成功", typeof dispatched === "function");
check("自证弹出 (alerts/toast/clipboard 任一)", alerts.length > 0 || toasts.length > 0 || clipboard.value !== null,
	"alerts=" + alerts.length + " toasts=" + toasts.length);

// 命令注册
try {
	const inst = instB || instA;
	const cmds = (vB.commands._reg || vA.commands._reg || []);
	check("注册了 /rdcopy 与 /rdstatus", cmds.includes("rdcopy") && cmds.includes("rdstatus"), cmds.join(","));
} catch (e) { check("命令注册", false, e.message); }

// 清空计时器，避免 node 挂住
setTimeout(() => {
	let bad = 0;
	for (const [n, ok, extra] of results) { console.log((ok ? "PASS " : "FAIL ") + n + (extra ? "  [" + extra + "]" : "")); if (!ok) bad++; }
	console.log(bad === 0 ? "\nALL PASS (两个加载器都能拿到实例)" : "\n" + bad + " FAILED");
	process.exit(bad === 0 ? 0 : 1);
}, 3800);
