/* Regretdances Audio Grabber — Revenge / Vendetta 格式插件（无构建步骤，直接手写 IIFE）
 *
 * 作用：监听 Sound Downloader 机器人回复，从 embed 里取 "Audio ID"，从附件里取 CDN 链接，
 *       把 133 个目标 id 的链接汇总成一份 "id url" 文本，一键复制。
 *
 * 依赖注入方式与官方打包产物一致：vendetta.* 全局命名空间，返回 exports 对象。
 */
(function (d, metro, common, patcher, components, toasts, assets, plugin, storageApi, commands) {
	"use strict";

	var React = common.React;
	var RN = common.ReactNative;
	var Forms = (components && components.Forms) || {};
	var View = RN.View, Text = RN.Text, ScrollView = RN.ScrollView, TouchableOpacity = RN.TouchableOpacity;

	// ===== 目标音频 id（构建时注入，来自 audio/ids.txt） =====
	var EXPECTED = /*__EXPECTED__*/["79636498763033", "142376088", "33810432", "95494654380540", "27808972", "126777602103697", "117657568082538", "14650035566", "84459314761999", "9043837491", "89410081855333", "93601734791805", "35930009", "135742342272582", "80856484973501", "101519875665850", "85842714880982", "103111155660132", "87906445221982", "16220649259", "101564087773440", "95691619663510", "84468031218294", "113688891243561", "75533012901736", "129180247484814", "1839638511", "74543940336879", "110131627209114", "130438731006903", "79179589148050", "117107818931897", "138220186264101", "78047651727332", "127599354880361", "70985336469636", "78923612874488", "131529772784697", "121743117629876", "115860861287711", "136721643609083", "75885924747466", "103390015333963", "116082459979915", "113139500981574", "130760745901866", "129560588987180", "84151910995430", "86499090248187", "125580366363585", "114723189102042", "103798077496723", "97233110569560", "84592647980179", "83899528940747", "79255971083041", "97903697463258", "86752521165521", "134112495908412", "107736077206715", "114547736303138", "131862564338481", "127410460406981", "84971444320582", "135813814880600", "90078960607588", "117044997979824", "129252287509370", "136068824929124", "93790263483000", "88193165824540", "138970501184355", "90877744248586", "88392427071164", "97005991999908", "5467328751", "121993392708848", "103876343902233", "83701834407317", "93953249207862", "106478279229079", "90157711683944", "125650457462535", "81190249858870", "118491709497633", "103181941224357", "85571021943763", "130108779375833", "139960445089714", "122395338217463", "114628631127641", "112513163352332", "133379212600124", "123302664878752", "74765594893283", "122383548884964", "96372768786425", "86305192513844", "111342859423507", "75824755144287", "99205400596459", "19001454235", "89784623521303", "122948388966512", "74021694276783", "109779024271919", "121095749550604", "138568595654769", "72883134984661", "109387379591484", "100304585599072", "120354576944522", "74315771260238", "74281970816352", "91484192397439", "129705916367237", "91058375187161", "83172779015362", "87254373135315", "116453164879404", "86211640179820", "97548180076831", "107984797247293", "94217588729037", "73057939193441", "112906835215761", "109776312685989", "130200651046937", "121906945717192", "74434252807612", "132908681692511", "120813555893672", "131511740327887"];
	var EXPECTED_SET = {};
	for (var i = 0; i < EXPECTED.length; i++) EXPECTED_SET[EXPECTED[i]] = true;

	// ===== 持久化存储 =====
	var S = plugin.storage;
	if (!S.captured || typeof S.captured !== "object") S.captured = {};
	if (!S.failed || typeof S.failed !== "object") S.failed = {};
	if (!S.at || typeof S.at !== "object") S.at = {};

	var Clipboard = common.Clipboard || metro.findByProps("setString", "getString") ||
		metro.findByProps("setString", "getString", "clear");

	function assetId(name) {
		try { return assets.getAssetIDByName(name); } catch (e) { return null; }
	}

	function toast(msg) {
		var icon = assetId("ic_download_24px") || assetId("ic_edit_24px");
		try {
			if (icon) toasts.showToast(msg, icon);
			else toasts.showToast(msg);
		} catch (e) { /* 忽略 UI 异常 */ }
	}

	function copyText(text, okMsg) {
		if (!Clipboard || typeof Clipboard.setString !== "function") { toast("剪贴板模块不可用"); return false; }
		try {
			Clipboard.setString(text);
			toast(okMsg);
			return true;
		} catch (e) {
			toast("复制失败: " + e);
			return false;
		}
	}

	// ===== 解析 =====
	function norm(s) {
		return String(s == null ? "" : s)
			.replace(/\\u[0-9a-fA-F]{4}/g, " ")
			.replace(/[^A-Za-z0-9]+/g, " ")
			.trim();
	}

	function parseAudioId(msg) {
		if (!msg) return null;
		var parts = [];
		var embeds = msg.embeds || [];
		for (var i = 0; i < embeds.length; i++) {
			var e = embeds[i] || {};
			parts.push(e.title, e.description);
			var fs = e.fields || [];
			for (var j = 0; j < fs.length; j++) {
				var f = fs[j] || {};
				// "Audio ID" 是字段名、id 在字段值里，所以三种拼法都要试
				parts.push(f.name, f.value, String(f.name == null ? "" : f.name) + " " + String(f.value == null ? "" : f.value));
			}
		}
		// 常见格式： "**Audio ID:** 15639606549"
		for (var k = 0; k < parts.length; k++) {
			var t = norm(parts[k]);
			if (!t) continue;
			var m = t.match(/audio\s*id\s*(\d{6,25})/i);
			if (m) return m[1];
		}
		return null;
	}

	function pickUrl(msg) {
		var list = (msg && msg.attachments) || [];
		for (var i = 0; i < list.length; i++) {
			var a = list[i] || {};
			var name = String(a.filename || a.name || "").toLowerCase();
			if (!name || /\.(mp3|ogg|wav|m4a|flac|aac|opus|mp4|webm)$/.test(name)) {
				return a.url || a.proxy_url || null;
			}
		}
		return list.length ? (list[0].url || list[0].proxy_url || null) : null;
	}

	// ===== 采集 =====
	function capture(msg) {
		if (!msg) return false;
		var id = parseAudioId(msg);
		if (!id || !EXPECTED_SET[id]) return false;
		var url = pickUrl(msg);
		if (!url) {
			if (!S.failed[id]) S.failed[id] = true;
			return false;
		}
		var changed = S.captured[id] !== url;
		S.captured[id] = url;
		S.at[id] = Date.now();
		if (S.failed[id]) delete S.failed[id];
		return changed;
	}

	function scanChannel() {
		try {
			var MessageStore = metro.findByStoreName("MessageStore");
			var SelectedChannelStore = metro.findByStoreName("SelectedChannelStore");
			var cid = SelectedChannelStore && SelectedChannelStore.getChannelId();
			if (!MessageStore || !cid) return 0;
			var msgs = MessageStore.getMessages(cid);
			var arr = msgs && (msgs.toArray ? msgs.toArray() : (Array.isArray(msgs) ? msgs : Object.keys(msgs).map(function (k) { return msgs[k]; })));
			var n = 0;
			(arr || []).forEach(function (m) { if (capture(m)) n++; });
			return n;
		} catch (e) {
			return 0;
		}
	}

	function stats() {
		var done = 0, missing = [], failed = [];
		for (var i = 0; i < EXPECTED.length; i++) {
			var id = EXPECTED[i];
			if (S.captured[id]) done++;
			else {
				missing.push(id);
				if (S.failed[id]) failed.push(id);
			}
		}
		var oldest = null;
		Object.keys(S.at).forEach(function (id) {
			if (S.captured[id] && (oldest === null || S.at[id] < oldest)) oldest = S.at[id];
		});
		return { done: done, missing: missing, failed: failed, oldest: oldest };
	}

	function buildText() {
		var out = [];
		for (var i = 0; i < EXPECTED.length; i++) {
			var id = EXPECTED[i];
			if (S.captured[id]) out.push(id + " " + S.captured[id]);
		}
		// 兜底：非预期但已捕获的也带上（理论上不会出现）
		Object.keys(S.captured).forEach(function (id) {
			if (!EXPECTED_SET[id]) out.push(id + " " + S.captured[id]);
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

	// ===== 设置界面 =====
	var st = {
		wrap: { paddingHorizontal: 16, paddingVertical: 12 },
		h1: { color: "#FFFFFF", fontSize: 18, fontWeight: "700", marginBottom: 4 },
		sub: { color: "#B9BBBE", fontSize: 13, marginBottom: 8, lineHeight: 18 },
		big: { color: "#FFFFFF", fontSize: 26, fontWeight: "800", marginVertical: 4 },
		btn: { backgroundColor: "#5865F2", paddingVertical: 12, borderRadius: 8, marginTop: 8, alignItems: "center" },
		btnAlt: { backgroundColor: "#4E5058", paddingVertical: 12, borderRadius: 8, marginTop: 8, alignItems: "center" },
		btnDanger: { backgroundColor: "#A12828", paddingVertical: 10, borderRadius: 8, marginTop: 8, alignItems: "center" },
		btnTxt: { color: "#FFFFFF", fontWeight: "700", fontSize: 15 },
		mono: { color: "#00A8FC", fontSize: 12, marginTop: 6 },
		divider: { height: 1, backgroundColor: "#3F4147", marginVertical: 12 }
	};

	function Btn(props) {
		return React.createElement(
			TouchableOpacity,
			{ style: props.danger ? st.btnDanger : (props.alt ? st.btnAlt : st.btn), onPress: props.onPress },
			React.createElement(Text, { style: st.btnTxt }, props.label)
		);
	}

	function Settings() {
		if (storageApi && typeof storageApi.useProxy === "function") {
			try { storageApi.useProxy(plugin.storage); } catch (e) { }
		}
		var s = stats();
		var rows = Object.keys(S.captured).length;
		return React.createElement(
			ScrollView,
			{ style: { flex: 1 } },
			React.createElement(
				View,
				{ style: st.wrap },
				React.createElement(Text, { style: st.h1 }, "Regretdances 音频抓取"),
				React.createElement(Text, { style: st.sub },
					"监听 Sound Downloader 的回复，汇总 CDN 链接。复制后整段贴给脚本作者即可。"),
				React.createElement(Text, { style: st.big }, s.done + " / " + EXPECTED.length),
				React.createElement(Text, { style: st.sub },
					"已捕获 " + s.done + " 条" +
					(s.failed.length ? "，" + s.failed.length + " 条机器人返回失败" : "") +
					"，最早一条 " + ageText(s.oldest)),
				React.createElement(View, { style: st.divider }),
				React.createElement(Btn, {
					label: "复制全部（" + rows + " 行）",
					onPress: function () {
						var txt = buildText();
						if (!txt) { toast("还没有捕获到任何链接"); return; }
						copyText(txt, "已复制 " + txt.split("\n").length + " 行");
					}
				}),
				React.createElement(Btn, {
					alt: true,
					label: "扫描当前频道历史",
					onPress: function () {
						var n = scanChannel();
						toast(n > 0 ? ("本频道新捕获 " + n + " 条") : "本频道没有新内容");
					}
				}),
				s.missing.length
					? React.createElement(Btn, {
						alt: true,
						label: "复制缺失的 id（" + s.missing.length + "）",
						onPress: function () { copyText(s.missing.join(" "), "已复制缺失 id"); }
					})
					: null,
				React.createElement(View, { style: st.divider }),
				React.createElement(Btn, {
					danger: true,
					label: "清空已捕获",
					onPress: function () {
						S.captured = {};
						S.at = {};
						S.failed = {};
						toast("已清空");
					}
				}),
				React.createElement(Text, { style: st.mono },
					"提示：Discord 的 CDN 链接带过期签名（约 24 小时），抓完尽快发出去。")
			)
		);
	}

	// ===== 生命周期 =====
	var unpatches = [];

	function onLoad() {
		var dispatcher = common.FluxDispatcher || metro.findByProps("dispatch", "subscribe", "unsubscribe");
		if (dispatcher) {
			unpatches.push(patcher.before("dispatch", dispatcher, function (args) {
				try {
					var e = args && args[0];
					if (!e) return;
					if (e.type !== "MESSAGE_CREATE" && e.type !== "MESSAGE_UPDATE") return;
					capture(e.message);
				} catch (err) { /* 静默 */ }
			}));
		}
		// 顺手把当前频道已有消息扫一遍（插件加载前就发过的也能收到）
		setTimeout(function () { try { scanChannel(); } catch (e) { } }, 800);
	}

	function onUnload() {
		while (unpatches.length) {
			try { unpatches.pop()(); } catch (e) { }
		}
	}

	var pluginApi = { onLoad: onLoad, onUnload: onUnload, onunload: onUnload, settings: Settings };

	d.default = pluginApi;
	try { Object.defineProperty(d, "__esModule", { value: true }); } catch (e) { }
	return d;
})({}, vendetta.metro, vendetta.metro.common, vendetta.patcher, vendetta.ui.components,
	vendetta.ui.toasts, vendetta.ui.assets, vendetta.plugin, vendetta.storage, vendetta.commands);
