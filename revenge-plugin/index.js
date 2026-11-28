(function (g) { g.plugin = (function (d) {
	"use strict";

	/* Regretdances Audio Grabber — Revenge / Vendetta 格式插件（手写 IIFE，无构建步骤）
	 *
	 * 设计要点（吃过一次亏之后的防御式写法）：
	 *  1. 模块作用域不裸取值：所有 vendetta.* 命名空间通过 NS() 惰性解析并记录到 DIAG。
	 *  2. 整段求值包在 try/catch 里，即使炸了也要导出 settings，让用户能看到错误文本。
	 *  3. 导出同时挂三处：返回对象本身、.default、module.exports —— 兼容不同加载器。
	 */

	var BUILD = "1.3";
	var DIAG = [];
	var LOAD_ERR = null;
	var RUNTIME = null;

	function note(k, v) { DIAG.push(k + "=" + v); }

	function NS(path) {
		try {
			var o = RUNTIME;
			var parts = path.split(".");
			for (var i = 0; i < parts.length; i++) {
				if (!o) return null;
				o = o[parts[i]];
			}
			return o || null;
		} catch (e) {
			return null;
		}
	}

	// ---------- 目标 id ----------
	var EXPECTED = /*__EXPECTED__*/["79636498763033", "142376088", "33810432", "95494654380540", "27808972", "126777602103697", "117657568082538", "14650035566", "84459314761999", "9043837491", "89410081855333", "93601734791805", "35930009", "135742342272582", "80856484973501", "101519875665850", "85842714880982", "103111155660132", "87906445221982", "16220649259", "101564087773440", "95691619663510", "84468031218294", "113688891243561", "75533012901736", "129180247484814", "1839638511", "74543940336879", "110131627209114", "130438731006903", "79179589148050", "117107818931897", "138220186264101", "78047651727332", "127599354880361", "70985336469636", "78923612874488", "131529772784697", "121743117629876", "115860861287711", "136721643609083", "75885924747466", "103390015333963", "116082459979915", "113139500981574", "130760745901866", "129560588987180", "84151910995430", "86499090248187", "125580366363585", "114723189102042", "103798077496723", "97233110569560", "84592647980179", "83899528940747", "79255971083041", "97903697463258", "86752521165521", "134112495908412", "107736077206715", "114547736303138", "131862564338481", "127410460406981", "84971444320582", "135813814880600", "90078960607588", "117044997979824", "129252287509370", "136068824929124", "93790263483000", "88193165824540", "138970501184355", "90877744248586", "88392427071164", "97005991999908", "5467328751", "121993392708848", "103876343902233", "83701834407317", "93953249207862", "106478279229079", "90157711683944", "125650457462535", "81190249858870", "118491709497633", "103181941224357", "85571021943763", "130108779375833", "139960445089714", "122395338217463", "114628631127641", "112513163352332", "133379212600124", "123302664878752", "74765594893283", "122383548884964", "96372768786425", "86305192513844", "111342859423507", "75824755144287", "99205400596459", "19001454235", "89784623521303", "122948388966512", "74021694276783", "109779024271919", "121095749550604", "138568595654769", "72883134984661", "109387379591484", "100304585599072", "120354576944522", "74315771260238", "74281970816352", "91484192397439", "129705916367237", "91058375187161", "83172779015362", "87254373135315", "116453164879404", "86211640179820", "97548180076831", "107984797247293", "94217588729037", "73057939193441", "112906835215761", "109776312685989", "130200651046937", "121906945717192", "74434252807612", "132908681692511", "120813555893672", "131511740327887"];
	var EXPECTED_SET = {};
	for (var _i = 0; _i < EXPECTED.length; _i++) EXPECTED_SET[EXPECTED[_i]] = true;

	// ---------- 存储 ----------
	var S = null;
	var STORAGE_OK = false;
	function initStorage() {
		if (S) return S;
		var pg = NS("plugin");
		if (pg && pg.storage) { S = pg.storage; STORAGE_OK = true; }
		else { S = {}; STORAGE_OK = false; }
		if (!S.captured || typeof S.captured !== "object") S.captured = {};
		if (!S.failed || typeof S.failed !== "object") S.failed = {};
		if (!S.at || typeof S.at !== "object") S.at = {};
		return S;
	}

	function ui() {
		var common = NS("metro.common");
		var RN = (common && common.ReactNative) || NS("reactnative") || null;
		return { common: common, React: (common && common.React) || null, RN: RN };
	}

	function toast(msg) {
		try {
			var t = NS("ui.toasts");
			var a = NS("ui.assets");
			if (!t || !t.showToast) return;
			var icon = null;
			try { icon = a && a.getAssetIDByName ? a.getAssetIDByName("ic_download_24px") : null; } catch (e) { }
			if (icon) t.showToast(msg, icon); else t.showToast(msg);
		} catch (e) { }
	}

	// ---------- 自证：让插件在无 logs 的客户端里"喊"出来 ----------
	var PROOFED = {};
	function diagText(tag) {
		var lines = ["build=" + BUILD, "stage=" + tag];
		for (var i = 0; i < DIAG.length; i++) lines.push(DIAG[i]);
		if (LOAD_ERR) lines.push("ERR=" + LOAD_ERR);
		return lines.join("\n");
	}

	function proofOfLife(tag) {
		if (PROOFED[tag]) return;
		PROOFED[tag] = true;
		var text = diagText(tag);
		// 1) Revenge 的 alerts API
		try {
			var alerts = NS("ui.alerts");
			if (alerts && typeof alerts.showConfirmationAlert === "function") {
				alerts.showConfirmationAlert({
					title: "Regretdances 自证",
					content: text,
					confirmText: "好",
					onConfirm: function () { }
				});
				return;
			}
		} catch (e) { }
		// 2) React Native 的 Alert
		try {
			var u = ui();
			if (u.RN && u.RN.Alert && u.RN.Alert.alert) {
				u.RN.Alert.alert("Regretdances 自证", text);
				return;
			}
		} catch (e) { }
		// 3) 兜底：塞进剪贴板，用户直接粘贴发给作者
		try {
			var common = NS("metro.common");
			var C = (common && common.Clipboard) || null;
			if (C && C.setString) { C.setString(text); return; }
		} catch (e) { }
	}

	function copyText(text, okMsg) {
		try {
			var common = NS("metro.common");
			var C = (common && common.Clipboard) || null;
			if (!C) {
				var metro = NS("metro");
				if (metro && metro.findByProps) {
					C = metro.findByProps("setString", "getString") || metro.findByProps("setString");
				}
			}
			if (!C || typeof C.setString !== "function") { note("clipboard", "unavailable"); toast("剪贴板模块不可用"); return false; }
			C.setString(text);
			toast(okMsg);
			return true;
		} catch (e) {
			note("clipboard.err", String(e).slice(0, 120));
			toast("复制失败");
			return false;
		}
	}

	// ---------- 解析 ----------
	function norm(s) {
		return String(s == null ? "" : s)
			.replace(/\\u[0-9a-fA-F]{4}/g, " ")
			.replace(/[^A-Za-z0-9]+/g, " ")
			.trim();
	}

	function parseAudioId(msg) {
		try {
			if (!msg) return null;
			var parts = [];
			var embeds = msg.embeds || [];
			for (var i = 0; i < embeds.length; i++) {
				var e = embeds[i] || {};
				parts.push(e.title, e.description);
				var fs = e.fields || [];
				for (var j = 0; j < fs.length; j++) {
					var f = fs[j] || {};
					parts.push(f.name, f.value, String(f.name == null ? "" : f.name) + " " + String(f.value == null ? "" : f.value));
				}
			}
			for (var k = 0; k < parts.length; k++) {
				var t = norm(parts[k]);
				if (!t) continue;
				var m = t.match(/audio\s*id\s*(\d{6,25})/i);
				if (m) return m[1];
			}
		} catch (e) { }
		return null;
	}

	function pickUrl(msg) {
		try {
			var list = (msg && msg.attachments) || [];
			for (var i = 0; i < list.length; i++) {
				var a = list[i] || {};
				var name = String(a.filename || a.name || "").toLowerCase();
				if (!name || /\.(mp3|ogg|wav|m4a|flac|aac|opus|mp4|webm)$/.test(name)) {
					return a.url || a.proxy_url || null;
				}
			}
			return list.length ? (list[0].url || list[0].proxy_url || null) : null;
		} catch (e) { return null; }
	}

	function capture(msg) {
		try {
			var st = initStorage();
			var id = parseAudioId(msg);
			if (!id || !EXPECTED_SET[id]) return false;
			var url = pickUrl(msg);
			if (!url) { if (!st.failed[id]) st.failed[id] = true; return false; }
			var changed = st.captured[id] !== url;
			st.captured[id] = url;
			st.at[id] = Date.now();
			if (st.failed[id]) delete st.failed[id];
			return changed;
		} catch (e) { return false; }
	}

	function scanChannel() {
		try {
			var metro = NS("metro");
			if (!metro) return 0;
			var MessageStore = metro.findByStoreName ? metro.findByStoreName("MessageStore") : null;
			var Sel = metro.findByStoreName ? metro.findByStoreName("SelectedChannelStore") : null;
			var cid = Sel && Sel.getChannelId ? Sel.getChannelId() : null;
			if (!MessageStore || !cid) { note("scan", "no store/channel"); return 0; }
			var msgs = MessageStore.getMessages(cid);
			var arr = msgs && (msgs.toArray ? msgs.toArray() : (Array.isArray(msgs) ? msgs : Object.keys(msgs).map(function (k) { return msgs[k]; })));
			var n = 0;
			(arr || []).forEach(function (m) { if (capture(m)) n++; });
			return n;
		} catch (e) {
			note("scan.err", String(e).slice(0, 120));
			return 0;
		}
	}

	function stats() {
		var st = initStorage();
		var done = 0, missing = [], failed = [], oldest = null;
		for (var i = 0; i < EXPECTED.length; i++) {
			var id = EXPECTED[i];
			if (st.captured[id]) {
				done++;
				if (oldest === null || (st.at[id] || 0) < oldest) oldest = st.at[id] || 0;
			} else {
				missing.push(id);
				if (st.failed[id]) failed.push(id);
			}
		}
		return { done: done, missing: missing, failed: failed, oldest: oldest };
	}

	function buildText() {
		var st = initStorage();
		var out = [];
		for (var i = 0; i < EXPECTED.length; i++) {
			var id = EXPECTED[i];
			if (st.captured[id]) out.push(id + " " + st.captured[id]);
		}
		Object.keys(st.captured).forEach(function (id) {
			if (!EXPECTED_SET[id]) out.push(id + " " + st.captured[id]);
		});
		return out.join("\n");
	}

	function ageText(ts) {
		if (!ts) return "-";
		var mins = Math.floor((Date.now() - ts) / 60000);
		if (mins < 1) return "刚刚";
		if (mins < 60) return mins + " 分钟前";
		return Math.floor(mins / 60) + " 小时 " + (mins % 60) + " 分前";
	}

	// ---------- 界面 ----------
	var STY = {
		wrap: { paddingHorizontal: 16, paddingVertical: 12 },
		h1: { color: "#FFFFFF", fontSize: 18, fontWeight: "700", marginBottom: 4 },
		sub: { color: "#B9BBBE", fontSize: 13, marginBottom: 8, lineHeight: 18 },
		big: { color: "#FFFFFF", fontSize: 26, fontWeight: "800", marginVertical: 4 },
		btn: { backgroundColor: "#5865F2", paddingVertical: 12, borderRadius: 8, marginTop: 8, alignItems: "center" },
		btnAlt: { backgroundColor: "#4E5058", paddingVertical: 12, borderRadius: 8, marginTop: 8, alignItems: "center" },
		btnDanger: { backgroundColor: "#A12828", paddingVertical: 10, borderRadius: 8, marginTop: 8, alignItems: "center" },
		btnTxt: { color: "#FFFFFF", fontWeight: "700", fontSize: 15 },
		mono: { color: "#8E9297", fontSize: 11, marginTop: 3, fontFamily: "monospace" },
		warn: { color: "#F0B232", fontSize: 12, marginTop: 6, lineHeight: 16 },
		divider: { height: 1, backgroundColor: "#3F4147", marginVertical: 12 }
	};

	function Settings() {
		var u = ui();
		var React = u.React, RN = u.RN;
		if (!React || !RN || !RN.View) {
			// 连 UI 都拿不到时，至少不要抛异常
			return null;
		}
		try {
			var sa = NS("storage");
			if (sa && typeof sa.useProxy === "function") sa.useProxy(initStorage());
		} catch (e) { }

		var st = stats();
		var rows = Object.keys(initStorage().captured).length;
		var E = React.createElement;

		function Btn(p) {
			return E(RN.TouchableOpacity, { style: p.danger ? STY.btnDanger : (p.alt ? STY.btnAlt : STY.btn), onPress: p.onPress },
				E(RN.Text, { style: STY.btnTxt }, p.label));
		}

		var children = [
			E(RN.Text, { key: "t", style: STY.h1 }, "Regretdances 音频抓取"),
			E(RN.Text, { key: "d", style: STY.sub }, "监听 Sound Downloader 的回复，汇总 CDN 链接。复制后整段贴给脚本作者。"),
			E(RN.Text, { key: "n", style: STY.big }, st.done + " / " + EXPECTED.length),
			E(RN.Text, { key: "s", style: STY.sub },
				"已捕获 " + st.done + " 条" +
				(st.failed.length ? "，机器人返回失败 " + st.failed.length + " 条" : "") +
				"，最早一条 " + ageText(st.oldest)),
			E(RN.View, { key: "v1", style: STY.divider }),
			E(Btn, {
				key: "b1", label: "复制全部（" + rows + " 行）", onPress: function () {
					var txt = buildText();
					if (!txt) { toast("还没有捕获到任何链接"); return; }
					copyText(txt, "已复制 " + txt.split("\n").length + " 行");
				}
			}),
			E(Btn, {
				key: "b2", alt: true, label: "扫描当前频道历史", onPress: function () {
					var n = scanChannel();
					toast(n > 0 ? ("本频道新捕获 " + n + " 条") : "本频道没有新内容");
				}
			}),
			st.missing.length ? E(Btn, {
				key: "b3", alt: true, label: "复制缺失的 id（" + st.missing.length + "）", onPress: function () {
					copyText(st.missing.join(" "), "已复制缺失 id");
				}
			}) : null,
			E(RN.View, { key: "v2", style: STY.divider }),
			E(Btn, {
				key: "b4", danger: true, label: "清空已捕获", onPress: function () {
					var s2 = initStorage();
					s2.captured = {}; s2.at = {}; s2.failed = {};
					toast("已清空");
				}
			}),
			E(RN.Text, { key: "h", style: STY.warn }, "CDN 链接带过期签名（约 24 小时），抓完尽快发出去。"),
			E(RN.View, { key: "v3", style: STY.divider }),
			E(RN.Text, { key: "dt", style: STY.sub }, "诊断")
		];

		if (LOAD_ERR) {
			children.push(E(RN.Text, { key: "le", style: STY.warn }, "模块级错误：" + LOAD_ERR));
		}
		if (!STORAGE_OK) {
			children.push(E(RN.Text, { key: "nsp", style: STY.warn }, "storage 不可用：捕获的链接不会持久化（重启丢失）"));
		}
		for (var i = 0; i < DIAG.length; i++) {
			children.push(E(RN.Text, { key: "dg" + i, style: STY.mono }, DIAG[i]));
		}
		children.push(E(RN.Text, { key: "dgv", style: STY.mono }, "build=" + BUILD + " capture=" + CAPTURED_COUNT + " unpatched=" + unpatchCount()));

		return E(RN.ScrollView, { style: { flex: 1 } }, E(RN.View, { style: STY.wrap }, children));
	}

	// ---------- 生命周期 ----------
	var unpatch = [];
	function unpatchCount() { return unpatch.length; }
	var CAPTURED_COUNT = 0;

	function resolveRuntime() {
		try {
			RUNTIME = (typeof vendetta !== "undefined" && vendetta) ? vendetta : null;
		} catch (e) {
			RUNTIME = null;
			LOAD_ERR = "vendetta 全局不存在: " + String(e).slice(0, 100);
		}
		if (!RUNTIME) note("vendetta", "MISSING");
		else {
			["metro", "metro.common", "patcher", "plugin", "storage", "ui.components", "ui.toasts", "ui.assets", "commands"].forEach(function (p) {
				note(p, NS(p) ? "ok" : "MISSING");
			});
		}
		try { initStorage(); note("storage.persist", STORAGE_OK ? "yes" : "fallback-memory"); } catch (e) { }
	}

	function safeLoad() {
		try {
			if (!RUNTIME) resolveRuntime();
			note("stage", "onLoad-enter");
			var metro = NS("metro");
			var patcher = NS("patcher");
			var common = NS("metro.common");
			var dispatcher = (common && common.FluxDispatcher) || (metro && metro.findByProps ? metro.findByProps("dispatch", "subscribe", "unsubscribe") : null);
			if (dispatcher && patcher && patcher.before) {
				unpatch.push(patcher.before("dispatch", dispatcher, function (args) {
					try {
						var e = args && args[0];
						if (!e) return;
						if (e.type !== "MESSAGE_CREATE" && e.type !== "MESSAGE_UPDATE") return;
						if (capture(e.message)) CAPTURED_COUNT++;
					} catch (err) { }
				}));
				note("dispatcher", "hooked");
			} else {
				note("dispatcher", "NOT HOOKED (no dispatcher/patcher)");
			}
			try { setTimeout(function () { scanChannel(); }, 900); } catch (e) { }
			registerCommands();
			proofOfLife("onLoad");
			// 自证：加载成功必弹一次（用于判断"没加载"还是"扳手检测不到"）
			try { setTimeout(function () { toast("Regretdances 音频抓取已加载 ✓"); }, 1200); } catch (e) { }
		} catch (e) {
			LOAD_ERR = "onLoad: " + String(e).slice(0, 150);
			note("onLoad.err", String(e).slice(0, 120));
		}
	}

	function registerCommands() {
		try {
			var api = NS("commands");
			if (!api || !api.registerCommand) { note("commands", "MISSING"); return; }
			api.registerCommand({
				name: "rdcopy",
				description: "Regretdances: 复制已捕获的音频链接",
				options: [],
				execute: function () {
					var txt = buildText();
					if (!txt) { toast("还没有捕获到任何链接"); return; }
					copyText(txt, "已复制 " + txt.split("\n").length + " 行");
				}
			});
			api.registerCommand({
				name: "rdstatus",
				description: "Regretdances: 抓取进度",
				options: [],
				execute: function () {
					var st = stats();
					toast("已捕获 " + st.done + "/" + EXPECTED.length + " · 监听" + (unpatch.length ? "已挂" : "未挂"));
				}
			});
			note("commands", "registered");
		} catch (e) {
			note("commands.err", String(e).slice(0, 100));
		}
	}

	function safeUnload() {
		while (unpatch.length) {
			try { unpatch.pop()(); } catch (e) { }
		}
	}

	// ---------- 导出（三个通道都挂） ----------
	try { resolveRuntime(); } catch (e) { LOAD_ERR = "init: " + String(e).slice(0, 150); }

	// 双通道兼容：旧 vendetta 通道(onLoad/onUnload/settings) + 新 addon 通道(start/stop/SettingsComponent)
	var API = {
		onLoad: safeLoad, onUnload: safeUnload, onunload: safeUnload,
		start: safeLoad, stop: safeUnload,
		settings: Settings, SettingsComponent: Settings
	};
	d.onLoad = API.onLoad;
	d.onUnload = API.onUnload;
	d.onunload = API.onUnload;
	d.start = API.start;
	d.stop = API.stop;
	d.settings = API.settings;
	d.SettingsComponent = API.SettingsComponent;
	d.default = API;
	try { Object.defineProperty(d, "__esModule", { value: true }); } catch (e) { }
	try { if (typeof module !== "undefined" && module) module.exports = d; } catch (e) { }
	try { if (typeof exports !== "undefined" && exports && exports !== d) { exports.default = API; exports.settings = Settings; exports.onLoad = safeLoad; exports.onUnload = safeUnload; } } catch (e) { }
	// 模块求值成功就在 3 秒后自证（若加载器没调 onLoad 也能看到 —— 会显示 stage=eval）
	try { setTimeout(function () { proofOfLife("eval"); }, 3000); } catch (e) { }
	return d;
})({});
	return g.plugin; })(typeof globalThis !== "undefined" ? globalThis : this);
