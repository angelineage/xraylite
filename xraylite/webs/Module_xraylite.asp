<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
<meta id="plugin_firmware_version" content='<% nvram_get("extendno"); %>' />
<meta http-equiv="X-UA-Compatible" content="IE=Edge"/>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<meta HTTP-EQUIV="Pragma" CONTENT="no-cache"/>
<meta HTTP-EQUIV="Expires" CONTENT="-1"/>
<link rel="shortcut icon" href="images/favicon.png"/>
<link rel="icon" href="images/favicon.png"/>
<title>【XrayLite】</title>
<link rel="stylesheet" type="text/css" href="index_style.css"/>
<link rel="stylesheet" type="text/css" href="form_style.css"/>
<link rel="stylesheet" type="text/css" href="usp_style.css"/>
<link rel="stylesheet" type="text/css" href="css/element.css">
<link rel="stylesheet" type="text/css" href="/device-map/device-map.css">
<link rel="stylesheet" type="text/css" href="/res/xraylite-v1.css">
<link rel="stylesheet" type="text/css" href="/res/layer/theme/default/layer.css">
<script type="text/javascript" src="/state.js"></script>
<script type="text/javascript" src="/popup.js"></script>
<script type="text/javascript" src="/validator.js"></script>
<script type="text/javascript" src="/js/jquery.js"></script>
<script type="text/javascript" src="/general.js"></script>
<script type="text/javascript" src="/switcherplugin/jquery.iphone-switch.js"></script>
<script type="text/javascript" src="/client_function.js"></script>
<script type="text/javascript" src="/help.js"></script>
<script type="text/javascript" src="/res/xraylite-menu-v1.js"></script>

<script>

var isMenuopen = 0;
var _responseLen;
var noChange = 0;
var noChange2 = 0;
var node_global_max = 0;
var myid;
var checkss = 0;
var poped = 0;
var x = 5;
var refreshRate;
// Xray-only build: tolerant accessor for removed controls
var _xrayStub = {className:"", style:{display:"none"}, value:"", checked:false, innerHTML:"", disabled:false,
  focus:function(){}, select:function(){}, click:function(){}, setAttribute:function(){},
  getAttribute:function(){return null;}, addEventListener:function(){}, removeAttribute:function(){}};
var _E_orig = function(id){return document.getElementById(id);};
function E(id){ var el = _E_orig(id); return el ? el : _xrayStub; }

// Xray-only build: tolerate showhide() calls targeting removed controls.
// general.js showhide() does document.getElementById(el).style.display and throws
// on null, which aborts init() and leaves every button unbound. Wrap it so
// missing elements are silently skipped.
// NOTE: use function EXPRESSION assignment, not a declaration - a declaration
// would hoist and overwrite general.js's showhide before we can save it (recursion).
var _showhide_orig = (typeof showhide === "function") ? showhide : null;
showhide = function(element, sh){
	var el = document.getElementById(element);
	if (!el) return;
	if (_showhide_orig) { _showhide_orig(element, sh); return; }
	el.style.display = (sh == 1 || sh === true) ? "" : "none";
};

function init() {
	show_menu(menu_hook);
	update_xl_ui(db_xraylite);
	if (db_xraylite["xraylite_foreign_dns"] != "6" && db_xraylite["xraylite_foreign_dns"] != "10") {
		E("xraylite_foreign_dns").value = "10";
	}
	update_visibility();
	loadAllConfigs();
	decode_show();
	toggle_func();
	version_show();
	hook_event();
	detect();
	setTimeout("get_xl_status_data()", 500);
}

function hide_elem(){
	E("head_illustrate").style.display = "none";
	E("xl_switch_show").style.display = "none";
	E("xl_status1").style.display = "none";
	E("tablets").style.display = "none";
	E("tablet_1").style.display = "none";
	E("apply_button").style.display = "none";
	E("xl_switch_show").style.display = "none";
}

function detect(){
	var jff2_scripts="<% nvram_get("jffs2_scripts"); %>";
	var sw_mode="<% nvram_get("sw_mode"); %>";
	var dnsfilter_enable="<% nvram_get("dnsfilter_enable"); %>";
	var fw_version_raw="<% nvram_get("extendno"); %>";
	var fw_version=parseFloat(fw_version_raw.split("X")[1]);
	if (!isNaN(fw_version)) fw_version=fw_version.toFixed(1);
	if(jff2_scripts != 1){ //没有开启 JFFS scripts选项
		hide_elem();
		E("warn_msg_1").style.display = "";
		$('#warn_msg_1').html('<h2><font color="#FF9900">错误！</font></h2><h2>【XrayLite】插件不可用！因为你没有开启Enable JFFS custom scripts and configs选项！</h2><h2>请前往【系统管理】-<a href="Advanced_System_Content.asp"><u><em>【系统设置】</em></u></a>开启此选项再使用软件中心！！</h2>');
	}
	if(sw_mode != 1){ //使用的不是路由模式
		hide_elem();
		E("warn_msg_1").style.display = "";
		$('#warn_msg_1').html('<h2><font color="#FF9900">错误！</font></h2><h2>【XrayLite】插件不可用！因为你的设备工作在非路由模式下！</h2><h2>请前往【系统管理】-<a href="Advanced_OperationMode_Content.asp"><u><em>【操作模式】</em></u></a>中选择无线路由器模式！才能正常使用本插件！</h2>');
	}
	if(dnsfilter_enable == 1){ //开启了DNSFilter
		hide_elem();
		E("warn_msg_1").style.display = "";
		$('#warn_msg_1').html('<h2><font color="#FF9900">错误！</font></h2><h2>【XrayLite】插件不可用！因为开启了DNS过滤！</h2><h2>请前往【智能网络卫士】-<a href="DNSFilter.asp"><u><em>【DNS Filtering】</em></u></a>中关闭DNS过滤！才能正常使用本插件！</h2>');
	}
	if(fw_version < 7.2){ //固件版本过低，不兼容
		hide_elem();
		E("warn_msg_1").style.display = "";
		$('#warn_msg_1').html('<h2><font color="#FF9900">错误！</font></h2><h2>【XrayLite】插件不可用！因为你的固件版本低于X7.2！</h2><h2>请更新最新固件！</h2>');
	}
}

function hook_event() {
	$("#mode_state").attr("cursor", "pointer");
	$("#mode_state").click(
	function() {
		pop_111();
	});
	
	$("#xraylite_basic_enable").click(
	function() {
		if (!E("xraylite_basic_enable").checked && db_xraylite["xraylite_basic_enable"] == 1) {
			save();
		}
	});
}

function pop_111() {
	require(['/res/layer/layer.js'], function(layer) {
		layer.open({
			type: 2,
			shade: .7,
			scrollbar: 0,
			title: '国内外分流信息:ip111.cn',
			area: ['750px', '480px'],
			//offset: ['355px', '368px'],
			fixed: false, //不固定
			maxmin: true,
			shadeClose: 1,
			id: 'LAY_layuipro',
			btnAlign: 'c',
			content: ['http://ip111.cn/', 'no'],
		});
	});
}

function pop_help() {
	require(['/res/layer/layer.js'], function(layer) {
		layer.open({
			type: 1,
			title: false,
			closeBtn: false,
			area: '600px;',
			//offset: ['355px', '443px'],
			shade: 0.8,
			shadeClose: 1,
			scrollbar: false,
			id: 'LAY_layuipro',
			btn: ['关闭窗口'],
			btnAlign: 'c',
			moveType: 1,
			content: '<div style="padding: 50px; line-height: 22px; background-color: #393D49; color: #fff; font-weight: 300;">\
				<b>梅林固件 - XrayLite插件 - ' + db_xraylite["xraylite_basic_version_local"] + '</b><br><br>\
				<color style="color: red;">本版本仅使用 Xray 内核，支持 VLESS / VMess / Trojan / Trojan-Go，含 XHTTP、Reality、负载均衡节点与 DNS 分流。</color><br><br>\
				<a target="_blank" href="https://github.com/angelineage/xraylite"><u>本插件</u></a>是基于 <a target="_blank" href="https://github.com/XTLS/Xray-core"><u>Xray 内核</u></a> 的轻量 Xray 客户端，支持 VLESS / VMess / Trojan / Trojan-Go。<br>				本插件仅支持Merlin AM380 2.6.36.4内核的固件，请不要用于其它固件安装。<br>\
				● 服务器一键搭建脚本：<a style="color:#e7bd16" target="_blank" href="https://github.com/angelineage/xraylite"><u> 搭建和优化详细教程</u></a><br>\
				● 插件安装包下载地址：下载最新版的<a style="color:#e7bd16" target="_blank" href="https://github.com/angelineage/xraylite/releases"><u> xraylite.tar.gz </u></a>安装包, 保存下来的文件名不要有空格<br><br>\
				我们的征途是星辰大海 ^_^</div>'
		});
	});
}

function pop_node_add() {
	require(['/res/layer/layer.js'], function(layer) {
		layer.open({
			type: 0,
			shade: 0.8,
			title: '警告',
			time: 0,
			//area: ['390px', '330px'],
			maxmin: true,
			content: '你尚未添加任何节点信息！<br /> 点击下面按钮添加节点信息！',
			btn: ['手动添加', '订阅节点', '恢复配置'],
			yes: function() {
				$("#show_btn1_1").trigger("click");
				setTimeout("pop_tip()", 600);
				//layer.closeAll();
				layer.msg('请选择需要添加的节点类型', {
					shade: 0.2,
					time: 20000, //20s后自动关闭
					area: ['450px'],
					btn: ['添加V2Ray节点', '添加Trojan节点'],
					btnAlign: 'c',
					btn1: function(index, layero) {
						setTimeout("Add_profile();", 300);
						setTimeout("tabclickhandler(3);", 320);
						layer.closeAll();
					},
					btn2: function(index, layero) {
						setTimeout("Add_profile();", 300);
						setTimeout("tabclickhandler(4);", 320);
					}
				});
			},
			btn2: function() {
				$("#show_btn4").trigger("click");
			},
			btn3: function() {
				$("#show_btn6").trigger("click");
			},
		});
		poped = 1;
	});
}

function pop_tip(){
	layer.tips('以后需要添加节点，可以点击此按钮！', '#add_xl_node', {
		tips: [1, '#3595CC'],
		time: 5000
	});
}

function isJSON(str) {
	if (typeof str == 'string' && str) {
		try {
			var obj = JSON.parse(str);
			if (typeof obj == 'object' && obj) {
				return true;
			} else {
				return false;
			}
		} catch (e) {
			console.log('error：' + str + '!!!' + e);
			return false;
		}
	}
	//console.log('It is not a string!')
}

function save() {
	var node_sel = E("xraylite_conf_node").value
	if (!node_sel) {
		alert("你尚未定义任何节点，提交失败！");
		return false
	}
	//stop check status
	checkss = 10001;
	E("xl_state2").innerHTML = "国外连接 - " + "Waiting...";
	E("xl_state3").innerHTML = "国内连接 - " + "Waiting...";
	//remove blank before string
	E("xraylite_basic_server").value = $.trim($("#xraylite_basic_server").val());
	E("xraylite_basic_port").value = $.trim($("#xraylite_basic_port").val());
	E("xraylite_basic_password").value = $.trim($("#xraylite_basic_password").val());
	//define dbus object to save
	var dbus = {};
	// 负载均衡节点：校验并同步保存到 basic_* 与节点配置
	var lb_sel = (E("xraylite_basic_kind").value == "lb") || (db_xraylite["xraylite_conf_kind_" + node_sel] == "lb");
	if (lb_sel) {
		var lbm = [];
		$("#xl_basic_lb_members input.xl_basic_lb_member:checked").each(function(){ lbm.push($(this).val()); });
		if (lbm.length < 2 || lbm.length > 8) { alert("负载均衡节点请选择 2-8 个成员节点！"); return false; }
		var lbdup = {}, lbvalid = {}, lbcands = lbCandidateNodes();
		for (var lci = 0; lci < lbcands.length; lci++) lbvalid[lbcands[lci].id] = 1;
		for (var lmi = 0; lmi < lbm.length; lmi++) {
			if (lbdup[lbm[lmi]] || !lbvalid[lbm[lmi]]) { alert("负载均衡成员节点无效或重复！"); return false; }
			lbdup[lbm[lmi]] = 1;
		}
		var lbstrat = E("xraylite_basic_lb_strategy").value;
		if (LB_STRATEGIES.indexOf(lbstrat) < 0) { alert("不支持的调度策略！"); return false; }
		E("xraylite_basic_kind").value = "lb";
		E("xraylite_basic_lb_strategy").value = lbstrat;
		E("xraylite_basic_lb_members").value = lbm.join(",");
		dbus["xraylite_basic_kind"] = "lb";
		dbus["xraylite_basic_lb_strategy"] = lbstrat;
		dbus["xraylite_basic_lb_members"] = lbm.join(",");
		dbus["xraylite_basic_type"] = "3";
		dbus["xraylite_conf_type_" + node_sel] = "3";
		dbus["xraylite_conf_kind_" + node_sel] = "lb";
		dbus["xraylite_conf_lb_strategy_" + node_sel] = lbstrat;
		dbus["xraylite_conf_lb_members_" + node_sel] = lbm.join(",");
	}
	//key define
	var params_input = ["xraylite_conf_node", "xraylite_basic_mode", "xraylite_basic_server", "xraylite_basic_port", "xraylite_conf_test_node", "xraylite_conf_test_domain", "xraylite_dns_china", "xraylite_dns_china_user", "xraylite_foreign_dns", "xraylite_chinadnsng_cache", "xraylite_chinadnsng_cache_stale", "xraylite_chinadnsng_verdict_cache", "xraylite_chinadnsng_cache_refresh", "xraylite_chinadnsng_timeout", "xraylite_chinadnsng_repeat", "xraylite_chinadnsng_default_tag", "xraylite_doh_preset", "xraylite_doh_primary", "xraylite_basic_rule_update", "xraylite_basic_rule_update_time", "xraylite_basic_online_links_goss", "xraylite_basic_node_update", "xraylite_basic_node_update_day", "xraylite_basic_node_update_hr", "xraylite_base64_links", "xraylite_acl_default_port", "xraylite_online_action", "xraylite_acl_default_mode", "xraylite_basic_v2ray_uuid", "xraylite_basic_v2ray_alterid", "xraylite_basic_v2ray_protocol", "xraylite_basic_v2ray_security", "xraylite_basic_v2ray_network", "xraylite_basic_v2ray_headtype_tcp", "xraylite_basic_v2ray_headtype_kcp", "xraylite_basic_v2ray_network_host", "xraylite_basic_v2ray_serviceName", "xraylite_basic_v2ray_network_path", "xraylite_basic_v2ray_xhttp_mode", "xraylite_basic_v2ray_xhttp_extra", "xraylite_basic_v2ray_network_tlshost", "xraylite_basic_trojan_sni", "xraylite_basic_trojan_binary", "xraylite_basic_trojan_network", "xraylite_basic_fingerprint", "xraylite_basic_v2ray_network_flow", "xraylite_basic_v2ray_network_security", "xraylite_basic_v2ray_mux_concurrency", "xraylite_basic_xray_publicKey", "xraylite_basic_xray_shortId", "xraylite_basic_kind", "xraylite_basic_lb_strategy", "xraylite_basic_lb_members", "xraylite_reboot_check", "xraylite_basic_week", "xraylite_basic_day", "xraylite_basic_inter_min", "xraylite_basic_inter_hour", "xraylite_basic_inter_day", "xraylite_basic_inter_pre", "xraylite_basic_time_hour", "xraylite_basic_time_min", "xraylite_basic_tri_reboot_time", "xraylite_basic_tri_reboot_policy", "xraylite_basic_server_resolver", "xraylite_basic_server_resolver_user"];
	var params_check = ["xraylite_basic_enable", "xraylite_basic_gfwlist_update", "xraylite_basic_chnroute_update", "xraylite_basic_cdn_update", "xraylite_basic_v2ray_use_json", "xraylite_basic_v2ray_mux_enable", "xraylite_basic_allowinsecure", "xraylite_basic_fragment", "xraylite_basic_dns_hijack", "xraylite_basic_udp_sync", "xraylite_chinadnsng_noipv6", "xraylite_chinadnsng_chnfirst", "xraylite_chinadnsng_reuseport", "xraylite_chinadnsng_noip", "xraylite_doh_via_proxy", "xraylite_doh_ecs"];
	var params_base64_a = ["xraylite_dnsmasq", "xraylite_wan_white_ip", "xraylite_wan_white_domain", "xraylite_wan_black_ip", "xraylite_wan_black_domain", "xraylite_online_links"];
	var params_base64_b = ["xraylite_basic_password", "xraylite_basic_custom"];
	// collect data from input
	for (var i = 0; i < params_input.length; i++) {
		var input = document.getElementById(params_input[i]);
		if (input) dbus[params_input[i]] = input.value;
	}
	// Missing controls must not overwrite stored settings via the compatibility stub.
	for (var i = 0; i < params_check.length; i++) {
		var checkbox = document.getElementById(params_check[i]);
		if (checkbox) dbus[params_check[i]] = checkbox.checked ? '1' : '0';
	}
	// data need base64 encode:format a with "."
	for (var i = 0; i < params_base64_a.length; i++) {
		if (!E(params_base64_a[i]).value || E(params_base64_a[i]).value.indexOf(".") != -1) {
			dbus[params_base64_a[i]] = Base64.encode(E(params_base64_a[i]).value);
		} else {
			//乱码了或者格式不对！
			console.log("格式不正确")
			dbus[params_base64_a[i]] = "";
		}
	}
	// data need base64 encode, format b with plain text
	for (var i = 0; i < params_base64_b.length; i++) {
		dbus[params_base64_b[i]] = Base64.encode(E(params_base64_b[i]).value);
	}
	// for v2ray json, we need to process first: parse vmess:// format, encode json format
	if(E('xraylite_basic_v2ray_json').value.indexOf("vmess://") != -1){
		var vmexl_node = JSON.parse(Base64.decode(E('xraylite_basic_v2ray_json').value.split("//")[1]));
		dbus["xraylite_basic_server"] = vmexl_node.add;
		dbus["xraylite_conf_server_" + node_sel] = vmexl_node.add;
		dbus["xraylite_basic_port"] = vmexl_node.port;
		dbus["xraylite_conf_port_" + node_sel] = vmexl_node.port;
		dbus["xraylite_basic_v2ray_protocol"] = "vmess";
		dbus["xraylite_conf_v2ray_protocol_" + node_sel] = "vmess";
		dbus["xraylite_basic_v2ray_uuid"] = vmexl_node.id;
		dbus["xraylite_conf_v2ray_uuid_" + node_sel] = vmexl_node.id;
		dbus["xraylite_basic_v2ray_security"] = "auto";
		dbus["xraylite_conf_v2ray_security_" + node_sel] = "auto";
		dbus["xraylite_basic_v2ray_alterid"] = vmexl_node.aid;
		dbus["xraylite_conf_v2ray_alterid_" + node_sel] = vmexl_node.aid;
		dbus["xraylite_basic_v2ray_network"] = vmexl_node.net;
		dbus["xraylite_conf_v2ray_network_" + node_sel] = vmexl_node.net;
		if(vmexl_node.net == "tcp"){
			dbus["xraylite_basic_v2ray_headtype_tcp"] = vmexl_node.type;
			dbus["xraylite_conf_v2ray_headtype_tcp_" + node_sel] = vmexl_node.type;
		}else if(vmexl_node.net == "kcp"){
			dbus["xraylite_basic_v2ray_headtype_kcp"] = vmexl_node.type;
			dbus["xraylite_conf_v2ray_headtype_kcp_" + node_sel] = vmexl_node.type;
		}
		dbus["xraylite_basic_v2ray_network_host"] = vmexl_node.host;
		dbus["xraylite_basic_v2ray_network_tlshost"] = vmexl_node.tlshost;
		dbus["xraylite_basic_v2ray_network_flow"] = vmexl_node.flow;
		dbus["xraylite_conf_v2ray_network_host_" + node_sel] = vmexl_node.host;
		dbus["xraylite_conf_v2ray_network_tlshost_" + node_sel] = vmexl_node.tlshost;
		dbus["xraylite_conf_v2ray_network_flow_" + node_sel] = vmexl_node.flow;
		dbus["xraylite_basic_v2ray_network_path"] = vmexl_node.path;
		dbus["xraylite_conf_v2ray_network_path_" + node_sel] = vmexl_node.path;
		if(vmexl_node.tls == "tls"){
			dbus["xraylite_basic_v2ray_network_security"] = "tls";
			dbus["xraylite_conf_v2ray_network_security_" + node_sel] = "tls";
		}else{
			dbus["xraylite_basic_v2ray_network_security"] = "none";
			dbus["xraylite_conf_v2ray_network_security_" + node_sel] = "none";
		}
		dbus["xraylite_basic_allowinsecure"] = 1;
		dbus["xraylite_conf_allowinsecure_" + node_sel] = 1;
		dbus["xraylite_basic_fragment"] = 1;
		dbus["xraylite_conf_fragment_" + node_sel] = 1;
		dbus["xraylite_basic_v2ray_mux_enable"] = 1;
		dbus["xraylite_conf_v2ray_mux_enable_" + node_sel] = 1;
		dbus["xraylite_basic_v2ray_mux_concurrency"] = 8;
		dbus["xraylite_conf_v2ray_mux_concurrency_" + node_sel] = 8;
		dbus["xraylite_basic_v2ray_use_json"] = 0;
		dbus["xraylite_conf_v2ray_use_json_" + node_sel] = 0;
		dbus["xraylite_basic_v2ray_json"] = "";
		dbus["xraylite_conf_v2ray_json_" + node_sel] = "";
	}else{
		if (E("xraylite_basic_v2ray_use_json").checked == true){
			if(isJSON(E('xraylite_basic_v2ray_json').value)){
				if(E('xraylite_basic_v2ray_json').value.indexOf("outbound") != -1){
					dbus["xraylite_basic_v2ray_json"] = Base64.encode(pack_js(E('xraylite_basic_v2ray_json').value));
					dbus["xraylite_conf_v2ray_json_" + node_sel] = Base64.encode(pack_js(E('xraylite_basic_v2ray_json').value));
					var param_v2 = ["server", "port", "v2ray_uuid", "v2ray_security", "v2ray_alterid", "v2ray_protocol", "v2ray_network", "v2ray_headtype_tcp", "v2ray_headtype_kcp", "v2ray_network_host","v2ray_network_path","v2ray_network_tlshost", "v2ray_network_flow", "v2ray_network_security", "allowinsecure","fragment","v2ray_mux_enable", "v2ray_mux_concurrency","fingerprint","xray_publicKey", "xray_shortId"];
					for (var i = 0; i < param_v2.length; i++) {
						dbus["xraylite_basic_" + param_v2[i]] = "";
						dbus["xraylite_conf_" + param_v2[i] + "_" + node_sel] = "";
					}
				}else{
					alert("错误！你的json配置文件有误！\n正确格式请参考:https://www.v2ray.com/chapter_02/01_overview.html");
					return false;
				}
			}else{
				alert("错误！检测到你输入的v2ray配置不是标准json格式！");
				return false;
			}
		}
	}
	// 负载均衡节点只保存 basic_* 字段，不写入普通节点字段
	if (db_xraylite["xraylite_conf_kind_" + node_sel] != "lb" && E("xraylite_basic_kind").value != "lb") {
	// node data: write node data under using from the main pannel incase of data change
	var params = ["server", "port", "v2ray_uuid", "v2ray_alterid", "v2ray_protocol", "v2ray_security", "v2ray_network", "v2ray_headtype_tcp", "v2ray_headtype_kcp", "v2ray_network_host","v2ray_network_path", "v2ray_network_tlshost", "v2ray_network_flow", "v2ray_network_security", "v2ray_mux_concurrency","trojan_sni", "trojan_binary", "trojan_network", "fingerprint","xray_publicKey", "xray_shortId"];
	for (var i = 0; i < params.length; i++) {
		dbus["xraylite_conf_" + params[i] + "_" + node_sel] = E("xraylite_basic_" + params[i]).value;
	}
	// node data: checkbox
	dbus["xraylite_conf_v2ray_use_json_" + node_sel] = E("xraylite_basic_v2ray_use_json").checked ? '1' : '0';
	dbus["xraylite_conf_allowinsecure_" + node_sel] = E("xraylite_basic_allowinsecure").checked ? '1' : '0';
	dbus["xraylite_conf_fragment_" + node_sel] = E("xraylite_basic_fragment").checked ? '1' : '0';
	dbus["xraylite_conf_v2ray_mux_enable_" + node_sel] = E("xraylite_basic_v2ray_mux_enable").checked ? '1' : '0';
	// node data: base64
	dbus["xraylite_conf_password_" + node_sel] = Base64.encode(E("xraylite_basic_password").value);
	// 统一节点类型：type=3 为 VLESS/VMess，type=4 为 Trojan/Trojan-Go
	var clear_fields = [];
	if (typeof(db_xraylite["xraylite_conf_trojan_binary_" + node_sel]) != "undefined") {
		dbus["xraylite_basic_type"] = "4";
		dbus["xraylite_conf_type_" + node_sel] = "4";
		// Trojan 节点不保留 v2ray 专有字段
		clear_fields = ["v2ray_protocol", "v2ray_use_json", "v2ray_uuid", "v2ray_alterid", "v2ray_security", "v2ray_network",
			"v2ray_network_tlshost", "v2ray_headtype_tcp", "v2ray_headtype_kcp", "v2ray_network_security",
			"v2ray_network_flow", "v2ray_json", "xray_publicKey", "xray_shortId"];
	} else if (typeof(db_xraylite["xraylite_conf_v2ray_use_json_" + node_sel]) != "undefined") {
		dbus["xraylite_basic_type"] = "3";
		dbus["xraylite_conf_type_" + node_sel] = "3";
		// V2Ray 节点不保留 trojan 专有字段
		clear_fields = ["trojan_sni", "trojan_binary", "trojan_network"];
	} else {
		dbus["xraylite_basic_type"] = "3";
		dbus["xraylite_conf_type_" + node_sel] = "3";
	}
	for (var i = 0; i < clear_fields.length; i++) {
		dbus["xraylite_basic_" + clear_fields[i]] = "";
		dbus["xraylite_conf_" + clear_fields[i] + "_" + node_sel] = "";
	}
	}

	// collect values in acl table
	maxid = parseInt($("#ACL_table > tbody > tr:eq(-2) > td:nth-child(2) > input").attr("id").split("_")[3]);
	if(maxid){
		for ( var i = 1; i <= maxid; ++i ) {
			if (E("xraylite_acl_name_" + i)){
				dbus["xraylite_acl_name_" + i] = E("xraylite_acl_name_" + i).value;
				dbus["xraylite_acl_mode_" + i] = E("xraylite_acl_mode_" + i).value;
				dbus["xraylite_acl_port_" + i] = E("xraylite_acl_port_" + i).value;
			}
		}
	}

	if (E("xraylite_basic_enable").checked) {
		if (E("xraylite_basic_mode").value == "1") {
			db_xraylite["xraylite_basic_action"] = "1";
		} else if (E("xraylite_basic_mode").value == "2") {
			db_xraylite["xraylite_basic_action"] = "2";
		} else if (E("xraylite_basic_mode").value == "3") {
			db_xraylite["xraylite_basic_action"] = "3";
		} else if (E("xraylite_basic_mode").value == "5") {
			db_xraylite["xraylite_basic_action"] = "5";
		} else if (E("xraylite_basic_mode").value == "6") {
			db_xraylite["xraylite_basic_action"] = "6";
		}
	} else {
		db_xraylite["xraylite_basic_action"] = "0";
	}
	// 对象db_xraylite是已经存在skipd中的，对象dbus是要存进去的
	// 1 做一个检测，把dbus中与db_xraylite相同的值给剔除掉
	// 2 并且，如果一个field在db_xraylite中是没有（undefined），并且在dbus中是空值（""）的话，也需要剔除掉
	// 3 两次剔除后剩下的对象用于提交，减少skipd数据写入量
	// console.log("db_xraylite:", db_xraylite);
	// console.log("dbus:", dbus);
	var post_dbus = {};
	for (var key in dbus) {
		//console.log(key);
		if(db_xraylite[key] && dbus[key] && db_xraylite[key] == dbus[key]){
			//console.log("0", key, db_xraylite[key], dbus[key]);
			continue;
		}else if(db_xraylite[key] == undefined && (dbus[key] == "")){
			//console.log("1", key, db_xraylite[key], dbus[key]);
			continue;
		}else{
			//console.log("2", key, db_xraylite[key], dbus[key]);
			post_dbus[key] = dbus[key];
		}
	}
	post_dbus["SystemCmd"] = "xraylite_start.sh";
	post_dbus["action_mode"] = " Refresh ";
	post_dbus["current_page"] = "Module_xraylite.asp";
	push_data(post_dbus);
}

function push_data(obj) {
	$.ajax({
		type: "POST",
		url: '/applydb.cgi?p=xraylite',
		contentType: "application/x-www-form-urlencoded",
		dataType: 'text',
		data: $.param(obj),
		success: function(response) {
			showSSLoadingBar();
			noChange2 = 0;
			setTimeout("get_realtime_log();", 500);
		}
	});
}

function decode_show() {
	var temp_ss = ["xraylite_dnsmasq", "xraylite_wan_white_ip", "xraylite_wan_white_domain", "xraylite_wan_black_ip", "xraylite_wan_black_domain", "xraylite_online_links", "xraylite_basic_custom"];
	for (var i = 0; i < temp_ss.length; i++) {
		var el = E(temp_ss[i]);
		if (!el) {
			continue;
		}
		el.value = Base64.decode(el.value || "");
	}
}

function update_xl_ui(obj) {
	//console.log("test2", obj);
	var node_sel = obj["xraylite_conf_node"];
	for (var field in obj) {
		//console.log("test3", field);
		var el = E(field);

		if (el != null && el.getAttribute("type") == "checkbox") {
			//console.log("param_check", el.id);
			if (obj[field] != "1") {
				el.checked = false;
			} else {
				el.checked = true;
			}
			continue;
		}

		if (el != null) {
		//console.log("param_others", el.id);
			el.value = obj[field];
		}
	}
	E("xraylite_basic_password").value = Base64.decode(E("xraylite_basic_password").value);
	E("xraylite_basic_v2ray_json").value = do_js_beautify(Base64.decode(E("xraylite_basic_v2ray_json").value));
}

function verifyFields(r) {
	// some variable
	var node_sel = E("xraylite_conf_node").value;
	var xlmode = E("xraylite_basic_mode").value;
    var xl_on = false;
    var v2ray_on = false;
    var trojan_on = false;
	if (typeof(db_xraylite["xraylite_conf_v2ray_use_json_" + node_sel]) != "undefined"){
		v2ray_on = true;
		$("#server_th").html('<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(51)"><font color="#ffcc00">地址（address）</font></a>');
		$("#port_th").html('<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(50)"><font color="#ffcc00">端口（port）</font></a>');
	}else if (typeof(db_xraylite["xraylite_conf_trojan_binary_" + node_sel])  != "undefined") {
		trojan_on = true;
		$("#server_th").html('<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(2)">服务器</a>');
        $("#port_th").html('<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(3)">服务器端口</a>');			
	}else{
		xl_on = true;
		$("#server_th").html('<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(2)">服务器</a>');
		$("#port_th").html('<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(3)">服务器端口</a>');
	}
	
	// pop out node add
	if (node_global_max == 0 && poped == 0) {
		pop_node_add();
	}

	//basic pannel status show
	if (db_xraylite["xraylite_basic_mode"] == "0") {
		$("#mode_state").html("运行状态");
	} else if (db_xraylite["xraylite_basic_mode"] == "1") {
		$("#mode_state").html("运行状态【gfwlist模式】");
	} else if (db_xraylite["xraylite_basic_mode"] == "2") {
		$("#mode_state").html("运行状态【大陆白名单模式】");
	} else if (db_xraylite["xraylite_basic_mode"] == "3") {
		$("#mode_state").html("运行状态【游戏模式】");
	} else if (db_xraylite["xraylite_basic_mode"] == "5") {
		$("#mode_state").html("运行状态【全局模式】");
	} else if (db_xraylite["xraylite_basic_mode"] == "6") {
		$("#mode_state").html("运行状态【回国模式】");
	}

	//v2ray
	var json_on = E("xraylite_basic_v2ray_use_json").checked == true;
	var json_off = E("xraylite_basic_v2ray_use_json").checked == false;
	var http_on = E("xraylite_basic_v2ray_network").value == "tcp" && E("xraylite_basic_v2ray_headtype_tcp").value == "http";
	var serviceName_on = E("xraylite_basic_v2ray_network").value == "grpc";
	//trojan-go also need use ws paramter
	var host_on = E("xraylite_basic_v2ray_network").value == "ws" || E("xraylite_basic_v2ray_network").value == "h2" || E("xraylite_basic_v2ray_network").value == "xhttp" || http_on || E("xraylite_basic_trojan_network").value == "1" ;
	var path_on = E("xraylite_basic_v2ray_network").value == "ws" || E("xraylite_basic_v2ray_network").value == "h2" || E("xraylite_basic_v2ray_network").value == "xhttp" || E("xraylite_basic_trojan_network").value == "1" || E("xraylite_basic_v2ray_network").value == "kcp";
	var trojan_binary_on = E("xraylite_basic_trojan_binary").value;
	var trojango_on = trojan_binary_on == "Trojan-Go";
	var tls_on =  E("xraylite_basic_v2ray_network_security").value == "tls";
	var reality_on = E("xraylite_basic_v2ray_protocol").value == "vless" && E("xraylite_basic_v2ray_network_security").value == "reality";
	var vision_on = E("xraylite_basic_v2ray_protocol").value == "vless" && E("xraylite_basic_v2ray_network").value == "tcp" &&  (E("xraylite_basic_v2ray_network_security").value == "tls" || E("xraylite_basic_v2ray_network_security").value == "reality");
		
	showhide("paxl_tr", (!v2ray_on));
	showhide("server_tr", (json_off));
	showhide("port_tr", (json_off));
	showhide("v2ray_use_json_basic_tr", v2ray_on);
	showhide("v2ray_uuid_basic_tr", (v2ray_on && json_off));
	showhide("v2ray_alterid_basic_tr", (v2ray_on && json_off && E("xraylite_basic_v2ray_protocol").value == "vmess"));
	showhide("v2ray_protocol_basic_tr", (v2ray_on && json_off));
	showhide("v2ray_security_basic_tr", (v2ray_on && json_off));
	showhide("xray_publicKey_basic_tr", (v2ray_on && json_off && reality_on));
	showhide("xray_shortId_basic_tr", (v2ray_on && json_off && reality_on));
	showhide("v2ray_network_basic_tr", (v2ray_on && json_off));
	showhide("v2ray_headtype_tcp_basic_tr", (v2ray_on && json_off && E("xraylite_basic_v2ray_network").value == "tcp"));
	showhide("v2ray_headtype_kcp_basic_tr", (v2ray_on && json_off && E("xraylite_basic_v2ray_network").value == "kcp"));
	showhide("v2ray_serviceName_basic_tr", (v2ray_on && json_off && serviceName_on));
	showhide("v2ray_network_host_basic_tr", ((v2ray_on && json_off && host_on) || (trojan_on && trojango_on && host_on)));
	showhide("v2ray_network_path_basic_tr", ((v2ray_on && json_off && path_on) || (trojan_on && trojango_on && path_on)));
	showhide("v2ray_xhttp_mode_basic_tr", (v2ray_on && json_off && E("xraylite_basic_v2ray_network").value == "xhttp"));
	showhide("v2ray_xhttp_extra_basic_tr", (v2ray_on && json_off && E("xraylite_basic_v2ray_network").value == "xhttp"));
	showhide("v2ray_network_tlshost_basic_tr", (v2ray_on && json_off && (tls_on || reality_on)));
	showhide("v2ray_network_flow_basic_tr", (v2ray_on && json_off && (vision_on || reality_on)));
	showhide("vision_flow_opt_basic" , (v2ray_on && json_off && (vision_on || reality_on)));
	
	showhide("v2ray_network_security_basic_tr", (v2ray_on && json_off));
	showhide("v2ray_mux_enable_basic_tr", ((trojan_on && trojango_on)|| (v2ray_on && json_off)));
	showhide("v2ray_mux_concurrency_basic_tr", (((trojan_on && trojango_on) || (v2ray_on && json_off)) && E("xraylite_basic_v2ray_mux_enable").checked));
	showhide("v2ray_json_basic_tr", (v2ray_on && json_on));
	showhide("v2ray_binary_update_tr", v2ray_on);
	//trojan
	showhide("trojan_binary_basic_tr", trojan_on);
	showhide("trojan_network_basic_tr", (trojan_on && trojango_on));
	showhide("trojan_sni_basic_tr", trojan_on);
	//mixed variables
	showhide("allowinsecure_basic_tr", ((trojan_on && !trojango_on) || (v2ray_on && json_off && tls_on)));
	showhide("fragment_basic_tr", ((trojan_on && trojan_binary_on == "Trojan" ) || (v2ray_on && json_off )));
	showhide("fingerprint_basic_tr", (trojan_on && trojango_on) || (v2ray_on && json_off));
	
	// 负载均衡节点：隐藏普通节点字段，改为编辑调度策略与成员节点
	var lb_base_on = (E("xraylite_basic_kind").value == "lb") || (db_xraylite["xraylite_conf_kind_" + node_sel] == "lb");
	if (lb_base_on) {
		var basic_node_rows = ["server_tr", "port_tr", "paxl_tr", "v2ray_use_json_basic_tr", "v2ray_protocol_basic_tr", "trojan_binary_basic_tr", "v2ray_uuid_basic_tr", "v2ray_alterid_basic_tr", "v2ray_security_basic_tr", "v2ray_network_basic_tr", "v2ray_headtype_tcp_basic_tr", "v2ray_headtype_kcp_basic_tr", "v2ray_network_host_basic_tr", "v2ray_network_path_basic_tr", "v2ray_xhttp_mode_basic_tr", "v2ray_xhttp_extra_basic_tr", "v2ray_serviceName_basic_tr", "v2ray_network_security_basic_tr", "v2ray_network_flow_basic_tr", "xray_publicKey_basic_tr", "xray_shortId_basic_tr", "v2ray_network_tlshost_basic_tr", "trojan_network_basic_tr", "trojan_sni_basic_tr", "fingerprint_basic_tr", "allowinsecure_basic_tr", "fragment_basic_tr", "v2ray_mux_enable_basic_tr", "v2ray_mux_concurrency_basic_tr", "v2ray_json_basic_tr", "v2ray_binary_update_tr"];
		for (var bi = 0; bi < basic_node_rows.length; bi++) showhide(basic_node_rows[bi], false);
	}
	showhide("lb_strategy_basic_tr", lb_base_on);
	showhide("lb_members_basic_tr", lb_base_on);
	if (lb_base_on) {
		if (LB_STRATEGIES.indexOf(E("xraylite_basic_lb_strategy").value) < 0) {
			E("xraylite_basic_lb_strategy").value = "leastPing";
		}
		renderBasicLbMembers();
	}

	// dns pannel

	//node add/edit pannel
	if (save_flag == "trojan") {
		E('trojan_sni_tr').style.display = "";
		E('trojan_binary_tr').style.display = "";

		var trojan_binary_off_1 = E("xraylite_node_table_trojan_binary").value;
		var trojango_on_1 = trojan_binary_off_1 == "Trojan-Go";

		if (trojan_binary_off_1 == "Trojan" ) {
			E('allowinsecure_tr').style.display = "";
			E('fragment_tr').style.display = "";
			E('v2ray_mux_enable_tr').style.display = "none";
			E('v2ray_mux_concurrency_tr').style.display = "none";
		}else{
			E('allowinsecure_tr').style.display = "none";
			E('fragment_tr').style.display = "none";
			E('v2ray_mux_enable_tr').style.display = "";
			E('v2ray_mux_concurrency_tr').style.display = "";
			showhide("v2ray_mux_concurrency_tr", (E("xraylite_node_table_v2ray_mux_enable").checked));
		}
		
		showhide("trojan_network_tr", trojango_on_1);
		showhide("fingerprint_tr", trojango_on_1);
		var host_on_4 = E("xraylite_node_table_trojan_network").value == "1" ;
		var path_on_4 = E("xraylite_node_table_trojan_network").value == "1" ;	

		showhide("v2ray_network_host_tr", (trojango_on_1 && host_on_4));
		showhide("v2ray_network_path_tr", (trojango_on_1 && path_on_4));
		showhide("allowinsecure_tr", !trojango_on_1);
		showhide("fragment_tr", trojan_binary_off_1 == "Trojan");
	}
	else if (save_flag == "v2ray") {
		if(E("xraylite_node_table_v2ray_use_json").checked){
			E('xl_server_support_tr').style.display = "none";
			E('xl_port_support_tr').style.display = "none";
			E('v2ray_uuid_tr').style.display = "none";
			E('v2ray_alterid_tr').style.display = "none";
			E('v2ray_protocol_tr').style.display = "none";
			E('v2ray_security_tr').style.display = "none";
			E('v2ray_network_tr').style.display = "none";
			E('v2ray_headtype_tcp_tr').style.display = "none";
			E('v2ray_headtype_kcp_tr').style.display = "none";
			E('v2ray_serviceName_tr').style.display = "none";
			E('v2ray_network_path_tr').style.display = "none";
		E('v2ray_xhttp_mode_tr').style.display = "none";
		E('v2ray_xhttp_extra_tr').style.display = "none";
			E('v2ray_network_host_tr').style.display = "none";
			E('v2ray_network_tlshost_tr').style.display = "none";
			E('v2ray_network_flow_tr').style.display = "none";
			E('v2ray_network_security_tr').style.display = "none";
			E('fragment_tr').style.display = "none";
			E('v2ray_mux_enable_tr').style.display = "none";
			E('v2ray_mux_concurrency_tr').style.display = "none";
			E('fingerprint_tr').style.display = "none";
			E('v2ray_json_tr').style.display = "";
		}else{
			E('xl_server_support_tr').style.display = "";
			E('xl_port_support_tr').style.display = "";
			E('v2ray_uuid_tr').style.display = "";
			E('v2ray_alterid_tr').style.display = "";
			E('v2ray_protocol_tr').style.display = "";
			E('v2ray_security_tr').style.display = "";
			E('v2ray_network_tr').style.display = "";
			E('v2ray_headtype_tcp_tr').style.display = "";
			E('v2ray_headtype_kcp_tr').style.display = "";
			E('v2ray_serviceName_tr').style.display = "";
			E('v2ray_network_path_tr').style.display = "";
			E('v2ray_network_host_tr').style.display = "";
			E('v2ray_network_tlshost_tr').style.display = "";
			E('v2ray_network_flow_tr').style.display = "";
			E('v2ray_network_security_tr').style.display = "";
			E('allowinsecure_tr').style.display = "";
			E('fragment_tr').style.display = "";
			E('v2ray_mux_enable_tr').style.display = "";
			E('v2ray_mux_concurrency_tr').style.display = "";
			E('v2ray_json_tr').style.display = "none";
			var http_on_2 = E("xraylite_node_table_v2ray_network").value == "tcp" && E("xraylite_node_table_v2ray_headtype_tcp").value == "http";
			var serviceName_on_2 = E("xraylite_node_table_v2ray_network").value == "grpc";
			var host_on_2 = E("xraylite_node_table_v2ray_network").value == "ws" || E("xraylite_node_table_v2ray_network").value == "h2" || E("xraylite_node_table_v2ray_network").value == "xhttp" || http_on_2;
			var path_on_2 = E("xraylite_node_table_v2ray_network").value == "ws" || E("xraylite_node_table_v2ray_network").value == "h2" || E("xraylite_node_table_v2ray_network").value == "xhttp" || E("xraylite_node_table_v2ray_network").value == "kcp" ;
			var tls_on_2 = E("xraylite_node_table_v2ray_network_security").value == "tls" ;
			var reality_on_2 = E("xraylite_node_table_v2ray_protocol").value == "vless" && E("xraylite_node_table_v2ray_network_security").value == "reality";
			var vision_on_2 = E("xraylite_node_table_v2ray_protocol").value == "vless" && E("xraylite_node_table_v2ray_network").value == "tcp" && (E("xraylite_node_table_v2ray_network_security").value == "tls" || E("xraylite_node_table_v2ray_network_security").value == "reality");	

			showhide("v2ray_headtype_tcp_tr", (E("xraylite_node_table_v2ray_network").value == "tcp"));
			showhide("v2ray_headtype_kcp_tr", (E("xraylite_node_table_v2ray_network").value == "kcp"));
			showhide("v2ray_serviceName_tr", serviceName_on_2);
			showhide("v2ray_network_host_tr", host_on_2);
			showhide("v2ray_network_tlshost_tr", tls_on_2 || reality_on_2);
			showhide("allowinsecure_tr", tls_on_2);
//			showhide("fragment_tr", tls_on_2);
			showhide("v2ray_network_flow_tr", vision_on_2 || reality_on_2);
			showhide("vision_flow_opt" , vision_on_2 || reality_on_2);
			showhide("v2ray_network_path_tr", path_on_2);
			showhide("v2ray_xhttp_mode_tr", E("xraylite_node_table_v2ray_network").value == "xhttp");
			showhide("v2ray_xhttp_extra_tr", E("xraylite_node_table_v2ray_network").value == "xhttp");
			showhide("v2ray_mux_concurrency_tr", (E("xraylite_node_table_v2ray_mux_enable").checked));
			showhide("v2ray_json_tr", (E("xraylite_node_table_v2ray_use_json").checked));
			showhide("v2ray_alterid_tr", (E("xraylite_node_table_v2ray_protocol").value == "vmess"));
			showhide("fingerprint_tr", true);
			showhide("xray_publicKey_tr", reality_on_2);
			showhide("xray_shortId_tr", reality_on_2);
		}
	}
	__xraylite_reboot_check=db_xraylite["xraylite_reboot_check"];
	if (__xraylite_reboot_check == "0") {
		E('_xraylite_basic_day_pre').style.display="none";
		E('_xraylite_basic_week_pre').style.display="none";
		E('_xraylite_basic_time_pre').style.display="none";
		E('_xraylite_basic_inter_pre').style.display="none";
		E('_xraylite_basic_custom_pre').style.display="none";
		E('_xraylite_basic_send_text').style.display="none";
	} else if(__xraylite_reboot_check	== "1")	{
		E('_xraylite_basic_week_pre').style.display="none";
		E('_xraylite_basic_day_pre').style.display="none";
		E('_xraylite_basic_time_pre').style.display="inline";
		E('_xraylite_basic_inter_pre').style.display="none";
		E('_xraylite_basic_custom_pre').style.display="none";
		E('_xraylite_basic_send_text').style.display="inline";
	} else if(__xraylite_reboot_check	== "2")	{
		E('_xraylite_basic_week_pre').style.display="inline";
		E('_xraylite_basic_day_pre').style.display="none";
		E('_xraylite_basic_time_pre').style.display="inline";
		E('_xraylite_basic_inter_pre').style.display="none";
		E('_xraylite_basic_custom_pre').style.display="none";
		E('_xraylite_basic_send_text').style.display="inline";
	} else if(__xraylite_reboot_check	== "3")	{
		E('_xraylite_basic_week_pre').style.display="none";
		E('_xraylite_basic_day_pre').style.display="inline";
		E('_xraylite_basic_time_pre').style.display="inline";
		E('_xraylite_basic_inter_pre').style.display="none";
		E('_xraylite_basic_custom_pre').style.display="none";
		E('_xraylite_basic_send_text').style.display="inline";
	} else if(__xraylite_reboot_check	== "4")	{
		E('_xraylite_basic_week_pre').style.display="none";
		E('_xraylite_basic_day_pre').style.display="none";
		E('_xraylite_basic_time_pre').style.display="none";
		E('_xraylite_basic_inter_pre').style.display="inline";
		E('_xraylite_basic_custom_pre').style.display="none";
		E('_xraylite_basic_send_text').style.display="inline";
		__xraylite_basic_inter_pre=db_xraylite["xraylite_basic_inter_pre"];
		if (__xraylite_basic_inter_pre ==	"1") {
			E('xraylite_basic_inter_min').style.display="inline";
			E('xraylite_basic_inter_hour').style.display="none";
			E('xraylite_basic_inter_day').style.display="none";
			E('_xraylite_basic_time_pre').style.display="none";
			E('_xraylite_basic_inter_pre').style.display="inline";
			E('_xraylite_basic_send_text').style.display="inline";
		} else if(__xraylite_basic_inter_pre == "2") {
			E('xraylite_basic_inter_min').style.display="none";
			E('xraylite_basic_inter_hour').style.display="inline";
			E('xraylite_basic_inter_day').style.display="none";
			E('_xraylite_basic_time_pre').style.display="none";
			E('_xraylite_basic_inter_pre').style.display="inline";
			E('_xraylite_basic_send_text').style.display="inline";
		} else if(__xraylite_basic_inter_pre == "3") {
			E('xraylite_basic_inter_min').style.display="none";
			E('xraylite_basic_inter_hour').style.display="none";
			E('xraylite_basic_inter_day').style.display="inline";
			E('_xraylite_basic_time_pre').style.display="inline";
			E('_xraylite_basic_inter_pre').style.display="inline";
			E('_xraylite_basic_send_text').style.display="inline";
		}
	} else if(__xraylite_reboot_check	== "5")	{
		E('_xraylite_basic_week_pre').style.display="none";
		E('_xraylite_basic_day_pre').style.display="none";
		E('_xraylite_basic_time_pre').style.display="inline";
		E('_xraylite_basic_inter_pre').style.display="none";
		E('_xraylite_basic_custom_pre').style.display="inline";
		E('_xraylite_basic_send_text').style.display="inline";
		E('xraylite_basic_time_hour').style.display="none";
	}
	
	refresh_acl_table();
}

var DOH_PRESETS = {
	cloudflare: "https://cloudflare-dns.com/dns-query?ct=application/dns-json&",
	google: "https://dns.google/resolve?",
	quad9: "https://dns.quad9.net:5053/dns-query?ct=application/dns-json&",
	adguard: "https://dns.adguard-dns.com/resolve?"
};
function updateDohPreset(){
	var p = E("xraylite_doh_preset").value;
	if (DOH_PRESETS[p]) {
		E("xraylite_doh_primary").value = DOH_PRESETS[p];
	} else if (p == "custom") {
		E("xraylite_doh_primary").value = "";
		E("xraylite_doh_primary").focus();
	}
}

function update_visibility() {
	var a = E("xraylite_basic_rule_update").value == "1";
	var b = E("xraylite_basic_node_update").value == "1";
	var e = E("xraylite_dns_china").value == "12";
	var f = E("xraylite_foreign_dns").value;
	var g = E("xraylite_basic_tri_reboot_time").value;
	var h = E("xraylite_basic_server_resolver").value == "12";
	showhide("xraylite_basic_rule_update_time", a);
	showhide("update_choose", a);
	showhide("xraylite_basic_node_update_day", b);
	showhide("xraylite_basic_node_update_hr", b);
	showhide("xraylite_dns_china_user", e);
	showhide("xraylite_basic_server_resolver_user", h);
	showhide("dns_plan_chinadnsng", (f == "10"));
	showhide("dns_plan_doh", (f == "6" || f == "10"));
	showhide("xraylite_basic_tri_reboot_time_note", (g != "0"));
	showhide("xraylite_basic_tri_reboot_policy", (g != "0"));
}

function xl_conf_node2obj(node_sel) {
	//alert(1)
	var p = "xraylite_conf";
	var obj = {};
	var params2 = ["password", "v2ray_json", "server", "port", "password", "v2ray_uuid", "v2ray_alterid", "v2ray_protocol", "v2ray_security", "v2ray_network", "v2ray_headtype_tcp", "v2ray_headtype_kcp",  "v2ray_serviceName","v2ray_network_path", "v2ray_xhttp_mode", "v2ray_xhttp_extra", "v2ray_network_host", "v2ray_network_tlshost", "v2ray_network_flow","allowinsecure","fragment","v2ray_mux_enable", "v2ray_network_security", "v2ray_mux_concurrency", "v2ray_use_json", "trojan_binary", "trojan_network", "trojan_sni","fingerprint","xray_publicKey","xray_shortId","kind","lb_strategy","lb_members"];

	for (var i = 0; i < params2.length; i++) {
		obj["xraylite_basic_" + params2[i]] = db_xraylite[p + "_" + params2[i] + "_" + node_sel] || "";
	}
//	var xy = db_xraylite[p + "_" + "v2ray_protocol" + "_" + node_sel];
//	if(xy=="vless"){
//		$("#use_uuid_on").text("用户id（id）")
//	}else if(xy=="vmess"){
//		$("#use_uuid_on").text("用户id（id）")
//	}else if(xy=="trojan"){
//		$("#use_uuid_on").text("密码")
//	}else{
//		$("#use_uuid_on").text("用户id（id）")
//	}
	
	var trojan_binary = db_xraylite[p + "_" + "trojan_binary" + "_" + node_sel]
	if (db_xraylite[p + "_kind_" + node_sel] == "lb") {
		obj["xraylite_basic_trojan_binary"] = "";
	} else {
		obj["xraylite_basic_trojan_binary"] = (trojan_binary == "Trojan-Go") ? "Trojan-Go" : "Trojan";
	}
	
	obj["xraylite_conf_node"] = node_sel;
	//console.log("test", obj);
	return obj;
}

//使用中节点改变
function protocol_change_on(xy){
	//alert(2)
//	if(xy=="vless"){
//		$("#use_uuid_on").text("用户id（id）")
//	}else if(xy=="vmess"){
//		$("#use_uuid_on").text("用户id（id）")
//	}else if(xy=="trojan"){
//		$("#use_uuid_on").text("密码")
//	}else{
//		$("#use_uuid_on").text("用户id（id）")
//	}
	if (xy == "vless") {
		E("xraylite_basic_v2ray_alterid").value = "";
	}
	verifyFields();
}

//非使用中节点改变
function protocol_change_off(xy){
	//alert(3)
//	if(xy=="vless"){
//		$("#use_uuid_off").text("用户id（id）")
//	}else if(xy=="vmess"){
//		$("#use_uuid_off").text("用户id（id）")
//	}else if(xy=="trojan"){
//		$("#use_uuid_off").text("密码")
//	}else{
//		$("#use_uuid_off").text("用户id（id）")
//	}
	if (xy == "vless") {
		E("xraylite_node_table_v2ray_alterid").value = "";
	}
	verifyFields();
}


//非使用中节点改变
function trojan_change_off(xy){
    if (xy == "Trojan-Go") {
        E("xraylite_node_table_trojan_binary").value = "Trojan-Go";
    } else {
        E("xraylite_node_table_trojan_binary").value = "Trojan";
    }
	if (xy == "Trojan") {
        E("xraylite_node_table_v2ray_network_path").value = "";
	E("xraylite_node_table_v2ray_xhttp_mode").value = "auto";
	E("xraylite_node_table_v2ray_xhttp_extra").value = "";
        E("xraylite_node_table_v2ray_network_host").value = "";
        E("xraylite_node_table_fingerprint").value = "";
    }
    verifyFields();
}

function network_change_off(xy){
	if(xy=="1"){
		E("xraylite_node_table_trojan_network").value = "1";
	}else{
		E("xraylite_node_table_trojan_network").value = "0";
	}
	verifyFields();
}
function flow_change_off(xy){
	if (xy != "tcp") {
		E("xraylite_node_table_v2ray_network_flow").value = "";
	}else if (xy == "tcp" || xy == "grpc" ) {
		E("xraylite_node_table_v2ray_network_path").value = "";
	E("xraylite_node_table_v2ray_xhttp_mode").value = "auto";
	E("xraylite_node_table_v2ray_xhttp_extra").value = "";
		E("xraylite_node_table_v2ray_network_host").value = "";
	}
	verifyFields();
}
function reality_change_off(xy){
	if (xy != "reality") {
		E("xraylite_node_table_xray_publicKey").value = "";
		E("xraylite_node_table_xray_shortId").value = "";
	}
	verifyFields();
}

function renderBasicLbMembers() {
	var cur = String(E("xraylite_basic_lb_members").value || "").split(",").filter(function(x){ return x; });
	renderLbMembers("#xl_basic_lb_members", "xl_basic_lb_member", cur, ' onchange="syncBasicLbMembers();"');
}

function syncBasicLbMembers() {
	var arr = [];
	$("#xl_basic_lb_members input.xl_basic_lb_member:checked").each(function(){ arr.push($(this).val()); });
	E("xraylite_basic_lb_members").value = arr.join(",");
}

function xl_node_sel(s) {
	if(!s){
		var node_sel = E("xraylite_conf_node").value;
		var obj = xl_conf_node2obj(node_sel);
		update_xl_ui(obj);
	}
	verifyFields();
}

function getAllConfigs() {
	var dic = {};
	for (var field in db_xraylite) {
		names = field.split("xraylite_conf_name_");
		dic[names[names.length - 1]] = 'ok';
	}
	confs = {};
	//console.log("456", dic)
	var p = "xraylite_conf";
	for (var field in dic) {
		if (isNaN(field)){
			continue;
		}
		var obj = {};
		//节点名
		if (typeof db_xraylite[p + "_name_" + field] == "undefined") {
			obj["name"] = '节点' + field;
		} else {
			obj["name"] = db_xraylite[p + "_name_" + field];
		}
		if (typeof db_xraylite[p + "_webtest_" + field] == "undefined") {
			obj["webtest"] = '';
		} else if (db_xraylite[p + "_webtest_" + field] == "failed") {
			obj["webtest"] = '<font color="#FFCC00">failed</font>';
		} else if (db_xraylite[p + "_webtest_" + field] == "timeout") {
			obj["webtest"] = '<font color="#FF9900">timeout</font>';
		} else {
			var wt = db_xraylite[p + "_webtest_" + field];

			if (wt.indexOf("[S]") != -1) {
				obj["webtest"] = '<font color="#00FFCC">' + wt + '</font>';
			} else if (wt.indexOf("[A]") != -1) {
				obj["webtest"] = '<font color="#7CFC00">' + wt + '</font>';
			} else if (wt.indexOf("[B]") != -1) {
				obj["webtest"] = '<font color="#FFFF00">' + wt + '</font>';
			} else if (wt.indexOf("[C]") != -1) {
				obj["webtest"] = '<font color="#FFA500">' + wt + '</font>';
			} else if (wt.indexOf("[D]") != -1) {
				obj["webtest"] = '<font color="#FF6666">' + wt + '</font>';
			} else {
				obj["webtest"] = wt;
			}
		}
		
		if (typeof db_xraylite[p + "_server_" + field] == "undefined") {
			if(db_xraylite[p + "_v2ray_use_json_" + field] ==  "1"){
				obj["server"] = "v2ray json";
			}else{
				obj["server"] = '';
			}
		} else {
			obj["server"] = db_xraylite[p + "_server_" + field];
		}

		if (typeof db_xraylite[p + "_port_" + field] == "undefined") {
			if(db_xraylite[p + "_v2ray_use_json_" + field] ==  "1"){
				obj["port"] = "json";
			}else{
				obj["port"] = '';
			}
		} else {
			obj["port"] = db_xraylite[p + "_port_" + field];
		}

		if (typeof db_xraylite[p + "_method_" + field] == "undefined") {
			if(db_xraylite[p + "_v2ray_use_json_" + field] ==  "0"){
				obj["method"] = db_xraylite[p + "_v2ray_security_" + field];
			}else if(db_xraylite[p + "_v2ray_use_json_" + field] ==  "1"){
				obj["method"] = "v2ray json";
			}else{
				obj["method"] = '';
			}
		} else {
			obj["method"] = db_xraylite[p + "_method_" + field];
		}

		var params = ["password", "group", "v2ray_uuid", "v2ray_alterid", "v2ray_protocol", "v2ray_security", "v2ray_network", "v2ray_headtype_tcp", "v2ray_headtype_kcp", "v2ray_serviceName", "v2ray_network_path", "v2ray_xhttp_mode", "v2ray_xhttp_extra", "v2ray_network_host", "v2ray_network_tlshost" ,"trojan_sni", "trojan_binary", "trojan_network", "v2ray_network_flow", "v2ray_network_security", "v2ray_mux_concurrency", "v2ray_json", "v2ray_use_json", "v2ray_mux_enable","allowinsecure","fragment","fingerprint", "xray_publicKey","xray_shortId","kind","lb_strategy","lb_members"];
		for (var i = 0; i < params.length; i++) {
			var ofield = p + "_" + params[i] + "_" + field;
			if (typeof db_xraylite[p + "_name_" + field] == "undefined") {
				obj[params[i]] = '';
			}else{
				obj[params[i]] = db_xraylite[ofield];
			}
		}
		if (obj != null) {
			var node_i = parseInt(field);
			if (node_i > node_global_max) {
				node_global_max = node_i;
			}
			obj["node"] = field;
			confs[field] = obj;
		}
	}
	//console.log(confs)
	return confs;
}

function loadBasicOptions(confs) {
	var option = $("#xraylite_conf_node");
	var option2 = $("#xraylite_conf_test_node");

	option.find('option').remove().end();
	option2.find('option').remove().end();

	option2.append($("<option>", {
		value: 0,
		text: "全部节点"
	}));
	for (var field in confs) {
		var c = confs[field];
		// 节点前缀：负载均衡单独标记；Trojan 系按 trojan_binary，其它按 v2ray_protocol（vless/vmess）
		var proto_tag = (c["kind"] == "lb") ? "负载均衡" : (c["trojan_binary"] ? c["trojan_binary"] : (String(c["v2ray_protocol"]).toUpperCase() || "Xray"));
		if (c.group) {
			option.append($("<option>", {
				value: field,
				text: "【" + proto_tag + "】" + c.group + " - " + c.name
			}));
		} else {
			option.append($("<option>", {
				value: field,
				text: "【" + proto_tag + "】" + c.name
			}));
		}

		if (c["kind"] != "lb") {
			option2.append($("<option>", {
				value: field,
				text: c.name
			}));
		}
	}
	if (node_global_max > 0) {
		var node_sel = "1";
		if (typeof db_xraylite.xraylite_conf_node != "undefined") {
			node_sel = db_xraylite.xraylite_conf_node;
		}
		option.val(node_sel);
		xl_node_sel();
	}else{
		xl_node_sel("1");
	}
}

function loadAllConfigs() {
	confs = getAllConfigs();
	loadBasicOptions(confs);
}

function updateSs_node_listView() {
	$.ajax({
		url: '/dbconf?p=xraylite',
		dataType: 'html',
		error: function(xhr) {},
		success: function(response) {
			$.globalEval(response);
			loadAllConfigs();
		}
	});
}

function Add_profile() { //点击节点页面内添加节点动作
	checkTime = 2001; //停止节点页面刷新
	tabclickhandler(3); //默认显示添加 V2Ray 节点
	E("xraylite_node_table_name").value = "";
	E("xraylite_node_table_server").value = "";
	E("xraylite_node_table_port").value = "";
	E("xraylite_node_table_password").value = "";
	E("xraylite_node_table_v2ray_uuid").value = "";
	E("xraylite_node_table_v2ray_alterid").value = "";
	E("xraylite_node_table_v2ray_network").value = "tcp";
	E("xraylite_node_table_v2ray_json").value = "";
	E("xraylite_node_table_v2ray_serviceName").value = "";
	E("xraylite_node_table_v2ray_network_path").value = "";
	E("xraylite_node_table_v2ray_xhttp_mode").value = "auto";
	E("xraylite_node_table_v2ray_xhttp_extra").value = "";
	E("xraylite_node_table_v2ray_network_flow").value = "";
	E("xraylite_node_table_v2ray_network_tlshost").value = "";
	E("xraylite_node_table_xray_publicKey").value = "";
	E("xraylite_node_table_xray_shortId").value = "";
	E("xraylite_node_table_trojan_sni").value = "";
	E("xraylite_node_table_trojan_binary").value = "Trojan";
	E("xraylite_node_table_trojan_network").value = "0";
	E("xraylite_node_table_fingerprint").value = "";
	E("xraylite_node_table_v2ray_network_security").value = "none";
	E("xraylite_node_table_v2ray_headtype_tcp").value = "none";
	E("v2rayTitle").style.display = "";
	E("trojanTitle").style.display = "";
	E("lbTitle").style.display = "";
	E("add_node").style.display = "";
	E("edit_node").style.display = "none";
	E("continue_add").style.display = "";
	E("xraylite_node_table_v2ray_protocol").value = "vmess";
	$("#vpnc_settings").fadeIn(200);
	$("#use_uuid_off").text("用户id（id）");
	$("#v2rayTitle").html("添加V2Ray配置");
	$("#xraylite_node_table_v2ray_use_json").prop("checked",false);
	$("#xraylite_node_table_v2ray_mux_enable").prop("checked",false);
	$("#xraylite_node_table_allowinsecure").prop("checked",false);
	$("#xraylite_node_table_fragment").prop("checked",false);
	$("#continue_add_box").prop("checked",false);
	E("xraylite_node_table_v2ray_mux_concurrency").value = "";
	$("#trojanTitle").html("添加Trojan配置");
	lb_form_initialized = false;
	if (E("lbTitle")) {
		E("lbTitle").className = "vpnClientTitle_td_unclick";
		E("lbTitle").innerHTML = "添加负载均衡";
	}
	if (E("xl_lb_form")) E("xl_lb_form").style.display = "none";
	if (E("xl_node_form_table")) E("xl_node_form_table").style.display = "";
	if (E("lb_save_btn")) E("lb_save_btn").style.display = "none";
}

function cancel_add_rule() { //点击添加节点面板上的返回
	E("vpnc_settings").style.display = "none";
	lb_form_initialized = false;
}

var save_flag = ""; //type of Saving profile
var NODE_DLG_ROWS = ["v2ray_use_json_tr", "xl_name_support_tr", "xl_server_support_tr", "xl_port_support_tr", "xl_passwd_support_tr",
	"v2ray_protocol_tr", "trojan_binary_tr", "v2ray_uuid_tr", "v2ray_alterid_tr", "v2ray_security_tr", "v2ray_network_tr",
	"v2ray_headtype_tcp_tr", "v2ray_headtype_kcp_tr", "v2ray_network_host_tr", "v2ray_serviceName_tr", "v2ray_network_path_tr",
	"v2ray_xhttp_mode_tr", "v2ray_xhttp_extra_tr", "v2ray_network_security_tr", "v2ray_network_flow_tr", "v2ray_network_tlshost_tr",
	"xray_publicKey_tr", "xray_shortId_tr", "trojan_sni_tr", "trojan_network_tr", "fingerprint_tr",
	"allowinsecure_tr", "fragment_tr", "v2ray_mux_enable_tr", "v2ray_mux_concurrency_tr", "v2ray_json_tr"];

function tabclickhandler(_type) {
	// 添加节点面板支持 V2Ray(VLESS/VMess)、Trojan 与负载均衡节点
	var i;
	E('v2rayTitle').className = "vpnClientTitle_td_unclick";
	E('trojanTitle').className = "vpnClientTitle_td_unclick";
	if (E('lbTitle')) {
		E('lbTitle').className = "vpnClientTitle_td_unclick";
		E('lbTitle').innerHTML = "添加负载均衡";
	}
	E('xl_lb_form').style.display = "none";
	E('xl_node_form_table').style.display = "";
	E('lb_save_btn').style.display = "none";
	for (i = 0; i < NODE_DLG_ROWS.length; i++) {
		E(NODE_DLG_ROWS[i]).style.display = "none";
	}

	if (_type == 5) {
		// ===== 添加负载均衡节点 =====
		save_flag = "lb";
		E("vpnc_type").value = "lb";
		E('lbTitle').className = "vpnClientTitle_td_click";
		E('lbTitle').innerHTML = "添加负载均衡";
		E('xl_node_form_table').style.display = "none";
		E('xl_lb_form').style.display = "";
		E("cancelBtn").style.display = "";
		E("add_node").style.display = "none";
		E("edit_node").style.display = "none";
		E("continue_add").style.display = "none";
		E("lb_save_btn").style.display = "";
		E("lb_save_btn").value = "添加";
		return save_flag;
	}

	if (_type == 4) {
		// ===== Trojan / Trojan-Go =====
		save_flag = "trojan";
		E("vpnc_type").value = "trojan";
		E('trojanTitle').className = "vpnClientTitle_td_click";
		// 别名、地址、端口、密码（与 V2Ray 面板共用）
		E('xl_name_support_tr').style.display = "";
		E('xl_server_support_tr').style.display = "";
		E('xl_port_support_tr').style.display = "";
		E('xl_passwd_support_tr').style.display = "";
		E('trojan_binary_tr').style.display = "";
		E('trojan_sni_tr').style.display = "";

		var trojan_binary_off = E("xraylite_node_table_trojan_binary").value;
		var trojango_on = trojan_binary_off == "Trojan-Go";
		if (trojango_on) {
			// Trojan-Go：支持 ws 传输与 mux
			E('v2ray_mux_enable_tr').style.display = "";
			E('v2ray_mux_concurrency_tr').style.display = "";
			showhide("v2ray_mux_concurrency_tr", E("xraylite_node_table_v2ray_mux_enable").checked);
			showhide("trojan_network_tr", true);
			showhide("fingerprint_tr", true);
			var trojan_ws_on = E("xraylite_node_table_trojan_network").value == "1";
			showhide("v2ray_network_host_tr", trojan_ws_on);
			showhide("v2ray_network_path_tr", trojan_ws_on);
		} else {
			E('allowinsecure_tr').style.display = "";
			E('fragment_tr').style.display = "";
		}
	} else {
		// ===== V2Ray（VLESS / VMess）=====
		save_flag = "v2ray";
		E("vpnc_type").value = "v2ray";
		E('v2rayTitle').className = "vpnClientTitle_td_click";
		E('v2ray_use_json_tr').style.display = "";
		E('xl_name_support_tr').style.display = "";

		if (E("xraylite_node_table_v2ray_use_json").checked) {
			// 直接粘贴 json 配置
			E('v2ray_json_tr').style.display = "";
		} else {
			E('xl_server_support_tr').style.display = "";
			E('xl_port_support_tr').style.display = "";
			E('v2ray_protocol_tr').style.display = "";
			E('v2ray_uuid_tr').style.display = "";
			E('v2ray_alterid_tr').style.display = "";
			E('v2ray_security_tr').style.display = "";
			E('v2ray_network_tr').style.display = "";
			E('v2ray_mux_enable_tr').style.display = "";
			E('allowinsecure_tr').style.display = "";
			E('fragment_tr').style.display = "";

			var vt_net = E("xraylite_node_table_v2ray_network").value;
			var vt_sec = E("xraylite_node_table_v2ray_network_security").value;
			var vt_proto = E("xraylite_node_table_v2ray_protocol").value;
			var http_on = vt_net == "tcp" && E("xraylite_node_table_v2ray_headtype_tcp").value == "http";
			var tls_on = vt_sec == "tls";
			var reality_on = vt_proto == "vless" && vt_sec == "reality";
			var vision_on = vt_proto == "vless" && vt_net == "tcp" && (tls_on || reality_on);

			showhide("v2ray_headtype_tcp_tr", vt_net == "tcp");
			showhide("v2ray_headtype_kcp_tr", vt_net == "kcp");
			showhide("v2ray_serviceName_tr", vt_net == "grpc");
			showhide("v2ray_network_host_tr", vt_net == "ws" || vt_net == "h2" || vt_net == "xhttp" || http_on);
			showhide("v2ray_network_path_tr", vt_net == "ws" || vt_net == "h2" || vt_net == "xhttp" || vt_net == "kcp");
			showhide("v2ray_xhttp_mode_tr", vt_net == "xhttp");
			showhide("v2ray_xhttp_extra_tr", vt_net == "xhttp");
			showhide("v2ray_network_tlshost_tr", tls_on || reality_on);
			showhide("xray_publicKey_tr", reality_on);
			showhide("xray_shortId_tr", reality_on);
			showhide("v2ray_network_flow_tr", vision_on || reality_on);
			showhide("vision_flow_opt", vision_on || reality_on);
			showhide("allowinsecure_tr", tls_on);
			showhide("v2ray_mux_concurrency_tr", E("xraylite_node_table_v2ray_mux_enable").checked);
			showhide("v2ray_alterid_tr", vt_proto == "vmess");
			showhide("fingerprint_tr", true);
		}
	}
	return save_flag;
}

function add_xl_node_conf(flag) { //点击添加按钮动作
	var ns = {};
	var p = "xraylite_conf";
	node_global_max += 1;
	var params4_1 = ["name", "server", "port", "v2ray_uuid", "v2ray_alterid", "v2ray_protocol", "v2ray_security", "v2ray_network", "v2ray_headtype_tcp", "v2ray_headtype_kcp", "v2ray_serviceName", "v2ray_network_path", "v2ray_xhttp_mode", "v2ray_xhttp_extra", "v2ray_network_host", "v2ray_network_tlshost", "v2ray_network_flow", "v2ray_network_security", "v2ray_mux_concurrency","fingerprint","xray_publicKey", "xray_shortId"]; //for v2ray
	var params4_2 = ["v2ray_use_json", "v2ray_mux_enable","allowinsecure","fragment"]; //for v2ray
	var paramsTrojan = ["name", "server", "port","v2ray_network_path", "v2ray_xhttp_mode", "v2ray_xhttp_extra", "v2ray_network_host","trojan_sni","trojan_binary","trojan_network","allowinsecure","v2ray_mux_concurrency","fingerprint"]; //for trojan
	
	if(!$.trim($('#xraylite_node_table_name').val())){
		alert("节点名不能为空！！");
		return false;
	}
	//for-trojan
/**	if($.trim($('#xraylite_node_table_v2ray_protocol').val())=="trojan"){
		if($.trim($('#xraylite_node_table_v2ray_network_security').val())=="none"){
			//alert("trojan必须填写[底层传输安全],如不清楚,默认请选择tls")
			E('xraylite_node_table_v2ray_network_security').value="tls"
		}
	}
**/	
	if (flag == 'v2ray') {
		//normal value
		for (var i = 0; i < params4_1.length; i++) {
			ns[p + "_" + params4_1[i] + "_" + node_global_max] = $.trim($('#xraylite_node_table' + "_" + params4_1[i]).val());
		}
		//checkbox value
		for (var i = 0; i < params4_2.length; i++) {
			ns[p + "_" + params4_2[i] + "_" + node_global_max] = E(("xraylite_node_table_" + params4_2[i])).checked ? '1' : '0';
		}
		//获取trojan
		/**if(ns[p+"_"+"v2ray_protocol"+ "_" + node_global_max]=="trojan"){
			if(ns[p+"_"+"v2ray_network_security"+ "_" + node_global_max]=="none"){
				alert("trojan必须填写[底层传输安全],如不清楚,默认请选择tls")
				return false
			}
		}**/
		//base64 value
		if($("#xraylite_node_table_v2ray_json").val()){
			if(E('xraylite_node_table_v2ray_json').value.indexOf("vmess://") != -1){
				var vmexl_node = JSON.parse(Base64.decode(E('xraylite_node_table_v2ray_json').value.split("//")[1]));
				console.log("use v2ray vmess://")
				console.log(vmexl_node)
				ns[p + "_server_" + node_global_max] = vmexl_node.add;
				ns[p + "_port_" + node_global_max] = vmexl_node.port;
				ns[p + "_v2ray_uuid_" + node_global_max] = vmexl_node.id;
				ns[p + "_v2ray_security_" + node_global_max] = "auto";
				ns[p + "_v2ray_alterid_" + node_global_max] = vmexl_node.aid;
				ns[p + "_v2ray_protocol_" + node_global_max] = "vmess";
				ns[p + "_v2ray_network_" + node_global_max] = vmexl_node.net;
				if(vmexl_node.net == "tcp"){
					ns[p + "_v2ray_headtype_tcp_" + node_global_max] = vmexl_node.type;
				}else if(vmexl_node.net == "kcp"){
					ns[p + "_v2ray_headtype_kcp_" + node_global_max] = vmexl_node.type;
				}
				ns[p + "_v2ray_network_host_" + node_global_max] = vmexl_node.host;
				ns[p + "_v2ray_network_tlshost_" + node_global_max] = vmexl_node.tlshost;
				ns[p + "_v2ray_network_flow_" + node_global_max] = vmexl_node.flow;
				ns[p + "_v2ray_network_path_" + node_global_max] = vmexl_node.path;
				if(vmexl_node.tls == "tls"){
					ns[p + "_v2ray_network_security_" + node_global_max] = "tls";
				}else{
					ns[p + "_v2ray_network_security_" + node_global_max] = "none";
				}	
				ns[p + "_allowinsecure_" + node_global_max] = 1;
				ns[p + "_v2ray_mux_enable_" + node_global_max] = 1;
				ns[p + "_v2ray_mux_concurrency_" + node_global_max] = 8;
				ns[p + "_v2ray_use_json_" + node_global_max] = 0;
				ns[p + "_v2ray_json_" + node_global_max] = "";
			}else{
				if (E("xraylite_node_table_v2ray_use_json").checked == true){
					if(isJSON(E('xraylite_node_table_v2ray_json').value)){
						if(E('xraylite_node_table_v2ray_json').value.indexOf("outbound") != -1){
							ns[p + "_v2ray_json_" + node_global_max] = Base64.encode(pack_js(E('xraylite_node_table_v2ray_json').value));
						}else{
							alert("错误！你的json配置文件有误！\n正确格式请参考:https://www.v2ray.com/chapter_02/01_overview.html");
							return false;
						}
					}else{
						alert("错误！检测到你输入的v2ray配置不是标准json格式！");
						return false;
					}
				}
			}
		}
		ns[p + "_type_" + node_global_max] = "3";
	}else if(flag == 'trojan') {
        for (var i = 0; i < paramsTrojan.length; i++) {
            ns[p + "_" + paramsTrojan[i] + "_" + node_global_max] = $('#xraylite_node_table' + "_" + paramsTrojan[i]).val();
        }
		//checkbox value
		for (var i = 1; i < params4_2.length; i++) {
			ns[p + "_" + params4_2[i] + "_" + node_global_max] = E(("xraylite_node_table_" + params4_2[i])).checked ? '1' : '0';
		}
        ns[p + "_password_" + node_global_max] = Base64.encode($("#xraylite_node_table_password").val());
        ns[p + "_type_" + node_global_max] = "4";
    }
	$.ajax({
		url: '/applydb.cgi?p=xraylite_conf',
		contentType: "application/x-www-form-urlencoded",
		dataType: 'text',
		data: $.param(ns),
		success: function(response) {
			refresh_table();
			//尝试将table拉动到最下方
			E("xraylite_node_table_server").value = "";
			if ((E("continue_add_box").checked) == false) { //不选择连续添加的时候，清空其他数据
				E("xraylite_node_table_name").value = "";
				E("xraylite_node_table_port").value = "";
				E("xraylite_node_table_password").value = "";
																															E("xraylite_node_table_v2ray_uuid").value = "";
				E("xraylite_node_table_v2ray_alterid").value = "";
				E("xraylite_node_table_v2ray_protocol").value = "vmess";
				E("xraylite_node_table_v2ray_json").value = "";	
				E("xraylite_node_table_trojan_binary").value = "Trojan";		
				E("xraylite_node_table_trojan_network").value = "0";		
				E("xraylite_node_table_trojan_sni").value = "";	
				E("xraylite_node_table_v2ray_network_tlshost").value = ""; 
				E("xraylite_node_table_v2ray_network_flow").value = "";
				$("#xraylite_node_table_allowinsecure").prop("checked", false);
				$("#xraylite_node_table_fragment").prop("checked", false);
				$("#xraylite_node_table_v2ray_mux_enable").prop("checked", false);
				E("xraylite_node_table_fingerprint").value = "";	
				E("xraylite_node_table_xray_publicKey").value = "";
				E("xraylite_node_table_xray_shortId").value = "";				
				cancel_add_rule();
			}
		}
	});
}

function refresh_table() {
	$.ajax({
		url: '/dbconf?p=xraylite',
		dataType: 'html',
		error: function(xhr) {},
		success: function(response) {
			$.globalEval(response);
			$("#xl_node_list_table_main").find("tr:gt(0)").remove();
			$('#xl_node_list_table_main tr:last').after(refresh_html());
		}
	});
}

// 节点按钮颜色：按协议区分
function node_btn_color(c) {
	if (c["trojan_binary"] == "Trojan") return "#e2c628";
	if (c["trojan_binary"] == "Trojan-Go") return "#FF5733";
	if (c["v2ray_protocol"] == "vless") return "#3c45f6";
	return "#9900CC";
}

function refresh_html() {
	browser_compatibility1();
	confs = getAllConfigs();
	var n = 0;
	for (var i in confs) {
		n++;
	} //获取节点的数目
	if (n > 13.5) { //当节点数目大于13个的时候，显示为overflow，节点可以滚动
		$("#xl_node_list_table_th")[0].style.top = '';
		$("#xl_node_list_table_td")[0].style.top = '';
		$("#xl_node_list_table_btn")[0].style.top = '';
		$("#xl_node_list_table_th")[0].style.display = '';
		$("#xl_node_list_table_th")[0].style.width = '748px';
		$("#xl_node_list_table_th")[0].style.position = '';
		$("#xl_node_list_table_td")[0].style.width = '749px';
		$("#xl_node_list_table_td")[0].style.height = '520px';
		$("#xl_node_list_table_td")[0].style.overflow = 'hidden';
		$("#xl_node_list_table_td")[0].style.position = '';
		$("#hide_when_folw")[0].style.display = 'none'
		$("#xl_node_list_table_main")[0].style["width"] = '748px';
		$("#xl_node_list_table_main")[0].style["height"] = '520px';
		$("#xl_node_list_table_main")[0].style["overflow-x"] = 'hidden';
		$("#xl_node_list_table_main")[0].style["overflow-y"] = 'scroll';
		$("#xl_node_list_table_main")[0].style["padding-right"] = '30px';
		$("#xl_node_list_table_btn")[0].style.width = '748px';
		$("#xl_node_list_table_btn")[0].style.position = '';
		$("#xl_node_list_table_btn")[0].style.margin = '5px 0px 0px 0px';
	} else { //当节点数量小于等于13个的是否，显示为absolute，节点不可滚动
		$("#xl_node_list_table_th")[0].style.top = '';
		$("#xl_node_list_table_td")[0].style.top = '';
		$("#xl_node_list_table_btn")[0].style.top = '';
		$("#xl_node_list_table_th")[0].style.display = 'none';
		$("#xl_node_list_table_td")[0].style.width = '748px';
		$("#xl_node_list_table_td")[0].style.height = '';
		$("#xl_node_list_table_td")[0].style.overflow = '';
		$("#xl_node_list_table_td")[0].style.position = '';
		$("#xl_node_list_table_main")[0].style["height"] = '';
		$("#xl_node_list_table_main")[0].style["overflow-x"] = '';
		$("#xl_node_list_table_main")[0].style["overflow-y"] = '';
		$("#xl_node_list_table_main")[0].style["padding-right"] = '';
		$("#hide_when_folw")[0].style.display = ''
		$("#xl_node_list_table_btn")[0].style.position = '';
		$("#xl_node_list_table_btn")[0].style.margin = '5px 0px 0px 0px';
	}
	var html = '';
	for (var field in confs) {
		var c = confs[field];
		html = html + '<tr style="height:40px">';
		var is_lb = (c["kind"] == "lb");
		var lb_n = is_lb ? String(c["lb_members"] || "").split(",").filter(function(x){ return x; }).length : 0;
		html = html + '<td style="width:150px;text-align:left;" id="xl_node_name_' + c["node"] + '">' + c["name"] + '</td>';
		html = html + '<td style="width:120px;text-align:left;" id="xl_node_server_' + c["node"] + '"> ' + (is_lb ? 'lb-' + c["node"] + '（' + lb_n + ' 节点）' : c["server"]) + '</td>';
		html = html + '<td id="xl_node_port_' + c["node"] + '" style="width:61px;">' + c["port"] + '</td>';
		html = html + '<td id="xl_node_webtest_' + c["node"] + '" style="width:86px;text-align:center;">' + c["webtest"] + '</td>';
		html = html + '<td style="width:33px;">'
		html = html + '<input style="margin:-2px 0px -4px -2px;" id="dd_node_' + c["node"] + '" class="edit_btn" type="button" onclick="return edit_conf_table(this);" value="">'
		html = html + '</td>';
		html = html + '<td style="width:33px;">'
		if ((c["node"]) == db_xraylite["xraylite_conf_node"] && db_xraylite["xraylite_basic_enable"] =="1") {
			html = html + '<input style="margin:-2px 0px -4px -2px;" id="td_node_' + c["node"] + '" class="remove_btn" type="button" onclick="remove_running_node(this);" value="">'
		} else {
			html = html + '<input style="margin:-2px 0px -4px -2px;" id="td_node_' + c["node"] + '" class="remove_btn" type="button" onclick="return remove_conf_table(this);" value="">'
		}
		html = html + '</td>';
		html = html + '<td style="width:65px;">'
		var _run_fn = "apply_this_xl_node";
		var _run_txt = "应用";
		if ((c["node"]) == db_xraylite["xraylite_conf_node"] && db_xraylite["xraylite_basic_enable"] == "1") {
			_run_fn = "apply_Running_node";
			_run_txt = "运行中";
		}
		html = html + '<input id="apply_xl_node_' + c["node"] + '" type="button" class="xl_btn" style="color:' + node_btn_color(c) + ';width:66px;cursor:pointer;" onclick="' + _run_fn + '(this);" value="' + _run_txt + '">'
		html = html + '</td>';
		html = html + '</tr>';
	}
	return html;
}
var node_nu;

function apply_Running_node() {
	alert("这个节点正在运行，你要干嘛？")
	return false;
}

function remove_running_node() {
	alert("这个节点正在运行，无法删除！")
	return false;
}

function apply_this_xl_node(s) { //应用此节点
	$('.show-btn1').addClass('active');
	$('.show-btn1_1').removeClass('active');
	cancel_add_rule(); //隐藏节点编辑面板
	E("tablets").style.display = "";
	E("tablet_1").style.display = "";
	E("apply_button").style.display = "";
	E("xl_node_list_table_th").style.display = "none";
	E("xl_node_list_table_td").style.display = "none";
	E("xl_node_list_table_btn").style.display = "none";
	confs = getAllConfigs();
	var option = $("#xraylite_conf_node");
	option.find('option').remove().end();
	for (var field in confs) {
		var c = confs[field];
		var proto_tag = (c["kind"] == "lb") ? "负载均衡" : (c["trojan_binary"] ? c["trojan_binary"] : (String(c["v2ray_protocol"]).toUpperCase() || "Xray"));
		option.append($("<option>", {
			value: field,
			text: "【" + proto_tag + "】" + c.name
		}));
	}
	
	if (node_global_max > 0) {
		var node_sel = "1";
		if (typeof db_xraylite.xraylite_conf_node != "undefined") {
			node_sel = db_xraylite.xraylite_conf_node;
		}
		option.val(node_sel);
	}

	checkTime = 2001; //停止节点页面刷新
	//xl_node_info_return();
	var node = $(s).attr("id");
	var nodes = node.split("_");
	node = nodes[nodes.length - 1];
	var node_sel = node;
	var obj = xl_conf_node2obj(node_sel);
	E("xraylite_conf_node").value = node;
	update_xl_ui(obj);
	verifyFields();
	setTimeout("save();", 500);
}

var LB_STRATEGIES = ["leastPing", "roundRobin", "random"];
var lb_form_initialized = false;

function lbCandidateNodes() {
	var all = getAllConfigs();
	var out = [];
	for (var f in all) {
		var c = all[f];
		if (c.kind == "lb") continue;
		var tb = String(c.trojan_binary || "");
		var ty4 = (db_xraylite["xraylite_conf_type_" + f] == "4") || tb != "";
		var isTrojan = ty4 && tb.indexOf("Trojan-Go") < 0;
		var isVless = !ty4 && String(c.v2ray_protocol || "").toLowerCase() == "vless" && db_xraylite["xraylite_conf_v2ray_use_json_" + f] != "1";
		if ((isTrojan || isVless) && db_xraylite["xraylite_conf_server_" + f] && db_xraylite["xraylite_conf_port_" + f]) {
			out.push({id: f, name: c.name, proto: isTrojan ? "Trojan" : "VLESS"});
		}
	}
	return out;
}

function lbCandidatesValid() {
	var valid = {}, cands = lbCandidateNodes();
	for (var i = 0; i < cands.length; i++) valid[cands[i].id] = 1;
	return valid;
}

function renderLbMembers(boxSel, cls, cur, extraAttrs) {
	var box = $(boxSel);
	box.empty();
	var cands = lbCandidateNodes();
	var avail = {};
	for (var i = 0; i < cands.length; i++) {
		var c = cands[i];
		avail[c.id] = 1;
		box.append('<label style="display:inline-block;width:48%;margin:2px 0;"><input type="checkbox" class="' + cls + '" value="' + c.id + '"' + (cur.indexOf(c.id) >= 0 ? ' checked' : '') + (extraAttrs || '') + '/> <font color="' + (c.proto == "Trojan" ? "#e2c628" : "#6fa8ff") + '">[' + c.proto + ']</font> ' + c.name + '</label>');
	}
	if (!cands.length) box.append('<div style="color:#FF9900;">当前没有可用的 VLESS / Trojan 成员节点，请先添加至少 2 个节点。</div>');
	for (var j = 0; j < cur.length; j++) {
		if (cur[j] && !avail[cur[j]]) box.append('<div style="color:#FF9900;width:100%;">原成员节点 ' + cur[j] + ' 已失效或不受支持，请取消后重新勾选。</div>');
	}
}

function collectLbMembers(cls) {
	var out = [];
	$("input." + cls + ":checked").each(function(){ out.push($(this).val()); });
	if (out.length < 2 || out.length > 8) { alert("请选择 2-8 个成员节点！"); return null; }
	var valid = lbCandidatesValid();
	var dup = {};
	for (var i = 0; i < out.length; i++) {
		if (dup[out[i]] || !valid[out[i]]) { alert("成员节点无效或重复！"); return null; }
		dup[out[i]] = 1;
	}
	return out;
}

function initLbForm() {
	var all = getAllConfigs();
	var mx = 0;
	for (var f in all) { var n = parseInt(f); if (!isNaN(n) && n > mx) mx = n; }
	if (mx + 1 > node_global_max) node_global_max = mx + 1;
	renderLbMembers("#xl_lb_members", "xl_lb_member", []);
	$("#xl_lb_name").val(String(mx + 1));
	$("#xl_lb_strategy").val("leastPing");
	lb_form_initialized = true;
	return mx;
}

function lbTabClick() {
	if (!lb_form_initialized) initLbForm();
	tabclickhandler(5);
}

function openLbDialog(id) {
	var all = getAllConfigs();
	var c = all[id];
	if (!c || c.kind != "lb") { alert("该节点不是负载均衡节点！"); return; }
	var members0 = String(db_xraylite["xraylite_conf_lb_members_" + id] || "").split(",").filter(function(x){ return x; });
	renderLbMembers("#xl_lb_dlg_members", "xl_lb_dlg_member", members0);
	$("#xl_lb_dlg_id").val(id);
	$("#xl_lb_dlg_name").val(String(db_xraylite["xraylite_conf_name_" + id] || "").replace(/^负载均衡-/, ""));
	var st = db_xraylite["xraylite_conf_lb_strategy_" + id] || "leastPing";
	if (LB_STRATEGIES.indexOf(st) < 0) st = "leastPing";
	$("#xl_lb_dlg_strategy").val(st);
	$("#xl_lb_dialog").show();
}

function substLbNode(nid, name, strategy, members_s, done) {
	var oldStrategy = String(db_xraylite["xraylite_conf_lb_strategy_" + nid] || "");
	var oldMembers = String(db_xraylite["xraylite_conf_lb_members_" + nid] || "");
	var ns = {};
	ns["xraylite_conf_name_" + nid] = name;
	ns["xraylite_conf_kind_" + nid] = "lb";
	ns["xraylite_conf_lb_strategy_" + nid] = strategy;
	ns["xraylite_conf_lb_members_" + nid] = members_s;
	ns["xraylite_conf_type_" + nid] = "3";
	$.ajax({
		url: '/applydb.cgi?p=xraylite_conf',
		contentType: "application/x-www-form-urlencoded",
		dataType: "text",
		data: $.param(ns),
		success: function() {
			var active = String(db_xraylite["xraylite_conf_node"] || "") == String(nid);
			if (active && (oldStrategy != strategy || oldMembers != members_s || String(db_xraylite["xraylite_basic_kind"] || "") != "lb" || String(db_xraylite["xraylite_basic_lb_strategy"] || "") != strategy || String(db_xraylite["xraylite_basic_lb_members"] || "") != members_s)) {
				push_data({
					"xraylite_basic_kind": "lb",
					"xraylite_basic_lb_strategy": strategy,
					"xraylite_basic_lb_members": members_s,
					"SystemCmd": "xraylite_start.sh",
					"action_mode": " Refresh ",
					"current_page": "Module_xraylite.asp"
				});
				setTimeout("refresh_table()", 800);
			} else {
				refresh_table();
			}
			if (done) done();
		},
		error: function(){ alert("保存失败！"); }
	});
}

function saveLbDialog() {
	var id = $("#xl_lb_dlg_id").val();
	if (!id) return;
	var suffix = $.trim($("#xl_lb_dlg_name").val());
	if (!suffix) { alert("节点名称不能为空！"); return; }
	var name = "负载均衡-" + suffix;
	if (name.length > 96) { alert("名称长度需在 1-91 个字符之间！"); return; }
	var strategy = $("#xl_lb_dlg_strategy").val();
	if (LB_STRATEGIES.indexOf(strategy) < 0) { alert("不支持的调度策略！"); return; }
	var members = collectLbMembers("xl_lb_dlg_member");
	if (!members) return;
	substLbNode(id, name, strategy, members.join(","), function(){
		$("#xl_lb_dialog").hide();
	});
}

function saveLbNode() {
	var suffix = $.trim($("#xl_lb_name").val());
	if (!suffix) { alert("节点名称不能为空！"); return; }
	var name = "负载均衡-" + suffix;
	if (name.length > 96) { alert("名称长度需在 1-91 个字符之间！"); return; }
	var strategy = $("#xl_lb_strategy").val();
	if (LB_STRATEGIES.indexOf(strategy) < 0) { alert("不支持的调度策略！"); return; }
	var members = collectLbMembers("xl_lb_member");
	if (!members) return;
	var all = getAllConfigs(); var mx = 0;
	for (var f in all) { var n = parseInt(f); if (!isNaN(n) && n > mx) mx = n; }
	var nid = String(mx + 1);
	if (mx + 1 > node_global_max) node_global_max = mx + 1;
	substLbNode(nid, name, strategy, members.join(","), function(){
		E("vpnc_settings").style.display = "none";
		lb_form_initialized = false;
	});
}

function remove_conf_table(o) { //删除节点功能
	var id = $(o).attr("id");
	var ids = id.split("_");
	var p = "xraylite_conf";
	// 被负载均衡节点引用的成员不可删除
	for (var f in db_xraylite) {
		if (f.indexOf("xraylite_conf_lb_members_") === 0 && String(db_xraylite[f]).split(",").indexOf(ids[ids.length - 1]) >= 0) {
			alert("该节点正被负载均衡节点使用，请先编辑或删除对应的负载均衡节点！");
			return false;
		}
	}
	id = ids[ids.length - 1];
	var ns = {};
	var params = ["name", "server", "server_ip", "port", "password", "ping", "webtest", "group", "kind", "lb_strategy", "lb_members", "v2ray_uuid", "v2ray_alterid", "v2ray_protocol", "v2ray_security", "v2ray_network", "v2ray_headtype_tcp", "v2ray_headtype_kcp","v2ray_serviceName","v2ray_network_path", "v2ray_xhttp_mode", "v2ray_xhttp_extra", "v2ray_network_host", "v2ray_network_tlshost","v2ray_network_flow", "v2ray_network_security", "v2ray_mux_concurrency", "v2ray_json", "v2ray_use_json", "v2ray_mux_enable","allowinsecure","fragment", "type","trojan_sni","trojan_binary", "trojan_network","fingerprint","xray_publicKey", "xray_shortId"];
	for (var i = 0; i < params.length; i++) {
		ns[p + "_" + params[i] + "_" + id] = "";
	}
	$.ajax({
		url: '/applydb.cgi?use_rm=1&p=xraylite_conf',
		contentType: "application/x-www-form-urlencoded",
		dataType: 'text',
		data: $.param(ns),
		error: function(xhr) {
			console.log("error in posting config of table");
		},
		success: function(response) {
			refresh_table();
		}
	});
}

function edit_conf_table(o) { //编辑节点功能，显示编辑面板
	var id = $(o).attr("id");
	var ids = id.split("_");
	var p = "xraylite_conf";
	confs = getAllConfigs();
	id = ids[ids.length - 1];
	var c = confs[id];
	if (c && c.kind == "lb") { openLbDialog(id); return; }
	var params1_base64 = ["password"];
	var params1_check = ["v2ray_use_json", "v2ray_mux_enable","allowinsecure","fragment"];
	var params1_input = ["name", "server", "port", "v2ray_uuid", "v2ray_alterid", "v2ray_protocol", "v2ray_security", "v2ray_network", "v2ray_headtype_tcp", "v2ray_headtype_kcp","v2ray_serviceName", "v2ray_network_path", "v2ray_xhttp_mode", "v2ray_xhttp_extra", "v2ray_network_host", "v2ray_network_tlshost", "v2ray_network_flow", "v2ray_network_security", "v2ray_mux_concurrency", "trojan_sni", "fingerprint", "xray_publicKey", "xray_shortId"];
	if(c["v2ray_json"]){
		E("xraylite_node_table_v2ray_json").value = do_js_beautify(Base64.decode(c["v2ray_json"]));
	}
	for (var i = 0; i < params1_base64.length; i++) {
		if(c[params1_base64[i]]){
			E("xraylite_node_table_" + params1_base64[i]).value = Base64.decode(c[params1_base64[i]]);
		}
	}
// First reset all checkboxes to unchecked
for (var i = 0; i < params1_check.length; i++) {
    var checkbox = E("xraylite_node_table_" + params1_check[i]);
    if (checkbox) {
        checkbox.checked = false;  // Reset to unchecked
    }
}

// Then set checkbox states based on values
for (var i = 0; i < params1_check.length; i++) {
    if (c[params1_check[i]]) {
        var checkbox = E("xraylite_node_table_" + params1_check[i]);
        if (checkbox) {
            checkbox.checked = c[params1_check[i]] == "1";
        }
    }
}
// First clear all inputs
for (var i = 0; i < params1_input.length; i++) {
    E("xraylite_node_table_" + params1_input[i]).value = "";
}

// Then set values from data
for (var i = 0; i < params1_input.length; i++) {
    if(c[params1_input[i]]){
        E("xraylite_node_table_" + params1_input[i]).value = c[params1_input[i]];
    }
}
	//编辑时恢复文字
	protocol_change_off(c["v2ray_protocol"])
	trojan_change_off(c["trojan_binary"])
	network_change_off(c["trojan_network"])
	flow_change_off(c["v2ray_network"])
	reality_change_off(c["v2ray_network_security"])
	E("cancelBtn").style.display = "";
	E("add_node").style.display = "none";
	E("edit_node").style.display = "";
	E("continue_add").style.display = "none";

    E("v2rayTitle").style.display = "none";
    E("trojanTitle").style.display = "none";
    E("lbTitle").style.display = "none";

	if (c["trojan_binary"]) { // Trojan / Trojan-Go 节点
		$("#vpnc_settings").fadeIn(200);
		E("trojanTitle").style.display = "";
		$("#trojanTitle").html("编辑Trojan账号");
		tabclickhandler(4);
	} else { // VLESS / VMess 节点
		$("#vpnc_settings").fadeIn(200);
		E("v2rayTitle").style.display = "";
		$("#v2rayTitle").html("编辑V2Ray账号");
		tabclickhandler(3);
	}

	myid = id;
}

function edit_xl_node_conf(flag) { //编辑节点功能，数据重写
	var ns = {};
	var p = "xraylite_conf";
	var params4_1 = ["name", "server", "port", "v2ray_uuid", "v2ray_alterid", "v2ray_protocol", "v2ray_security", "v2ray_network", "v2ray_headtype_tcp", "v2ray_headtype_kcp", "v2ray_serviceName","v2ray_network_path", "v2ray_xhttp_mode", "v2ray_xhttp_extra", "v2ray_network_host", "v2ray_network_tlshost", "v2ray_network_flow", "v2ray_network_security", "v2ray_mux_concurrency","fingerprint","xray_publicKey", "xray_shortId"]; //for v2ray
	var params4_2 = ["v2ray_use_json", "v2ray_mux_enable","allowinsecure","fragment"]; //for v2ray
	var paramsTrojan = ["name", "server", "port","trojan_binary", "trojan_network", "v2ray_network_path", "v2ray_xhttp_mode", "v2ray_xhttp_extra", "v2ray_network_host", "trojan_sni", "fingerprint", "allowinsecure","fragment", "v2ray_mux_concurrency"]; //for trojan
	if (flag == 'v2ray') {
		//normal value
		for (var i = 0; i < params4_1.length; i++) {
			ns[p + "_" + params4_1[i] + "_" + myid] = $('#xraylite_node_table' + "_" + params4_1[i]).val();
		}
		//checkbox value
		for (var i = 0; i < params4_2.length; i++) {
			ns[p + "_" + params4_2[i] + "_" + myid] = E(("xraylite_node_table_" + params4_2[i])).checked ? '1' : '0';
		}
		//VMESS
		//if($("#xraylite_node_table_v2ray_json").val()){
		//	ns[p + "_v2ray_json_" + myid] = Base64.encode($("#xraylite_node_table_v2ray_json").val());
		//}
		if($("#xraylite_node_table_v2ray_json").val()){
			if(E('xraylite_node_table_v2ray_json').value.indexOf("vmess://") != -1){
				var vmexl_node = JSON.parse(Base64.decode(E('xraylite_node_table_v2ray_json').value.split("//")[1]));
				console.log("use v2ray vmess://");
				console.log(vmexl_node);
				ns["xraylite_conf_server_" + myid] = vmexl_node.add;
				ns["xraylite_conf_port_" + myid] = vmexl_node.port;
				ns["xraylite_conf_v2ray_uuid_" + myid] = vmexl_node.id;
				ns["xraylite_conf_v2ray_security_" + myid] = "auto";
				ns["xraylite_conf_v2ray_alterid_" + myid] = vmexl_node.aid;
				ns["xraylite_conf_v2ray_protocol_" + myid] = "vmess";
				ns["xraylite_conf_v2ray_network_" + myid] = vmexl_node.net;
				if(vmexl_node.net == "tcp"){
					ns["xraylite_conf_v2ray_headtype_tcp_" + myid] = vmexl_node.type;
				}else if(vmexl_node.net == "kcp"){
					ns["xraylite_conf_v2ray_headtype_kcp_" + myid] = vmexl_node.type;
				}
				ns["xraylite_conf_v2ray_network_host_" + myid] = vmexl_node.host;
				ns["xraylite_conf_v2ray_network_tlshost_" + myid] = vmexl_node.tlshost;
				ns["xraylite_conf_v2ray_network_flow_" + myid] = vmexl_node.flow;
				ns["xraylite_conf_v2ray_network_path_" + myid] = vmexl_node.path;
				if(vmexl_node.tls == "tls"){
					ns["xraylite_conf_v2ray_network_security_" + myid] = "tls";
				}else{
					ns["xraylite_conf_v2ray_network_security_" + myid] = "none";
				}
				ns["xraylite_conf_allowinsecure_" + myid] = 1;
				ns["xraylite_conf_v2ray_mux_enable_" + myid] = 1;
				ns["xraylite_conf_v2ray_mux_concurrency_" + myid] = 8;
				ns["xraylite_conf_v2ray_use_json_" + myid] = 0;
				ns["xraylite_conf_v2ray_json_" + myid] = "";
			}else{
				console.log("use v2ray json");
				ns["xraylite_conf_v2ray_json_" + myid] = Base64.encode(pack_js(E('xraylite_node_table_v2ray_json').value));
			}
		}
		ns[p + "_type_" + myid] = "3";
	}else if (flag == 'trojan') {
		for (var i = 0; i < paramsTrojan.length; i++) {
			ns[p + "_" + paramsTrojan[i] + "_" + myid] = $('#xraylite_node_table' + "_" + paramsTrojan[i]).val();
		}
		//checkbox value
		for (var i = 1; i < params4_2.length; i++) {
			ns[p + "_" + params4_2[i] + "_" + myid] = E(("xraylite_node_table_" + params4_2[i])).checked ? '1' : '0';
		}
		ns[p + "_password_" + myid] = Base64.encode($("#xraylite_node_table_password").val());
	    ns[p + "_type_" + myid] = "4";
	} 
	$.ajax({
		url: '/applydb.cgi?p=xraylite_conf',
		contentType: "application/x-www-form-urlencoded",
		dataType: 'text',
		data: $.param(ns),
		error: function(xhr) {
			console.log("error in posting config of table");
		},
		success: function(response) {
			refresh_table();
			E("xraylite_node_table_name").value = "";
			E("xraylite_node_table_port").value = "";
			E("xraylite_node_table_server").value = "";
			E("xraylite_node_table_password").value = "";
																					E("xraylite_node_table_v2ray_uuid").value = "";
			E("xraylite_node_table_v2ray_alterid").value = "";
			E("xraylite_node_table_v2ray_protocol").value = "vmess";
			E("xraylite_node_table_v2ray_json").value = "";
			E("xraylite_node_table_trojan_binary").value = "Trojan";		
			E("xraylite_node_table_trojan_network").value = "0";	
			E("xraylite_node_table_trojan_sni").value = "";
			E("xraylite_node_table_fingerprint").value = "";
			E("xraylite_node_table_v2ray_network_tlshost").value = "";
			E("xraylite_node_table_v2ray_network_flow").value = "";				
			$("#xraylite_node_table_allowinsecure").prop("checked", false);
			$("#xraylite_node_table_fragment").prop("checked", false);
			$("#xraylite_node_table_v2ray_mux_enable").prop("checked", false);
			E("xraylite_node_table_xray_publicKey").value = "";
			E("xraylite_node_table_xray_shortId").value = "";		
		}
	});
	updateSs_node_listView();
	$("#vpnc_settings").fadeOut(200);
}

function download_SS_node() {
	location.href = 'xl_conf_backup.txt';
}

function upload_xl_backup() {
	if (E('xl_file').value == "") return false;
	global_xl_node_refresh = false;
	E('xl_file_info').style.display = "none";
	E('loadingicon').style.display = "block";
	document.form.enctype = "multipart/form-data";
	document.form.encoding = "multipart/form-data";
	document.form.action = "/xlupload.cgi?a=/tmp/xraylite_conf_backup.txt";
	document.form.submit();
}

function upload_ok(isok) {
	var info = E('xl_file_info');
	if (isok == 1) {
		info.innerHTML = "上传完成";
		setTimeout("restore_xl_conf();", 1200);
	} else {
		info.innerHTML = "上传失败";
	}
	info.style.display = "block";
	E('loadingicon').style.display = "none";
}

function restore_xl_conf() {
	checkTime = 2001; //停止可能在进行的刷新
	db_xraylite["xraylite_basic_action"] = "9";
	var dbus = {};
	dbus["SystemCmd"] = "xraylite_conf_restore.sh";
	dbus["action_mode"] = " Refresh ";
	dbus["current_page"] = "Module_xraylite.asp";
	push_data(dbus);
}

function remove_SS_node() {
	checkTime = 2001; //停止可能在进行的刷新
	db_xraylite["xraylite_basic_action"] = "10";
	var dbus = {};
	dbus["SystemCmd"] = "xraylite_conf_remove.sh";
	dbus["action_mode"] = " Refresh ";
	dbus["current_page"] = "Module_xraylite.asp";
	push_data(dbus);
}

function web_test() {
	checkTime = 2001; //停止可能在进行的刷新
	var dbus = {};
	dbus["SystemCmd"] = "xraylite_webtest.sh";
	dbus["action_mode"] = " Refresh ";
	dbus["current_page"] = "Module_xraylite.asp";
	dbus["xraylite_conf_test_node"] = E("xraylite_conf_test_node").value;
	dbus["xraylite_conf_test_domain"] = E("xraylite_conf_test_domain").value;
	$.ajax({
		type: "POST",
		url: '/applydb.cgi?p=xraylite',
		contentType: "application/x-www-form-urlencoded",
		dataType: 'text',
		data: $.param(dbus),
		success: function(response) {
			checkTime = 0;
			refresh_xl_node_list_webtest();
			alert("请等待片刻，测试结果将自动显示在对应节点列表!");
		}
	});
}

function remove_test() {
	checkTime = 2001; //停止可能在进行的刷新
	var dbus = {};
	dbus["SystemCmd"] = "xraylite_webtest_remove.sh";
	dbus["action_mode"] = " Refresh ";
	dbus["current_page"] = "Module_xraylite.asp";
	$.ajax({
		type: "POST",
		url: '/applydb.cgi?p=xraylite',
		contentType: "application/x-www-form-urlencoded",
		dataType: 'text',
		data: $.param(dbus),
		success: function(response) {
			alert("请等待片刻，如果结果未清空，请手动刷新页面!");
			setTimeout("refresh_table()", 1000);
		}
	});
}

var checkTime = 0;

function refresh_xl_node_list_webtest() {
	if (checkTime < 200) {
		checkTime++;
		refresh_table();
		setTimeout("refresh_xl_node_list_webtest()", 3000);
	}
	if (checkTime > 2) {
		confs = getAllConfigs();
		var n = 0;
		for (var i in confs) {
			n++;
		}
		var webtest_flag = 0;
		for (var field in confs) {
			var c = confs[field].webtest;
			if (c != "") {
				webtest_flag++;
			}
		}
		if (webtest_flag == n) {
			checkTime = 2001;
		}
	}
}

function updatelist(action) {
	db_xraylite["xraylite_basic_action"] = "8";
	var dbus = {};
	dbus["SystemCmd"] = "xraylite_rule_update.sh";
	dbus["action_mode"] = " Refresh ";
	dbus["current_page"] = "Module_xraylite.asp";
	dbus["xraylite_basic_update_action"] = action;
	dbus["xraylite_basic_rule_update"] = E("xraylite_basic_rule_update").value;
	dbus["xraylite_basic_rule_update_time"] = E("xraylite_basic_rule_update_time").value;
	dbus["xraylite_basic_gfwlist_update"] = E("xraylite_basic_gfwlist_update").checked ? '1' : '0';
	dbus["xraylite_basic_chnroute_update"] = E("xraylite_basic_chnroute_update").checked ? '1' : '0';
	dbus["xraylite_basic_cdn_update"] = E("xraylite_basic_cdn_update").checked ? '1' : '0';
	push_data(dbus);
}

function version_show() {
	var local = (db_xraylite["xraylite_basic_version_local"] || "").replace(/-xray-only$/, "");
	$("#xl_version_show").html("<a class='hintstyle' href='javascript:void(12);' onclick='openssHint(12)'><i>当前版本：" + (local || "未知") + "</i></a>");
	$.ajax({
		url: 'https://raw.githubusercontent.com/angelineage/xraylite/main/380_armv5_packge/latest.txt',
		type: 'GET',
		dataType: 'text',
		success: function(res) {
			var latest = $.trim(res || "").split(/\r?\n/)[0].replace(/-xray-only$/, "");
			if (latest && local && latest != local) {
				$("#updateBtn").html("<i>升级到：" + latest + "</i>");
			}
		}
	});
}

function get_xl_status_data() {
	if (checkss < 10000) {
		checkss++;
		$.ajax({
			type: "get",
			url: "/dbconf?p=xraylite_basic_enable",
			dataType: "script",
			success: function() {
				if (db_xraylite_basic_enable['xraylite_basic_enable'] == "1") {
					$.ajax({
						url: "/dbconf?p=xraylite_status",
						dataType: "script",
						success: function() {
							var f = db_xraylite_status["xraylite_status_foreign"];
							var d = db_xraylite_status["xraylite_status_domestic"];
							if (!f || !d) {
								E("xl_state2").innerHTML = "国外连接 - " + "Waiting for first refresh...";
								E("xl_state3").innerHTML = "国内连接 - " + "Waiting for first refresh...";
							} else {
								E("xl_state2").innerHTML = "国外连接 - " + f;
								E("xl_state3").innerHTML = "国内连接 - " + d;
							}
						}
					});
				} else {
					E("xl_state2").innerHTML = "国外连接 - " + "Waiting...";
					E("xl_state3").innerHTML = "国内连接 - " + "Waiting...";
				}
				refreshRate = Math.floor(Math.random() * 4000) + 4000;
				setTimeout("get_xl_status_data();", refreshRate);
			}

		});
	}else{
		E("xl_state2").innerHTML = "国外连接 - " + "Waiting...";
		E("xl_state3").innerHTML = "国内连接 - " + "Waiting...";
	}
}

function update_ss() {
	db_xraylite["xraylite_basic_action"] = "7";
	var dbus = {};
	dbus["SystemCmd"] = "xraylite_update.sh";
	dbus["action_mode"] = " Refresh ";
	dbus["current_page"] = "Module_xraylite.asp";
	push_data(dbus);
}

function toggle_func() {
	var xlmode = E("xraylite_basic_mode").value;
	$('.show-btn1').addClass('active');
	$(".show-btn1").click(
		function() {
			$('.show-btn1').addClass('active');
			$('.show-btn1_1').removeClass('active');
			$('.show-btn2').removeClass('active');
			$('.show-btn3').removeClass('active');
			$('.show-btn4').removeClass('active');
			$('.show-btn5').removeClass('active');
			$('.show-btn6').removeClass('active');
			$('.show-btn7').removeClass('active');
			E("tablet_1").style.display = "";
			E("tablet_2").style.display = "none";
			E("tablet_3").style.display = "none";
			E("tablet_4").style.display = "none";
			E("tablet_5").style.display = "none";
			E("tablet_6").style.display = "none";
			E("tablet_7").style.display = "none";
			E("apply_button").style.display = "";
			verifyFields();
			xl_node_info_return();
		});
	$(".show-btn1_1").click(
		function() {
			$('.show-btn1').removeClass('active');
			$('.show-btn1_1').addClass('active');
			$('.show-btn2').removeClass('active');
			$('.show-btn3').removeClass('active');
			$('.show-btn4').removeClass('active');
			$('.show-btn5').removeClass('active');
			$('.show-btn6').removeClass('active');
			$('.show-btn7').removeClass('active');
			E("tablet_1").style.display = "none";
			E("tablet_2").style.display = "none";
			E("tablet_3").style.display = "none";
			E("tablet_4").style.display = "none";
			E("tablet_5").style.display = "none";
			E("tablet_6").style.display = "none";
			E("tablet_7").style.display = "none";
			E("apply_button").style.display = "none";
			E("xl_node_list_table_td").style.display = "";
			E("xl_node_list_table_btn").style.display = "";
			refresh_table();
		});
	$(".show-btn2").click(
		//dns pannel
		function() {
			$('.show-btn1').removeClass('active');
			$('.show-btn1_1').removeClass('active');
			$('.show-btn2').addClass('active');
			$('.show-btn3').removeClass('active');
			$('.show-btn4').removeClass('active');
			$('.show-btn5').removeClass('active');
			$('.show-btn6').removeClass('active');
			$('.show-btn7').removeClass('active');
			E("tablet_1").style.display = "none";
			E("tablet_2").style.display = "";
			E("tablet_3").style.display = "none";
			E("tablet_4").style.display = "none";
			E("tablet_5").style.display = "none";
			E("tablet_6").style.display = "none";
			E("tablet_7").style.display = "none";
			E("apply_button").style.display = "";
			update_visibility();
			xl_node_info_return();
		});
	$(".show-btn3").click(
		// black_white list panel
		function() {
			$('.show-btn1').removeClass('active');
			$('.show-btn1_1').removeClass('active');
			$('.show-btn2').removeClass('active');
			$('.show-btn3').addClass('active');
			$('.show-btn4').removeClass('active');
			$('.show-btn5').removeClass('active');
			$('.show-btn6').removeClass('active');
			$('.show-btn7').removeClass('active');
			E("tablet_1").style.display = "none";
			E("tablet_2").style.display = "none";
			E("tablet_3").style.display = "";
			E("tablet_4").style.display = "none";
			E("tablet_5").style.display = "none";
			E("tablet_6").style.display = "none";
			E("tablet_7").style.display = "none";
			showhide("xraylite_wan_black_ip_tr", (xlmode != "5"));
			showhide("xraylite_wan_black_domain_tr", (xlmode != "5"));
			E("apply_button").style.display = "";
			xl_node_info_return();
		});
	$(".show-btn4").click(
		//rule manage
		function() {
			$('.show-btn1').removeClass('active');
			$('.show-btn1_1').removeClass('active');
			$('.show-btn2').removeClass('active');
			$('.show-btn3').removeClass('active');
			$('.show-btn4').addClass('active');
			$('.show-btn5').removeClass('active');
			$('.show-btn6').removeClass('active');
			$('.show-btn7').removeClass('active');
			E("tablet_1").style.display = "none";
			E("tablet_2").style.display = "none";
			E("tablet_3").style.display = "none";
			E("tablet_4").style.display = "";
			E("tablet_5").style.display = "none";
			E("tablet_6").style.display = "none";
			E("tablet_7").style.display = "none";
			E("apply_button").style.display = "none";
			update_visibility();
			xl_node_info_return();
		});
	$(".show-btn5").click(
		function() {
			$('.show-btn1').removeClass('active');
			$('.show-btn1_1').removeClass('active');
			$('.show-btn2').removeClass('active');
			$('.show-btn3').removeClass('active');
			$('.show-btn4').removeClass('active');
			$('.show-btn5').addClass('active');
			$('.show-btn6').removeClass('active');
			$('.show-btn7').removeClass('active');
			E("tablet_1").style.display = "none";
			E("tablet_2").style.display = "none";
			E("tablet_3").style.display = "none";
			E("tablet_4").style.display = "none";
			E("tablet_5").style.display = "";
			E("tablet_6").style.display = "none";
			E("tablet_7").style.display = "none";
			E("apply_button").style.display = "";
			xl_node_info_return();
			setTimeout("showDropdownClientList('setClientIP', 'ip', 'all', 'ClientList_Block', 'pull_arrow', 'online');", 1000);
			refresh_acl_table();
			update_visibility();
		});
	$(".show-btn6").click(
		function() {
			$('.show-btn1').removeClass('active');
			$('.show-btn1_1').removeClass('active');
			$('.show-btn2').removeClass('active');
			$('.show-btn3').removeClass('active');
			$('.show-btn4').removeClass('active');
			$('.show-btn5').removeClass('active');
			$('.show-btn6').addClass('active');
			$('.show-btn7').removeClass('active');
			E("tablet_1").style.display = "none";
			E("tablet_2").style.display = "none";
			E("tablet_3").style.display = "none";
			E("tablet_4").style.display = "none";
			E("tablet_5").style.display = "none";
			E("tablet_6").style.display = "";
			E("tablet_7").style.display = "none";
			E("apply_button").style.display = "";
			update_visibility();
			xl_node_info_return();
		});
	$(".show-btn7").click(
		function() {
			$('.show-btn1').removeClass('active');
			$('.show-btn1_1').removeClass('active');
			$('.show-btn2').removeClass('active');
			$('.show-btn3').removeClass('active');
			$('.show-btn4').removeClass('active');
			$('.show-btn5').removeClass('active');
			$('.show-btn6').removeClass('active');
			$('.show-btn7').addClass('active');
			E("tablet_1").style.display = "none";
			E("tablet_2").style.display = "none";
			E("tablet_3").style.display = "none";
			E("tablet_4").style.display = "none";
			E("tablet_5").style.display = "none";
			E("tablet_6").style.display = "none";
			E("tablet_7").style.display = "";
			E("apply_button").style.display = "none";
			E("log_content").style.display = "";
			xl_node_info_return();
			get_log();
		});
	$("#update_log").click(
		function() {
			window.open("https://github.com/hq450/fancyss/blob/master/fancyxl_arm/Changelog.txt");
		});
	$("#log_content2").click(
		function() {
			x = -1;
		});
}

function xl_node_info_return() {
	cancel_add_rule();
	E("xl_node_list_table_th").style.display = "none";
	E("xl_node_list_table_td").style.display = "none";
	E("xl_node_list_table_btn").style.display = "none";
	checkTime = 2001;
}

function get_log() {
	$.ajax({
		url: '/cmdRet_check.htm',
		dataType: 'html',

		error: function(xhr) {
			setTimeout("get_log();", 1000);
		},
		success: function(response) {
			var retArea = E("log_content1");
			if (response.search("XU6J03M6") != -1) {
				retArea.value = response.replace("XU6J03M6", " ");
				return true;
			}
			if (_responseLen == response.length) {
				noChange++;
			} else {
				noChange = 0;
			}

			if (noChange > 5) {
				//retArea.value = "当前日志文件为空";
				return false;
			} else {
				setTimeout("get_log();", 200);
			}

			retArea.value = response;
			_responseLen = response.length;
		}
	});
}

function get_realtime_log() {
	$.ajax({
		url: '/cmdRet_check.htm',
		dataType: 'html',
		error: function(xhr) {
			setTimeout("get_realtime_log();", 1000);
		},
		success: function(response) {
			var retArea = E("log_content3");
			if (response.search("XU6J03M6") != -1) {
				retArea.value = response.replace("XU6J03M6", " ");
				E("ok_button").style.display = "";
				retArea.scrollTop = retArea.scrollHeight;
				x = 5;
				count_down_close();
				return true;
			} else {
				E("ok_button").style.display = "none";
			}
			if (_responseLen == response.length) {
				noChange++;
			} else {
				noChange = 0;
			}
			if (noChange > 1000) {
				return false;
			} else {
				setTimeout("get_realtime_log();", 250);
			}
			retArea.value = response.replace("XU6J03M6", " ");
			retArea.scrollTop = retArea.scrollHeight;
			_responseLen = response.length;
		},
		error: function() {
			setTimeout("get_realtime_log();", 500);
		}
	});
}

function count_down_close() {
	if (x == "0") {
		hideSSLoadingBar();
	}
	if (x < 0) {
		E("ok_button1").value = "手动关闭"
		return false;
	}
	E("ok_button1").value = "自动关闭（" + x + "）"
		--x;
	setTimeout("count_down_close();", 1000);
}

function reload_Soft_Center() {
	location.href = "/Main_Soft_center.asp";
}

function getACLConfigs() {
	var dict = {};
	acl_node_max = 0;
	for (var field in db_xraylite) {
		names = field.split("_");
		dict[names[names.length - 1]] = 'ok';
	}
	acl_confs = {};
	var p = "xraylite_acl";
	var params = ["ip", "port", "mode"];
	for (var field in dict) {
		var obj = {};
		if (typeof db_xraylite[p + "_name_" + field] == "undefined") {
			obj["name"] = db_xraylite[p + "_ip_" + field];
		} else {
			obj["name"] = db_xraylite[p + "_name_" + field];
		}
		for (var i = 0; i < params.length; i++) {
			var ofield = p + "_" + params[i] + "_" + field;
			if (typeof db_xraylite[ofield] == "undefined") {
				obj = null;
				break;
			}
			obj[params[i]] = db_xraylite[ofield];
		}
		if (obj != null) {
			var node_a = parseInt(field);
			if (node_a > acl_node_max) {
				acl_node_max = node_a;
			}
			obj["acl_node"] = field;
			acl_confs[field] = obj;
		}
	}
	return acl_confs;
}

function addTr() {
	var acls = {};
	var p = "xraylite_acl";
	acl_node_max += 1;
	var params = ["ip", "name", "port", "mode"];
	for (var i = 0; i < params.length; i++) {
		acls[p + "_" + params[i] + "_" + acl_node_max] = $('#' + p + "_" + params[i]).val();
	}
	$.ajax({
		url: '/applydb.cgi?p=xraylite_acl',
		contentType: "application/x-www-form-urlencoded",
		dataType: 'text',
		data: $.param(acls),
		success: function(response) {
			confs = getAllConfigs();
			refresh_acl_table();
			E("xraylite_acl_name").value = ""
			E("xraylite_acl_ip").value = ""
		}
	});
	aclid = 0;
}

function delTr(o) {
	var id = $(o).attr("id");
	var ids = id.split("_");
	var p = "xraylite_acl";
	id = ids[ids.length - 1];
	var acls = {};
	var params = ["ip", "name", "port", "mode"];
	for (var i = 0; i < params.length; i++) {
		acls[p + "_" + params[i] + "_" + id] = "";
	}
	$.ajax({
		url: '/applydb.cgi?use_rm=1&p=xraylite_acl',
		contentType: "application/x-www-form-urlencoded",
		dataType: 'text',
		data: $.param(acls),
		success: function(response) {
			refresh_acl_table();
		}
	});
}

function refresh_acl_table(q) {
	$.ajax({
		url: '/dbconf?p=xraylite',
		dataType: 'html',
		error: function(xhr) {},
		success: function(response) {
			$.globalEval(response);
			$("#ACL_table").find("tr:gt(1)").remove();
			$('#ACL_table tr:last').after(refresh_acl_html());
			//write defaut rule mode when switching ss mode
			if (typeof db_xraylite["xraylite_acl_default_mode"] != "undefined") {
				if (E("xraylite_basic_mode").value == 1 && db_xraylite["xraylite_acl_default_mode"] == 1 || db_xraylite["xraylite_acl_default_mode"] == 0) {
					$('#xraylite_acl_default_mode').val(db_xraylite["xraylite_acl_default_mode"]);
				}
				if (E("xraylite_basic_mode").value == 2 && db_xraylite["xraylite_acl_default_mode"] == 2 || db_xraylite["xraylite_acl_default_mode"] == 0) {
					$('#xraylite_acl_default_mode').val(db_xraylite["xraylite_acl_default_mode"]);
				}
				if (E("xraylite_basic_mode").value == 3 && db_xraylite["xraylite_acl_default_mode"] == 3 || db_xraylite["xraylite_acl_default_mode"] == 0) {
					$('#xraylite_acl_default_mode').val(db_xraylite["xraylite_acl_default_mode"]);
				}
				if (E("xraylite_basic_mode").value == 5 && db_xraylite["xraylite_acl_default_mode"] == 5 || db_xraylite["xraylite_acl_default_mode"] == 0) {
					$('#xraylite_acl_default_mode').val(db_xraylite["xraylite_acl_default_mode"]);
				}
			}
			//write default rule port
			if (typeof db_xraylite["xraylite_acl_default_port"] != "undefined") {
				$('#xraylite_acl_default_port').val(db_xraylite["xraylite_acl_default_port"]);
			} else {
				$('#xraylite_acl_default_port').val("all");
			}
			//write dynamic table value
			for (var i = 1; i < acl_node_max + 1; i++) {
				$('#xraylite_acl_mode_' + i).val(db_xraylite["xraylite_acl_mode_" + i]);
				$('#xraylite_acl_port_' + i).val(db_xraylite["xraylite_acl_port_" + i]);
				$('#xraylite_acl_name_' + i).val(db_xraylite["xraylite_acl_name_" + i]);
			}
			//set default rule port to all when game mode enabled
			set_default_port();
			//after table generated and value filled, set default value for first line_image1
			$('#xraylite_acl_mode').val("1");
			$('#xraylite_acl_port').val("80,443");
		}
	});
}

function set_mode_1() {
	//set the first line of the table, if mode is gfwlist mode or game mode,set the port to all
	if ($('#xraylite_acl_mode').val() == 0 || $('#xraylite_acl_mode').val() == 3) {
		$("#xraylite_acl_port").val("all");
		E("xraylite_acl_port").readOnly = true;
		E("xraylite_acl_port").title = $('#xraylite_acl_mode').val() == 0 ? "不可更改，不通过代理下默认全端口" : "不可更改，游戏模式下默认全端口";
	} else if ($('#xraylite_acl_mode').val() == 1) {
		$("#xraylite_acl_port").val("80,443");
		E("xraylite_acl_port").readOnly = true;
		E("xraylite_acl_port").title = "";
	} else if ($('#xraylite_acl_mode').val() == 2 || $('#xraylite_acl_mode').val() == 5) {
		$("#xraylite_acl_port").val("22,80,443");
		E("xraylite_acl_port").readOnly = false;
		E("xraylite_acl_port").title = "";
	}
}

function set_mode_2(o) {
	var id2 = $(o).attr("id");
	var ids2 = id2.split("_");
	id2 = ids2[ids2.length - 1];
	if ($(o).val() == 0 || $(o).val() == 3) {
		$("#xraylite_acl_port_" + id2).val("all");
		//E("xraylite_acl_port_" + id2).disabled=true;
	} else if ($(o).val() == 1) {
		$("#xraylite_acl_port_" + id2).val("80,443");
		//E("xraylite_acl_port_" + id2).disabled=false;
	} else if ($(o).val() == 2) {
		$("#xraylite_acl_port_" + id2).val("22,80,443");
		//E("xraylite_acl_port_" + id2).disabled=false;
	}
}

function set_default_port() {
	if ($('#xraylite_acl_default_mode').val() == 3) {
		$("#xraylite_acl_default_port").val("all");
		E("xraylite_acl_default_port").readOnly = true;
		E("xraylite_acl_default_port").title = "不可更改，游戏模式下默认全端口";
	} else {
		E("xraylite_acl_default_port").readOnly = false;
		E("xraylite_acl_default_port").title = "";
	}
}

function refresh_acl_html() {
	acl_confs = getACLConfigs();
	var n = 0;
	for (var i in acl_confs) {
		n++;
	} //获取节点的数目
	var code = '';
	for (var field in acl_confs) {
		var ac = acl_confs[field];
		code = code + '<tr>';
		code = code + '<td>' + ac["ip"] + '</td>';
		code = code + '<td>';
		code = code + '<input type="text" placeholder="' + ac["acl_node"] + '号机" id="xraylite_acl_name_' + ac["acl_node"] + '" name="xraylite_acl_name_' + ac["acl_node"] + '" class="input_option_2" maxlength="50" style="width:140px;" placeholder="" />';
		code = code + '</td>';
		code = code + '<td>';
		code = code + '<select id="xraylite_acl_mode_' + ac["acl_node"] + '" name="xraylite_acl_mode_' + ac["acl_node"] + '" style="width:160px;margin:0px 0px 0px 2px;" class="input_option_2" onchange="set_mode_2(this);">';
		if ($("#xraylite_basic_mode").val() == 6) {
			code = code + '<option value="0">不通过代理</option>';
			code = code + '<option value="6">回国模式</option>';
		} else {
			code = code + '<option value="0">不通过代理</option>';
			code = code + '<option value="1">gfwlist模式</option>';
			code = code + '<option value="2">大陆白名单模式</option>';
			code = code + '<option value="3">游戏模式</option>';
			code = code + '<option value="5">全局代理模式</option>';
			code = code + '<option value="6">回国模式</option>';
		}
		code = code + '</select>'
		code = code + '</td>';
		code = code + '<td>';
		if (ac["mode"] == 3) {
			code = code + '<input type="text" id="xraylite_acl_port_' + ac["acl_node"] + '" name="xraylite_acl_port_' + ac["acl_node"] + '" class="input_option_2" maxlength="50" style="width:140px;" title="不可更改，游戏模式下默认全端口" readonly = "readonly" />';
		} else if (ac["mode"] == 0) {
			code = code + '<input type="text" id="xraylite_acl_port_' + ac["acl_node"] + '" name="xraylite_acl_port_' + ac["acl_node"] + '" class="input_option_2" maxlength="50" style="width:140px;" title="不可更改，不通过代理下默认全端口" readonly = "readonly" />';
		} else {
			code = code + '<input type="text" id="xraylite_acl_port_' + ac["acl_node"] + '" name="xraylite_acl_port_' + ac["acl_node"] + '" class="input_option_2" maxlength="50" style="width:140px;" placeholder="" />';
		}
		code = code + '</td>';
		code = code + '<td>';
		code = code + '<input style="margin: -3px 0px -5px 6px;" id="acl_node_' + ac["acl_node"] + '" class="remove_btn" type="button" onclick="delTr(this);" value="">'
		code = code + '</td>';
		code = code + '</tr>';
	}
	code = code + '<tr>';
	if (n == 0) {
		code = code + '<td>所有主机</td>';
	} else {
		code = code + '<td>其它主机</td>';
	}
	code = code + '<td>默认规则</td>';
	xlmode = E("xraylite_basic_mode").value;
	if (n == 0) {
		if (xlmode == 0) {
			code = code + '<td>SS关闭</td>';
		} else if (xlmode == 1) {
			code = code + '<td>gfwlist模式</td>';
		} else if (xlmode == 2) {
			code = code + '<td>大陆白名单模式</td>';
		} else if (xlmode == 3) {
			code = code + '<td>游戏模式</td>';
		} else if (xlmode == 5) {
			code = code + '<td>全局模式</td>';
		} else if (xlmode == 6) {
			code = code + '<td>回国模式</td>';
		}
	} else {
		code = code + '<td>';
		code = code + '<select id="xraylite_acl_default_mode" name="xraylite_acl_default_mode" style="width:160px;margin:0px 0px 0px 2px;" class="input_option_2" onchange="set_default_port();">';
		if (xlmode == 0) {
			code = code + '<option value="0" selected>SS关闭</option>';
		} else if (xlmode == 1) {
			code = code + '<option value="0">不通过代理</option>';
			code = code + '<option value="1" selected>gfwlist模式</option>';
		} else if (xlmode == 2) {
			code = code + '<option value="0">不通过代理</option>';
			code = code + '<option value="2" selected>大陆白名单模式</option>';
		} else if (xlmode == 3) {
			code = code + '<option value="0">不通过代理</option>';
			code = code + '<option value="3" selected>游戏模式</option>';
		} else if (xlmode == 5) {
			code = code + '<option value="0">不通过代理</option>';
			code = code + '<option value="5" selected>全局代理模式</option>';
		} else if (xlmode == 6) {
			code = code + '<option value="0">不通过代理</option>';
			code = code + '<option value="6" selected>回国模式</option>';
		}
		code = code + '</select>';
		code = code + '</td>';
	}
	code = code + '<td>';
	code = code + '<input type="text" id="xraylite_acl_default_port" name="xraylite_acl_default_port" class="input_option_2" maxlength="50" style="width:140px;" placeholder="" />';
	code = code + '</td>';
	code = code + '<td>';
	code = code + '</td>';
	code = code + '</tr>';
	return code;

}

function setClientIP(ip, name, mac) {
	E("xraylite_acl_ip").value = ip;
	E("xraylite_acl_name").value = name;
	hideClients_Block();
}

function pullLANIPList(obj) {
	var element = E('ClientList_Block');
	var isMenuopen = element.offsetWidth > 0 || element.offsetHeight > 0;
	if (isMenuopen == 0) {
		obj.src = "/images/arrow-top.gif"
		element.style.display = 'block';
	} else{
		hideClients_Block();
	}
}

function hideClients_Block() {
	E("pull_arrow").src = "/images/arrow-down.gif";
	E('ClientList_Block').style.display = 'none';
	validator.validIPForm(document.form.xraylite_acl_ip, 0);
}

function get_proc_status() {
	noChange3 = 0;
	now_get_status();
	setTimeout("write_proc_status();", 500);
	$("#detail_status").fadeIn(200);
}

function close_proc_status() {
	$("#detail_status").fadeOut(200);
}

function now_get_status() {
	$.ajax({
		url: 'apply.cgi?current_page=Module_xraylite.asp&next_page=Module_xraylite.asp&group_id=&modified=0&action_mode=+Refresh+&action_script=&action_wait=&first_time=&preferred_lang=CN&SystemCmd=xraylite_proc_status.sh&firmver=3.0.0.4',
		dataType: 'html'
	});
}

var noChange3 = 0;
function write_proc_status() {
	E("proc_status").value = ""
	$.ajax({
		url: '/res/xraylite_proc_status.htm',
		cache: false,
		dataType: 'html',
		error: function() {
			if (++noChange3 >= 10) {
				E("proc_status").value = "未收到运行状态，请重试。";
				return;
			}
			setTimeout(write_proc_status, 1400);
		},
		success: function(response) {
			var retArea = E("proc_status");
			if (response.search("XU6J03M6") != -1) {
				retArea.value = response.replace("XU6J03M6", " ");
				//retArea.scrollTop = retArea.scrollHeight;
				return true;
			} else {}
			if (_responseLen == response.length) {
				noChange3++;
			} else {
				noChange3 = 0;
			}
			if (noChange3 > 100) {
				return false;
			} else {
				setTimeout("write_proc_status();", 500);
			}
			retArea.value = response.replace("XU6J03M6", " ");
			//retArea.scrollTop = retArea.scrollHeight;
			_responseLen = response.length;
		}
	});
}

function get_online_nodes(action) {
	if (action == 0 || action == 1) {
		require(['/res/layer/layer.js'], function(layer) {
			layer.confirm('你确定要删除吗？', {
				shade: 0.8,
			}, function(index) {
				layer.close(index);
				save_online_nodes(action);
			}, function(index) {
				layer.close(index);
				return false;
			});
		});
	} else {
		save_online_nodes(action);
	}
}

function save_online_nodes(action) {
	db_xraylite["xraylite_basic_action"] = "13";
	var dbus = {};
	dbus["SystemCmd"] = "xraylite_online_update.sh";
	dbus["action_mode"] = " Refresh ";
	dbus["current_page"] = "Module_xraylite.asp";
	dbus["xraylite_online_action"] = action;
	dbus["xraylite_online_links"] = Base64.encode(E("xraylite_online_links").value);
	dbus["xraylite_basic_online_links_goss"] = E("xraylite_basic_online_links_goss").value;
	dbus["xraylite_basic_node_update"] = E("xraylite_basic_node_update").value;
	dbus["xraylite_basic_node_update_day"] = E("xraylite_basic_node_update_day").value;
	dbus["xraylite_basic_node_update_hr"] = E("xraylite_basic_node_update_hr").value;
	dbus["xraylite_basic_node_update"] = E("xraylite_basic_node_update").value;
	dbus["xraylite_base64_links"] = E("xraylite_base64_links").value;
	push_data(dbus);
}

function xraylite_binary_update(binary_update){
	db_xraylite["xraylite_basic_action"] = "15";
	var dbus = {};
	dbus["SystemCmd"] = "xraylite_v2ray_xray.sh";
	dbus["xraylite_binary_update"] = binary_update;
	dbus["action_mode"] = " Refresh ";
	dbus["current_page"] = "Module_xraylite.asp";
	if (binary_update != 2) {
		return false;
	}
	var varinfo = '<li>为了避免不必要的问题，请保证路由器与服务器的Xray版本匹配！</li><br /><li>你确定要更新 Xray 内核吗？</li>';
	require(['/res/layer/layer.js'], function(layer) {
		layer.confirm(varinfo, {
			shade: 0.8,
		}, function(index) {
			$("#log_content3").attr("rows", "20");
			push_data(dbus);
			layer.close(index);
			return true;
			//save_online_nodes(action);
		}, function(index) {
			layer.close(index);
			return false;
		});
	});
}

function status_onchange(){
    var __xraylite_reboot_check="";
    var ___xraylite_basic_inter_pre="";
    __xraylite_reboot_check=E("xraylite_reboot_check").value;
    ___xraylite_basic_inter_pre=E("xraylite_basic_inter_pre").value;
    //alert(__xraylite_reboot_check)
    if (__xraylite_reboot_check == "0") {
        E('_xraylite_basic_day_pre').style.display="none";
        E('_xraylite_basic_week_pre').style.display="none";
        E('_xraylite_basic_time_pre').style.display="none";
        E('_xraylite_basic_inter_pre').style.display="none";
        E('_xraylite_basic_custom_pre').style.display="none";
        E('_xraylite_basic_send_text').style.display="none";
    } else if(__xraylite_reboot_check == "1"){
        E('_xraylite_basic_week_pre').style.display="none";
        E('_xraylite_basic_day_pre').style.display="none";
        E('_xraylite_basic_time_pre').style.display="inline";
        E('_xraylite_basic_inter_pre').style.display="none";
        E('_xraylite_basic_custom_pre').style.display="none";
        E('_xraylite_basic_send_text').style.display="inline";
        E('xraylite_basic_time_hour').style.display="inline";
    } else if(__xraylite_reboot_check == "2"){
        E('_xraylite_basic_week_pre').style.display="inline";
        E('_xraylite_basic_day_pre').style.display="none";
        E('_xraylite_basic_time_pre').style.display="inline";
        E('_xraylite_basic_inter_pre').style.display="none";
        E('_xraylite_basic_custom_pre').style.display="none";
        E('xraylite_basic_time_hour').style.display="inline";
        E('_xraylite_basic_send_text').style.display="inline";
    } else if(__xraylite_reboot_check == "3"){
        E('_xraylite_basic_week_pre').style.display="none";
        E('_xraylite_basic_day_pre').style.display="inline";
        E('_xraylite_basic_time_pre').style.display="inline";
        E('_xraylite_basic_inter_pre').style.display="none";
        E('_xraylite_basic_custom_pre').style.display="none";
        E('xraylite_basic_time_hour').style.display="inline";
        E('_xraylite_basic_send_text').style.display="inline";
    } else if(__xraylite_reboot_check == "4"){
        E('_xraylite_basic_week_pre').style.display="none";
        E('_xraylite_basic_day_pre').style.display="none";
        E('_xraylite_basic_time_pre').style.display="none";
        E('_xraylite_basic_inter_pre').style.display="inline";
        E('_xraylite_basic_custom_pre').style.display="none";
        E('_xraylite_basic_send_text').style.display="inline";
        if (___xraylite_basic_inter_pre == "1") {
            E('xraylite_basic_inter_min').style.display="inline";
            E('xraylite_basic_inter_hour').style.display="none";
            E('xraylite_basic_inter_day').style.display="none";
            E('_xraylite_basic_time_pre').style.display="none";
            E('_xraylite_basic_inter_pre').style.display="inline";
            E('_xraylite_basic_send_text').style.display="inline";
        } else if(___xraylite_basic_inter_pre == "2"){
            E('xraylite_basic_inter_min').style.display="none";
            E('xraylite_basic_inter_hour').style.display="inline";
            E('xraylite_basic_inter_day').style.display="none";
            E('_xraylite_basic_time_pre').style.display="none";
            E('_xraylite_basic_inter_pre').style.display="inline";
            E('_xraylite_basic_send_text').style.display="inline";
        } else if(___xraylite_basic_inter_pre == "3"){
            E('xraylite_basic_inter_min').style.display="none";
            E('xraylite_basic_inter_hour').style.display="none";
            E('xraylite_basic_inter_day').style.display="inline";
            E('_xraylite_basic_time_pre').style.display="inline";
            E('_xraylite_basic_inter_pre').style.display="inline";
            E('_xraylite_basic_send_text').style.display="inline";
            E('xraylite_basic_time_hour').style.display="inline";
        }
    } else if(__xraylite_reboot_check == "5"){
        E('_xraylite_basic_week_pre').style.display="none";
        E('_xraylite_basic_day_pre').style.display="none";
        E('_xraylite_basic_time_pre').style.display="inline";
        E('_xraylite_basic_inter_pre').style.display="none";
        E('_xraylite_basic_custom_pre').style.display="inline";
        E('_xraylite_basic_send_text').style.display="inline";
        E('xraylite_basic_time_hour').style.display="none";
    }
}
function inter_pre_onchange(){
    var __xraylite_basic_inter_pre="";
    __xraylite_basic_inter_pre=E("xraylite_basic_inter_pre").value;
    if (__xraylite_basic_inter_pre == "1") {
        E('xraylite_basic_inter_min').style.display="inline";
        E('xraylite_basic_inter_hour').style.display="none";
        E('xraylite_basic_inter_day').style.display="none";
        E('_xraylite_basic_time_pre').style.display="none";
        E('_xraylite_basic_inter_pre').style.display="inline";
        E('_xraylite_basic_send_text').style.display="inline";
    } else if(__xraylite_basic_inter_pre == "2"){
        E('xraylite_basic_inter_min').style.display="none";
        E('xraylite_basic_inter_hour').style.display="inline";
        E('xraylite_basic_inter_day').style.display="none";
        E('_xraylite_basic_time_pre').style.display="none";
        E('_xraylite_basic_inter_pre').style.display="inline";
        E('_xraylite_basic_send_text').style.display="inline";
    } else if(__xraylite_basic_inter_pre == "3"){
        E('xraylite_basic_inter_min').style.display="none";
        E('xraylite_basic_inter_hour').style.display="none";
        E('xraylite_basic_inter_day').style.display="inline";
        E('_xraylite_basic_time_pre').style.display="inline";
        E('_xraylite_basic_inter_pre').style.display="inline";
        E('_xraylite_basic_send_text').style.display="inline";
    }
}

function set_cron(action) {
	var dbus = {};
	dbus["SystemCmd"] = "xraylite_reboot_job.sh";
	dbus["action_mode"] = " Refresh ";
	dbus["current_page"] = "Module_xraylite.asp";
	dbus["xraylite_basic_reboot_action"] = action;
	if(action == 1){
		//设定定时重启
		db_xraylite["xraylite_basic_action"] = "16";
		var cron_params1 = ["xraylite_reboot_check", "xraylite_basic_week", "xraylite_basic_day", "xraylite_basic_inter_min", "xraylite_basic_inter_hour", "xraylite_basic_inter_day", "xraylite_basic_inter_pre", "xraylite_basic_custom", "xraylite_basic_time_hour", "xraylite_basic_time_min"]; // 定时参数
		for (var i = 0; i < cron_params1.length; i++) {
			dbus[cron_params1[i]] = E(cron_params1[i]).value;
		}
		
		if (!E("xraylite_basic_custom").value) {
			dbus["xraylite_basic_custom"] = "";
		} else {
			dbus["xraylite_basic_custom"] = Base64.encode(E("xraylite_basic_custom").value);
		}
	}else if(action == 2){
		//设定触发重启
		db_xraylite["xraylite_basic_action"] = "17";
		var cron_params2 = ["xraylite_basic_tri_reboot_time", "xraylite_basic_tri_reboot_policy"]; // 定时参数
		for (var i = 0; i < cron_params2.length; i++) {
			dbus[cron_params2[i]] = E(cron_params2[i]).value;
		}
	}
	push_data(dbus);
}

</script>
</head>
<body onload="xraylite_boot(init);">
<div id="TopBanner"></div>
<div id="Loading" class="popup_bg"></div>
<div id="LoadingBar" class="popup_bar_bg">
<table cellpadding="5" cellspacing="0" id="loadingBarBlock" class="loadingBarBlock"  align="center">
	<tr>
		<td height="100">
		<div id="loading_block3" style="margin:10px auto;margin-left:10px;width:85%; font-size:12pt;"></div>
		<div id="loading_block2" style="margin:10px auto;width:95%;"></div>
		<div id="log_content2" style="margin-left:15px;margin-right:15px;margin-top:10px;overflow:hidden">
			<textarea cols="63" rows="21" wrap="on" readonly="readonly" id="log_content3" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false" style="border:1px solid #000;width:99%; font-family:'Lucida Console'; font-size:11px;background:#000;color:#FFFFFF;outline: none;padding-left:3px;padding-right:22px;overflow-x:hidden"></textarea>
		</div>
		<div id="ok_button" class="apply_gen" style="background: #000;display: none;">
			<input id="ok_button1" class="button_gen" type="button" onclick="hideSSLoadingBar()" value="确定">
		</div>
		</td>
	</tr>
</table>
</div>
<iframe name="hidden_frame" id="hidden_frame" src="" width="0" height="0" frameborder="0"></iframe>
<form method="post" name="form" action="/applydb.cgi?p=xraylite" target="hidden_frame">
<input type="hidden" name="current_page" value="Module_xraylite.asp"/>
<input type="hidden" name="next_page" value="Module_xraylite.asp"/>
<input type="hidden" name="group_id" value=""/>
<input type="hidden" name="modified" value="0"/>
<input type="hidden" name="action_mode" value=""/>
<input type="hidden" name="action_script" value=""/>
<input type="hidden" name="action_wait" value="6"/>
<input type="hidden" name="first_time" value=""/>
<input type="hidden" id="vpnc_type" name="vpnc_type" value="">
<input type="hidden" id="xraylite_online_action" name="xraylite_online_action" value="" />
<input type="hidden" name="preferred_lang" id="preferred_lang" value="<% nvram_get("preferred_lang"); %>"/>
<input type="hidden" name="SystemCmd" value=""/>
<input type="hidden" name="firmver" value="<% nvram_get("firmver"); %>"/>
<table class="content" align="center" cellpadding="0" cellspacing="0">
	<tr>
		<td width="17">&nbsp;</td>
		<!--=====Beginning of Main Menu=====-->
		<td valign="top" width="202">
			<div id="mainMenu"></div>
			<div id="subMenu"></div>
		</td>
		<td valign="top">
			<div id="tabMenu" class="submenuBlock"></div>
			<!--=====Beginning of Main Content=====-->
			<table width="98%" border="0" align="left" cellpadding="0" cellspacing="0" id="table_for_all" style="display: block;">
				<tr>
					<td align="left" valign="top">
						<div>
							<table width="760px" border="0" cellpadding="5" cellspacing="0" bordercolor="#6b8fa3" class="FormTitle" id="FormTitle">
								<tr>
									<td bgcolor="#4D595D" colspan="3" valign="top">
										<div>&nbsp;</div>
										<div class="formfonttitle">梅林固件 - XrayLite插件</div>
										<div style="float:right; width:15px; height:25px;margin-top:-20px">
											<img id="return_btn" onclick="reload_Soft_Center();" align="right" style="cursor:pointer;position:absolute;margin-left:-30px;margin-top:-25px;" title="返回软件中心" src="/images/backprev.png" onMouseOver="this.src='/images/backprevclick.png'" onMouseOut="this.src='/images/backprev.png'"></img>
										</div>
										<div style="margin-left:5px;margin-top:10px;margin-bottom:10px"><img src="/images/New_ui/export/line_export.png"></div>
										<div class="SimpleNote" id="head_illustrate"><a target="_blank" href="https://github.com/angelineage/xraylite" ><em><u>本插件</u></em></a>是基于 <a target="_blank" href="https://github.com/XTLS/Xray-core"><em><u>Xray 内核</u></em></a> 的精简版XrayLite工具，支持 VLESS / VMess / Trojan / Trojan-Go，含 XHTTP、Reality 与负载均衡节点。</div>
										<div style="margin-top: 0px;text-align: center;font-size: 18px;margin-bottom: 0px;" class="formfontdesc" id="cmdDesc"></div>
										<!-- this is the popup area for status -->
										<div id="detail_status"  class="content_status" style="box-shadow: 3px 3px 10px #000;margin-top: 0px;display: none;">
											<div class="user_title">【XrayLite】状态检测</div>
											<div style="margin-left:15px"><i>&nbsp;&nbsp;目前本功能支持 Xray 进程状态、DNS 状态和 iptables 表状态检测。</i></div>
											<div id="user_tr" style="margin: 10px 10px 10px 10px;width:98%;text-align:center;overflow:hidden">
												<textarea cols="63" rows="36" wrap="off" id="proc_status" style="width:98%;padding-left:13px;padding-right:33px;border:0px solid #222;font-family:'Lucida Console'; font-size:11px;background: transparent;color:#FFFFFF;outline: none;overflow-x:hidden;" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false"></textarea>
											</div>
											<div style="margin-top:5px;padding-bottom:10px;width:100%;text-align:center;">
												<input class="button_gen" type="button" onclick="close_proc_status();" value="返回主界面">	
											</div>	
										</div>
										<!-- end of the popouparea -->
										<div id="xl_switch_show">
											<table style="margin:0px 0px 0px 0px;" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable" id="xl_switch_table">
												<thead>
												<tr>
													<td colspan="2">开关</td>
												</tr>
												</thead>
												<tr>
												<th id="xl_switch"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(10)">XrayLite开关</a></th>
													<td colspan="2">
														<div class="switch_field" style="display:table-cell;float: left;">
															<label for="xraylite_basic_enable">
																<input id="xraylite_basic_enable" class="switch" type="checkbox" style="display: none;">
																<div class="switch_container" >
																	<div class="switch_bar"></div>
																	<div class="switch_circle transition_style">
																		<div></div>
																	</div>
																</div>
															</label>
														</div>
														<div id="update_button" style="display:table-cell;float: left;position: absolute;margin-left:70px;padding: 5.5px 0px;">
															<a id="updateBtn" type="button" class="xl_btn" style="cursor:pointer" onclick="update_ss(3)">检查并更新</a>
														</div>
														<div id="xl_version_show" style="display:table-cell;float: left;position: absolute;margin-left:170px;padding: 5.5px 0px;">
															<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(12)">
																<i>当前版本：<% dbus_get_def("xraylite_basic_version_local", "未知"); %></i>
															</a>
														</div>
														<!--<div style="display:table-cell;float: left;margin-left:270px;position: absolute;padding: 5.5px 0px;">
															<a type="button" class="xl_btn" target="_blank" href="https://github.com/hq450/fancyss/blob/master/fancyxl_arm/Changelog.txt">更新日志</a>
														</div>
														<div style="display:table-cell;float: left;margin-left:350px;position: absolute;padding: 5.5px 0px;">
															<a type="button" class="xl_btn" href="javascript:void(0);" onclick="pop_help()">插件帮助</a>
														</div>-->
														<div style="display:table-cell;float: left;margin-left:270px;position: absolute;padding: 5.5px 0px;">
															<a type="button" class="xl_btn" href="javascript:void(0);" onclick="pop_help()">插件帮助</a>
														</div>
													</td>
												</tr>
                                    		</table>
                                    	</div>
                                    	<div id="xl_status1">
											<table style="margin:-1px 0px 0px 0px;" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable" >
												<tr id="xl_state">
												<th id="mode_state" width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(0)">SS运行状态</a></th>
													<td>
														<div style="display:table-cell;float: left;margin-left:0px;">
															<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(0)">
																<span id="xl_state2">国外连接 - Waiting...</span>
																<br/>
																<span id="xl_state3">国内连接 - Waiting...</span>
															</a>
														</div>
														<div style="display:table-cell;float: left;margin-left:270px;position: absolute;padding: 10.5px 0px;">
															<a type="button" class="xl_btn" style="cursor:pointer" onclick="pop_111(3)" href="javascript:void(0);">分流检测</a>
														</div>
														<div style="display:table-cell;float: left;margin-left:350px;position: absolute;padding: 10.5px 0px;">
														<a type="button" class="xl_btn" style="cursor:pointer" onclick="get_proc_status(3)" href="javascript:void(0);">详细状态</a>
														</div>
													</td>
												</tr>
											</table>
										</div>
										<div id="tablets">
											<table style="margin:10px 0px 0px 0px;border-collapse:collapse" width="100%" height="37px">
												<tr width="235px">
													<td colspan="4" cellpadding="0" cellspacing="0" style="padding:0" border="1" bordercolor="#000">
														<input id="show_btn1" class="show-btn1" style="cursor:pointer" type="button" value="账号设置" />
														<input id="show_btn1_1" class="show-btn1_1" style="cursor:pointer" type="button" value="节点管理" />
														<input id="show_btn2" class="show-btn2" style="cursor:pointer" type="button" value="全局设定" />
														<input id="show_btn3" class="show-btn3" style="cursor:pointer" type="button" value="黑白名单" />

														<input id="show_btn4" class="show-btn4" style="cursor:pointer" type="button" value="更新管理" />
														<input id="show_btn5" class="show-btn5" style="cursor:pointer" type="button" value="访问控制" />
														<input id="show_btn6" class="show-btn6" style="cursor:pointer" type="button" value="附加功能" />
														<input id="show_btn7" class="show-btn7" style="cursor:pointer" type="button" value="查看日志" />
													</td>
												</tr>
											</table>
										</div>
										<div id="vpnc_settings"  class="contentM_qis" style="box-shadow: 3px 3px 10px #000;margin-top: 50px;">
											<table class="QISform_wireless" border=0 align="center" cellpadding="5" cellspacing="0">
												<tr style="height:32px;">
													<td>		
														<table width="100%" border="0" align="left" cellpadding="0" cellspacing="0" class="vpnClientTitle">
															<tr>

													  		
													  		<td width="17%" align="center" id="v2rayTitle" onclick="tabclickhandler(3);">添加V2Ray配置</td>
															<td width="17%" align="center" id="trojanTitle" onclick="tabclickhandler(4);">添加Trojan配置</td>
													<td width="17%" align="center" id="lbTitle" onclick="lbTabClick();">添加负载均衡</td>
															
															</tr>
														</table>
													</td>
												</tr>
												<tr>
													<td>
														<!-- vpnc_pptp/l2tp start  -->
														<div id="xl_lb_form" style="display:none;">
															<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" class="FormTable">
																<tr>
																	<th width="35%">节点别名</th>
																	<td><span style="color:#aab;">负载均衡-</span><input type="text" maxlength="91" id="xl_lb_name" name="xl_lb_name" value="" class="input_xl_table" style="width:260px;" autocorrect="off" autocapitalize="off"/></td>
																</tr>
																<tr>
																	<th width="35%">调度策略</th>
																	<td>
																		<select id="xl_lb_strategy" name="xl_lb_strategy" style="width:180px;" class="input_option">
																			<option value="leastPing">最低延迟（推荐）</option>
																			<option value="roundRobin">轮询</option>
																			<option value="random">随机</option>
																		</select>
																		<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(211)"><u>说明</u></a>
																	</td>
																</tr>
																<tr>
																	<th width="35%">成员节点</th>
																	<td>
																		<div id="xl_lb_members" style="max-height:260px;overflow:auto;"></div>
																		<div style="color:#FFCC00;margin-top:6px;">选择 2-8 个 VLESS / Trojan 节点（不支持 Trojan-Go 与自定义 JSON）。按新连接分配成员，单条连接不会叠加带宽；成员出口地区不同时请勿混用敏感站点。</div>
																	</td>
																</tr>
															</table>
														</div>
														<div>
														<table id="xl_node_form_table" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" class="FormTable">
															<tr id="v2ray_use_json_tr" style="display: none;">
																<th width="35%">
																	使用json配置&nbsp;&nbsp;<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(27)"><font color="#ffcc00"><u>[说明]</u></font></a>
																</th>
																<td>
																	<input type="checkbox" id="xraylite_node_table_v2ray_use_json" name="xraylite_node_table_v2ray_use_json" onclick="verifyFields(this, 1);" >
																</td>
															</tr>
															<tr id="xl_name_support_tr" style="display: none;">
																<th>节点别名</th>
																<td>
																  	<input type="text" maxlength="64" id="xraylite_node_table_name" name="xraylite_node_table_name" value="" class="input_xl_table" style="width:342px;float:left;" autocorrect="off" autocapitalize="off"/>
																</td>
															</tr>
															<tr id="v2ray_protocol_tr" style="display: none;">
																<th width="35%">协议protocol（vmess/vless）</th>
																<td>
																	
																	<select id="xraylite_node_table_v2ray_protocol" name="xraylite_node_table_v2ray_protocol" style="width:350px;margin:0px 0px 0px 2px;" class="input_option" onchange="protocol_change_off(this.value);">
																		<option value="vmess">vmess</option>
																		<option value="vless">vless</option>														
																	</select>
																</td>
															</tr>
															<tr id="trojan_binary_tr" style="display: none;">
																<th width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(108)">协议（Trojan/Trojan-Go）</a></th>
																<td>
																	<select id="xraylite_node_table_trojan_binary" name="xraylite_node_table_trojan_binary" style="width:350px;margin:0px 0px 0px 2px;" class="input_xl_table" onchange="trojan_change_off(this.value);">
																		<option value="Trojan" >Trojan</option>

																		
																	</select>
																</td>
															</tr>
															<tr id="xl_server_support_tr" style="display: none;">
																<th>服务器地址</th>
																<td>
																	<input type="text" maxlength="64" id="xraylite_node_table_server" name="xraylite_node_table_server" value="" class="input_xl_table" style="width:342px;float:left;" autocorrect="off" autocapitalize="off"/>
																</td>
															</tr>
															<tr id="xl_port_support_tr" style="display: none;">
																<th>服务器端口</th>
																<td>
																	<input type="text" maxlength="64" id="xraylite_node_table_port" name="xraylite_node_table_port" value="" class="input_xl_table" style="width:342px;float:left;" autocomplete="off" autocorrect="off" autocapitalize="off"/>
																</td>
															</tr>
															
															<tr id="xl_passwd_support_tr" style="display: none;">
																<th>密码</th>
																<td>
																	<input type="password" maxlength="64" id="xraylite_node_table_password" name="xraylite_node_table_password" value="" class="input_xl_table" style="width:342px;float:left;" autocomplete="off" autocorrect="off" autocapitalize="off" readonly onBlur="switchType(this, false);" onFocus="switchType(this, true);this.removeAttribute('readonly');"/>
																</td>
															</tr>
															
										      				<!--===================================v2ray===========================================-->			
															<tr id="v2ray_uuid_tr" style="display: none;">
																<th width="35%" id="use_uuid_off">用户id（id）</th>
																<td>
																	<input type="text" name="xraylite_node_table_v2ray_uuid" id="xraylite_node_table_v2ray_uuid"  class="input_xl_table" style="width:342px;" maxlength="300" value=""/>
																</td>
															</tr>															
															<tr id="v2ray_alterid_tr" style="display: none;">
																<th width="35%">额外ID (Alterld)</th>
																<td>
																	<input type="text" name="xraylite_node_table_v2ray_alterid" id="xraylite_node_table_v2ray_alterid"  class="input_xl_table" style="width:342px;" maxlength="300" value=""/>
																</td>
															</tr>																
															<tr id="v2ray_security_tr" style="display: none;">
																<th width="35%">加密方式 (security)</th>
																<td>
																	<select id="xraylite_node_table_v2ray_security" name="xraylite_node_table_v2ray_security" style="width:350px;margin:0px 0px 0px 2px;" class="input_option">
																		<option value="auto">自动</option>
																		<option value="aes-128-cfb">aes-128-cfb</option>
																		<option value="aes-128-gcm">aes-128-gcm</option>
																		<option value="chacha20-poly1305">chacha20-poly1305</option>
																		<option value="none">不加密</option>
																	</select>
																</td>
															</tr>
															<tr id="v2ray_network_tr" style="display: none;">
																<th width="35%">传输协议 (network)</th>
																<td>
																	<select id="xraylite_node_table_v2ray_network" name="xraylite_node_table_v2ray_network" style="width:350px;margin:0px 0px 0px 2px;" class="input_option" onchange="flow_change_off(this.value);">
																		<option value="tcp">tcp</option>
																		<option value="kcp">kcp</option>
																		<option value="ws">ws</option>
																		<option value="h2">h2</option>
																		<option value="grpc">grpc</option>
																		<option value="xhttp">xhttp</option>
																	</select>
																</td>
															</tr>
															<tr id="v2ray_headtype_tcp_tr" style="display: none;">
																<th width="35%">tcp伪装类型 (type)</th>
																<td>
																	<select id="xraylite_node_table_v2ray_headtype_tcp" name="xraylite_node_table_v2ray_headtype_tcp" style="width:350px;margin:0px 0px 0px 2px;" class="input_option" onchange="verifyFields(this, 1);">
																		<option value="none">不伪装</option>
																		<option value="http">伪装http</option>
																	</select>
																</td>
															</tr>
															
															<tr id="v2ray_headtype_kcp_tr" style="display: none;">
															<th width="35%">kcp伪装类型 (type)</th>
															<td>
																<select id="xraylite_node_table_v2ray_headtype_kcp" name="xraylite_node_table_v2ray_headtype_kcp" style="width:350px;margin:0px 0px 0px 2px;" class="input_option" onchange="verifyFields(this, 1);">
																	<option value="none">不伪装</option>
																	<option value="srtp">伪装srtp</option>
																	<option value="utp">伪装utp</option>
																	<option value="wechat-video">伪装wechat-video</option>
																	<option value="dtls">伪装dtls</option>
																	<option value="wireguard">伪装wireguard</option>
																</select>
															</td>
														</tr>
														<tr id="v2ray_network_host_tr" style="display: none;">
																<th width="35%">伪装域名 (host)</th>
																<td>
																	<input type="text" name="xraylite_node_table_v2ray_network_host" id="xraylite_node_table_v2ray_network_host"  class="input_xl_table" placeholder="没有请留空" style="width:342px;" maxlength="300" value=""/>
																</td>
															</tr>
															<tr id="v2ray_serviceName_tr" style="display: none;">
																<th width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(120)">serviceName</a></th>
																<td>
																	<input type="text" name="xraylite_node_table_v2ray_serviceName" id="xraylite_node_table_v2ray_serviceName"  class="input_xl_table" placeholder="没有请留空" style="width:342px;" maxlength="300" value=""/>
																</td>
															</tr>															
															<tr id="v2ray_network_path_tr" style="display: none;">
																<th width="35%">路径 (path) | kcp seed</th>
																<td>
																	<input type="text" name="xraylite_node_table_v2ray_network_path" id="xraylite_node_table_v2ray_network_path"  class="input_xl_table" placeholder="没有请留空" style="width:342px;" maxlength="300" value=""/>
																</td>
															</tr>
																<tr id="v2ray_xhttp_mode_tr" style="display: none;">
																	<th width="35%">XHTTP 模式 (mode)</th>
																	<td>
																		<select id="xraylite_node_table_v2ray_xhttp_mode" name="xraylite_node_table_v2ray_xhttp_mode" style="width:350px;margin:0px 0px 0px 2px;" class="input_option" onchange="verifyFields(this, 1);">
																			<option value="auto">auto</option>
																			<option value="packet-up">packet-up</option>
																			<option value="stream-up">stream-up</option>
																			<option value="stream-one">stream-one</option>
																		</select>
																	</td>
																</tr>
																<tr id="v2ray_xhttp_extra_tr" style="display: none;">
																	<th width="35%">XHTTP Extra</th>
																	<td>
																		<textarea name="xraylite_node_table_v2ray_xhttp_extra" id="xraylite_node_table_v2ray_xhttp_extra" class="input_xl_table" style="width:342px;height:90px;" placeholder='原始 JSON，格式：{ XHTTPObject }'></textarea>
																	</td>
																</tr>
															<tr id="v2ray_network_security_tr" style="display: none;">
																<th width="35%">底层传输安全</th>
																<td>
																	<select id="xraylite_node_table_v2ray_network_security" name="xraylite_node_table_v2ray_network_security" onchange="reality_change_off(this.value);" style="width:350px;margin:0px 0px 0px 2px;" class="input_option">
																		<option value="none">关闭</option>
																		<option value="tls">tls</option>
																		<option value="reality">reality</option>
																	</select>
																</td>
															</tr>
															<tr id="v2ray_network_flow_tr" style="display: none;">
																<th width="35%">流控 (flow)</th>
																<td>
																	<select id="xraylite_node_table_v2ray_network_flow" name="xraylite_node_table_v2ray_network_flow" onchange="verifyFields(this, 1);" style="width:350px;margin:0px 0px 0px 2px;" class="input_option">
																		<option value=""></option>
																		<optgroup label="xtls-vision" id="vision_flow_opt">
																			<option value="xtls-rprx-vision">xtls-rprx-vision</option>
																			<option value="xtls-rprx-vision-udp443">xtls-rprx-vision-udp443</option>
																		</optgroup>	
																	</select>
																</td>
															</tr>
															<tr id="v2ray_network_tlshost_tr" style="display: none;">
																<th width="35%">
																	<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(110)">tls/xtls域名 (SNI)</a>
																</th>
																<td>
																	<input type="text" name="xraylite_node_table_v2ray_network_tlshost" id="xraylite_node_table_v2ray_network_tlshost" class="input_xl_table"  placeholder="没有请留空"  style="width:342px;" maxlength="300" value="" />
																</td>
															</tr>
															<tr id="xray_publicKey_tr" style="display: none;">
																<th width="35%">
																	<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(113)">公钥 (publicKey)</a>
																</th>
																<td>
																	<input type="text" name="xraylite_node_table_xray_publicKey" id="xraylite_node_table_xray_publicKey" class="input_xl_table"  placeholder="没有请留空"  style="width:342px;" maxlength="300" value="" />
																</td>
															</tr>
															<tr id="xray_shortId_tr" style="display: none;">
																<th width="35%">
																	<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(115)">shortId</a>
																</th>
																<td>
																	<input type="text" name="xraylite_node_table_xray_shortId" id="xraylite_node_table_xray_shortId" class="input_xl_table"  placeholder="没有请留空"  style="width:342px;" maxlength="300" value="" />
																</td>
															</tr>
															<tr id="trojan_network_tr" style="display: none;">
															<th width="35%">使用ws传输 (Trojan-Go)</th>
															<td>
																<select id="xraylite_node_table_trojan_network" name="xraylite_node_table_trojan_network" style="width:350px;margin:0px 0px 0px 2px;" class="input_option" onchange="network_change_off(this.value);">
																	<option value="0">关闭</option>
																	<option value="1">开启</option>
																</select>
															</td>
														</tr>
														<tr id="trojan_sni_tr" style="display: none;">
																<th width="35%">
																	<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(110)">tls/xtls域名 (SNI)</a>
																</th>
																<td>
																	<input type="text" name="xraylite_node_table_trojan_sni" id="xraylite_node_table_trojan_sni" class="input_xl_table"  placeholder="没有请留空"  style="width:342px;" maxlength="300" value="" />
																</td>
															</tr>
															<tr id="fingerprint_tr" style="display: none;">
																<th width="35%">
																	<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(114)">指纹 (fingerprint)</a>
																</th>															
																<td>
																	<select id="xraylite_node_table_fingerprint" name="xraylite_node_table_fingerprint" onchange="verifyFields(this, 1);" style="width:350px;margin:0px 0px 0px 2px;" class="input_option">
																		<option value="">关闭</option>
																		<option value="firefox">firefox</option>
																		<option value="chrome">chrome</option>
																		<option value="ios">ios</option>
																		<option value="safari">safari</option>
																		<option value="android">android</option>
																		<option value="edge">edge</option>
																		<option value="360">360</option>
																		<option value="qq">qq</option>
																		<option value="random">random</option>
																		<option value="randomized">randomized</option>
																	</select>
																</td>
															</tr>	
															<tr id="allowinsecure_tr" style="display: none;">
																<th width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(112)">允许不安全</a></th>
																<td>
																	<input type="checkbox" id="xraylite_node_table_allowinsecure" name="xraylite_node_table_allowinsecure" onclick="verifyFields(this, 1);" value="0">
																</td>
															</tr>	
															<tr id="fragment_tr" style="display: none;">
																<th width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(117)">开启片段</a></th>
																<td>
																	<input type="checkbox" id="xraylite_node_table_fragment" name="xraylite_node_table_fragment" onclick="verifyFields(this, 1);" value="0">
																</td>
															</tr>																													
															<tr id="v2ray_mux_enable_tr" style="display: none;">
																<th width="35%">多路复用 (Mux)</th>
																<td>
																	<input type="checkbox" id="xraylite_node_table_v2ray_mux_enable" name="xraylite_node_table_v2ray_mux_enable" onclick="verifyFields(this, 1);" value="0">
																</td>
															</tr>
															<tr id="v2ray_mux_concurrency_tr" style="display: none;">
																<th width="35%">Mux并发连接数</th>
																<td>
																	<input type="text" name="xraylite_node_table_v2ray_mux_concurrency" id="xraylite_node_table_v2ray_mux_concurrency"  class="input_xl_table" style="width:342px;" maxlength="300" value=""/>
																</td>
															</tr>
															<tr id="v2ray_json_tr" style="display: none;">
																<th width="35%">v2ray json</th>
																<td>
																	<textarea placeholder="# 此处填入v2ray json，内容可以是标准的也可以是压缩的
																	# 请保证你json内的outbound配置正确！！！
																	# ------------------------------------
																	# 同样支持vmess://链接填入，格式如下：
																	vmess://ew0KICAidiI6ICIyIiwNCiAgInBzIjogIjIzMyIsDQogICJhZGQiOiAiMjMzLjIzMy4yMzMuMjMzIiwNCiAgInBvcnQiOiAiMjMzIiwNCiAgImlkIjogImFlY2EzYzViLTc0NzktNDFjMy1hMWUzLTAyMjkzYzg2Y2EzOCIsDQogICJhaWQiOiAiMjMzIiwNCiAgIm5ldCI6ICJ3cyIsDQogICJ0eXBlIjogIm5vbmUiLA0KICAiaG9zdCI6ICJ3d3cuMjMzLmNvbSIsDQogICJwYXRoIjogIi8yMzMiLA0KICAidGxzIjogInRscyINCn0=" rows="32" style="width:99%; font-family:'Lucida Console'; font-size:12px;background:#475A5F;color:#FFFFFF;" id="xraylite_node_table_v2ray_json" name="xraylite_node_table_v2ray_json" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false" title=""></textarea>
																</td>
															</tr>
															</table>
												 		</div>
													</td>
												</tr>

											</table>
											<div style="margin-top:5px;padding-bottom:10px;width:100%;text-align:center;">
												<input class="button_gen" style="margin-left: 160px;" type="button" onclick="cancel_add_rule();" id="cancelBtn" value="返回">
												<input id="add_node" class="button_gen" type="button" onclick="add_xl_node_conf(save_flag);" value="添加">
												<input id="edit_node" style="display: none;" class="button_gen" type="button" onclick="edit_xl_node_conf(save_flag);" value="修改">
																<input id="lb_save_btn" style="display: none;" class="button_gen" type="button" onclick="saveLbNode();" value="添加">	
												<a id="continue_add" style="display: none;margin-left: 20px;"><input id="continue_add_box" type="checkbox"  />连续添加</a>
											</div>	
										      <!--===================================Ending of vpnc setting Content===========================================-->			
										</div>
										
										<div id="xl_lb_dialog" style="display:none;position:fixed;top:15%;left:50%;transform:translateX(-50%);width:min(620px,92vw);background:#2b3d47;border:1px solid #667d88;z-index:9999;padding:16px;box-shadow:0 4px 24px #000;">
											<h3 style="margin:0 0 10px;">编辑负载均衡节点</h3>
											<input type="hidden" id="xl_lb_dlg_id"/>
											<div style="margin:6px 0;">名称前缀：负载均衡-<input id="xl_lb_dlg_name" type="text" maxlength="91" style="width:220px;"/></div>
											<div style="margin:6px 0;">调度策略：<select id="xl_lb_dlg_strategy" class="input_option"><option value="leastPing">leastPing（最低延迟，推荐）</option><option value="roundRobin">roundRobin（轮询）</option><option value="random">random（随机）</option></select>&nbsp;<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(211)"><u>说明</u></a></div>
											<div style="margin:6px 0;">成员节点（2-8 个）：<div id="xl_lb_dlg_members" style="margin-top:4px;max-height:220px;overflow:auto;"></div></div>
											<div style="margin-top:12px;"><input type="button" class="button_gen" value="保存" onclick="saveLbDialog();"/>&nbsp;<input type="button" class="button_gen" value="关闭" onclick="$('#xl_lb_dialog').hide();"/></div>
											<p style="color:#FFCC00;margin:8px 0 0;">按新连接分配成员，单条连接不会叠加带宽；成员出口地区不同时请勿混用敏感站点。</p>
										</div>
										<!--=====bacic show =====-->
										<div id="tablet_1">
											<table style="margin:-1px 0px 0px 0px;" width="100%" border="0" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable" >
												<tr id="node_select">
													<th width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(15)">节点选择</a></th>
													<td>
														<select id="xraylite_conf_node" name="xraylite_conf_node" style="width:auto;min-width:164px;max-width:300px;margin:0px 0px 0px 2px;" class="input_option" onchange="xl_node_sel();" ></select>
													</td>
												<!--== <th width="15%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(15)">分享节点</a></th>===-->
												</tr>
												<tr id="lb_strategy_basic_tr" style="display: none;">
													<th width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(211)">调度策略</a></th>
													<td>
														<select id="xraylite_basic_lb_strategy" name="xraylite_basic_lb_strategy" style="width:200px;margin:0px 0px 0px 2px;" class="input_option">
															<option value="leastPing">leastPing（最低延迟，推荐）</option>
															<option value="roundRobin">roundRobin（轮询）</option>
															<option value="random">random（随机）</option>
														</select>
													</td>
												</tr>
												<tr id="lb_members_basic_tr" style="display: none;">
													<th width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(211)">成员节点（2-8 个）</a></th>
													<td>
														<div id="xl_basic_lb_members" style="line-height:22px;"></div>
														<div style="color:#FFCC00;margin-top:6px;">按新连接分配成员，单条连接不会叠加带宽；成员出口地区不同时请勿混用敏感站点。修改后点击页面底部「保存&amp;应用」生效。</div>
													</td>
												</tr>
												<tr id="v2ray_use_json_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(27)"><font color="#ffcc00">使用json配置</font></a>
													</th>
													<td>
														<input type="checkbox" id="xraylite_basic_v2ray_use_json" name="xraylite_basic_v2ray_use_json" onclick="verifyFields(this, 1);" value="0">
													</td>
												</tr>
																				
												<tr id="v2ray_protocol_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(109)"><font color="#ffcc00">协议protocol（vmess/vless）</font></a>
													</th>
													<td>
														
														<select id="xraylite_basic_v2ray_protocol" name="xraylite_basic_v2ray_protocol" style="width:164px;margin:0px 0px 0px 2px;" class="input_option"  onchange="protocol_change_on(this.value);">
															<option value="vmess">vmess</option>
															<option value="vless">vless</option>
														<!--	<option value="trojan">trojan</option>-->
														</select>
													</td>
												</tr>
												<tr id="trojan_binary_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(108)"><font color="#ffcc00">协议（Trojan/Trojan-Go）</font></a>
													</th>
													<td>
														<select id="xraylite_basic_trojan_binary" name="xraylite_basic_trojan_binary" style="width:164px;margin:0px 0px 0px 2px;" class="input_option"  onchange="verifyFields(this, 1);">
															<option value="Trojan">Trojan</option>

															
														</select>
													</td>
												</tr>
												<tr id="server_tr">
													<th id="server_th" width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(2)">服务器</a></th>
													<td>
														<input type="text" class="input_xl_table" id="xraylite_basic_server" name="xraylite_basic_server" maxlength="100" value=""/>
													</td>
												</tr>
												<tr id="port_tr">
													<th id="port_th" width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(3)">服务器端口</a></th>
													<td>
														<input type="text" class="input_xl_table" id="xraylite_basic_port" name="xraylite_basic_port" maxlength="100" value="" />
													</td>
												</tr>
												
												<tr id="paxl_tr">
													<th id="paxl_th" width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(4)">密码</a></th>
													<td>
														<input type="password" name="xraylite_basic_password" id="xraylite_basic_password" class="input_xl_table" autocomplete="off" autocorrect="off" autocapitalize="off" maxlength="100" value="" readonly onBlur="switchType(this, false);" onFocus="switchType(this, true);this.removeAttribute('readonly');"/>
													</td>
												</tr>											
												
										      	<!--===================================v2ray===========================================-->			
												<tr id="v2ray_uuid_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(49)"><font color="#ffcc00" id="use_uuid_on">用户id（id）</font></a>
													</th>
													<td>
														<input type="text" name="xraylite_basic_v2ray_uuid" id="xraylite_basic_v2ray_uuid"  class="input_xl_table" style="width:300px;" maxlength="300" value="" readonly onBlur="switchType(this, false);" onFocus="switchType(this, true);this.removeAttribute('readonly');"/>
													</td>
												</tr>															
												<tr id="v2ray_alterid_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(48)"><font color="#ffcc00">额外ID (Alterld)</font></a>
													</th>
													<td>
														<input type="text" name="xraylite_basic_v2ray_alterid" id="xraylite_basic_v2ray_alterid"  class="input_xl_table" maxlength="300" value=""/>
													</td>
												</tr>			
												<tr id="v2ray_security_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(47)"><font color="#ffcc00">加密方式 (security)</font></a>
													</th>
													<td>
														<select id="xraylite_basic_v2ray_security" name="xraylite_basic_v2ray_security" style="width:164px;margin:0px 0px 0px 2px;" class="input_option">
															<option value="none">不加密</option>
															<option value="auto">自动</option>
															<option value="aes-128-cfb">aes-128-cfb</option>
															<option value="aes-128-gcm">aes-128-gcm</option>
															<option value="chacha20-poly1305">chacha20-poly1305</option>
														</select>
													</td>
												</tr>
												<tr id="v2ray_network_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(35)"><font color="#ffcc00">传输协议 (network)</font></a>
													</th>
													<td>
														<select id="xraylite_basic_v2ray_network" name="xraylite_basic_v2ray_network" style="width:164px;margin:0px 0px 0px 2px;" class="input_option" onchange="verifyFields(this, 1);">
															<option value="tcp">tcp</option>
															<option value="kcp">kcp</option>
															<option value="ws">ws</option>
															<option value="h2">h2</option>
															<option value="grpc">grpc</option>
															<option value="xhttp">xhttp</option>
														</select>
													</td>
												</tr>
												
												<tr id="v2ray_headtype_tcp_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(36)"><font color="#ffcc00">&nbsp;&nbsp;* tcp伪装类型 (type)</font></a>
													</th>
													<td>
														<select id="xraylite_basic_v2ray_headtype_tcp" name="xraylite_basic_v2ray_headtype_tcp" style="width:164px;margin:0px 0px 0px 2px;" class="input_option" onchange="verifyFields(this, 1);">
															<option value="none">不伪装</option>
															<option value="http">伪装http</option>
														</select>
													</td>
												</tr>
												
												<tr id="v2ray_headtype_kcp_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(36)"><font color="#ffcc00">&nbsp;&nbsp;* kcp伪装类型 (type)</font></a>
													</th>
													<td>
														<select id="xraylite_basic_v2ray_headtype_kcp" name="xraylite_basic_v2ray_headtype_kcp" style="width:164px;margin:0px 0px 0px 2px;" class="input_option" onchange="verifyFields(this, 1);">
															<option value="none">不伪装</option>
															<option value="srtp">伪装srtp</option>
															<option value="utp">伪装utp</option>
															<option value="wechat-video">伪装wechat-video</option>
															<option value="dtls">伪装dtls</option>
															<option value="wireguard">伪装wireguard</option>
														</select>
													</td>
												</tr>
												<tr id="v2ray_network_host_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(28)"><font color="#ffcc00">&nbsp;&nbsp;* 伪装域名 (host)</font></a>
													</th>
													<td>
														<input type="text" name="xraylite_basic_v2ray_network_host" id="xraylite_basic_v2ray_network_host" class="input_xl_table" style="width:300px;" placeholder="没有请留空" maxlength="300" value=""/>
													</td>
												</tr>
												<tr id="v2ray_network_path_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(29)"><font color="#ffcc00">&nbsp;&nbsp;* 路径 (path) | kcp seed</font></a>
													</th>
													<td>
														<input type="text" name="xraylite_basic_v2ray_network_path" id="xraylite_basic_v2ray_network_path" class="input_xl_table" style="width:300px;" placeholder="没有请留空" maxlength="300" value=""/>
													</td>
												</tr>
												<tr id="v2ray_xhttp_mode_basic_tr" style="display: none;">
													<th width="35%"><font color="#ffcc00">&nbsp;&nbsp;* XHTTP 模式 (mode)</font></th>
													<td>
														<select id="xraylite_basic_v2ray_xhttp_mode" name="xraylite_basic_v2ray_xhttp_mode" style="width:164px;margin:0px 0px 0px 2px;" class="input_option" onchange="verifyFields(this, 1);">
															<option value="auto">auto</option>
															<option value="packet-up">packet-up</option>
															<option value="stream-up">stream-up</option>
															<option value="stream-one">stream-one</option>
														</select>
													</td>
												</tr>
												<tr id="v2ray_xhttp_extra_basic_tr" style="display: none;">
													<th width="35%"><font color="#ffcc00">&nbsp;&nbsp;* XHTTP Extra</font></th>
													<td>
														<textarea name="xraylite_basic_v2ray_xhttp_extra" id="xraylite_basic_v2ray_xhttp_extra" class="input_xl_table" style="width:300px;height:90px;" placeholder='原始 JSON，格式：{ XHTTPObject }'></textarea>
													</td>
												</tr>
												<tr id="v2ray_serviceName_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(120)"><font color="#ffcc00">&nbsp;&nbsp;* 服务名称 (ServiceName)</font></a>
													</th>
													<td>
														<input type="text" name="xraylite_basic_v2ray_serviceName" id="xraylite_basic_v2ray_serviceName" class="input_xl_table"  maxlength="300" value=""/>
													</td>
												</tr>
												<tr id="v2ray_network_security_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(30)"><font color="#ffcc00">底层传输安全</font></a>
													</th>
													<td>
														<select id="xraylite_basic_v2ray_network_security" name="xraylite_basic_v2ray_network_security" onchange="verifyFields(this, 1);" style="width:164px;margin:0px 0px 0px 2px;" class="input_option">
															<option value="none">关闭</option>
															<option value="tls">tls</option>
															<option value="reality">reality</option>
														</select>
													</td>
												</tr>
												<tr id="v2ray_network_flow_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);"onclick="openssHint(111)"><font color="#ffcc00">流控 (flow)</font></a>
													</th>
													<td>
														<select id="xraylite_basic_v2ray_network_flow" name="xraylite_basic_v2ray_network_flow" onchange="verifyFields(this, 1);" style="width:164px;margin:0px 0px 0px 2px;" class="input_option">
															<option value=""></option>
															<optgroup label="xtls-vision" id="vision_flow_opt_basic">
																<option value="xtls-rprx-vision">xtls-rprx-vision</option>
																<option value="xtls-rprx-vision-udp443">xtls-rprx-vision-udp443</option>
															</optgroup>	
														</select>
													</td>
												</tr>
												<tr id="xray_publicKey_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(113)"><font color="#ffcc00">公钥 (publicKey)</font></a>
													</th>
													<td>
														<input type="text" name="xraylite_basic_xray_publicKey" id="xraylite_basic_xray_publicKey" class="input_xl_table" style="width:300px;" placeholder="没有请留空" maxlength="300" value=""/>
													</td>
												</tr>
												<tr id="xray_shortId_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(115)"><font color="#ffcc00">shortId</font></a>
													</th>
													<td>
														<input type="text" name="xraylite_basic_xray_shortId" id="xraylite_basic_xray_shortId" class="input_xl_table" style="width:300px;" placeholder="没有请留空" maxlength="300" value=""/>
<input type="hidden" id="xraylite_basic_kind" name="xraylite_basic_kind" value=""/>
<input type="hidden" id="xraylite_basic_lb_members" name="xraylite_basic_lb_members" value=""/>
													</td>
												</tr>
												<tr id="v2ray_network_tlshost_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(110)"><font color="#ffcc00">tls/xtls域名 (SNI)</font></a>
													</th>
													<td>
														<input type="text" name="xraylite_basic_v2ray_network_tlshost" id="xraylite_basic_v2ray_network_tlshost" class="input_xl_table" style="width:300px;" placeholder="没有请留空" maxlength="300" value=""/>
													</td>
												</tr>

												<tr id="trojan_network_basic_tr" style="display: none;">
													<th width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(119)">使用 WebSocket 传输（Trojan-Go）</a></th>
													<td>
														<select id="xraylite_basic_trojan_network" name="xraylite_basic_trojan_network" style="width:164px;margin:0px 0px 0px 2px;" class="input_option" onchange="verifyFields(this, 1);">
															<option value="0">关闭</option>
															<option value="1">开启</option>
														</select>
													</td>
												</tr>
												<tr id="trojan_sni_basic_tr" style="display: none;">												
													<th width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(110)">tls/xtls域名 (SNI)</a></th>
													<td>
														<input type="text" name="xraylite_basic_trojan_sni" id="xraylite_basic_trojan_sni" class="input_xl_table"  style="width:300px;" placeholder="没有请留空" maxlength="300" value=""/>
													</td>
												</tr>
												<tr id="fingerprint_basic_tr" style="display: none;">
													<th width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(114)">指纹 (fingerprint)</a></th>							
													<td>
														<select id="xraylite_basic_fingerprint" name="xraylite_basic_fingerprint" onchange="verifyFields(this, 1);" style="width:164px;margin:0px 0px 0px 2px;" class="input_option">
															<option value="">关闭</option>
															<option value="firefox">firefox</option>
															<option value="chrome">chrome</option>
															<option value="ios">ios</option>
															<option value="safari">safari</option>
															<option value="android">android</option>
															<option value="edge">edge</option>
															<option value="360">360</option>
															<option value="qq">qq</option>
															<option value="random">random</option>
															<option value="randomized">randomized</option>
														</select>
													</td>
												</tr>
												<tr id="allowinsecure_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(112)">允许不安全</a>
													</th>
													<td>
														<input type="checkbox" id="xraylite_basic_allowinsecure" name="xraylite_basic_allowinsecure" onclick="verifyFields(this, 1);" value="0">
													</td>
												</tr>
												<tr id="fragment_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(117)">开启片段</a>
													</th>
													<td>
														<input type="checkbox" id="xraylite_basic_fragment" name="xraylite_basic_fragment" onclick="verifyFields(this, 1);" value="0">
													</td>
												</tr>
												<tr id="v2ray_mux_enable_basic_tr" style="display: none;">
													<th width="35%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(31)"><font color="#ffcc00">多路复用 (Mux)</font></a>
													</th>
													<td>
														<input type="checkbox" id="xraylite_basic_v2ray_mux_enable" name="xraylite_basic_v2ray_mux_enable" onclick="verifyFields(this, 1);" value="0">
													</td>
												</tr>
												<tr id="v2ray_mux_concurrency_basic_tr" style="display: none;">
													<th width="35%">
													<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(32)"><font color="#ffcc00">Mux并发连接数</font></a>
													</th>
													<td>
														<input type="text" name="xraylite_basic_v2ray_mux_concurrency" id="xraylite_basic_v2ray_mux_concurrency"  class="input_xl_table" maxlength="300" value=""/>
													</td>
												</tr>
												<tr id="v2ray_json_basic_tr" style="display: none;">
													<th width="35%">v2ray json</th>
													<td>
														<textarea  placeholder="# 此处填入v2ray json，内容可以是标准的也可以是压缩的
																	# 请保证你json内的outbound配置正确！！！
																	# ------------------------------------
																	# 同样支持vmess://链接填入，格式如下：
																	vmess://ew0KICAidiI6ICIyIiwNCiAgInBzIjogIjIzMyIsDQogICJhZGQiOiAiMjMzLjIzMy4yMzMuMjMzIiwNCiAgInBvcnQiOiAiMjMzIiwNCiAgImlkIjogImFlY2EzYzViLTc0NzktNDFjMy1hMWUzLTAyMjkzYzg2Y2EzOCIsDQogICJhaWQiOiAiMjMzIiwNCiAgIm5ldCI6ICJ3cyIsDQogICJ0eXBlIjogIm5vbmUiLA0KICAiaG9zdCI6ICJ3d3cuMjMzLmNvbSIsDQogICJwYXRoIjogIi8yMzMiLA0KICAidGxzIjogInRscyINCn0=" rows="40" style="width:99%; font-family:'Lucida Console'; font-size:12px;background:#475A5F;color:#FFFFFF;" id="xraylite_basic_v2ray_json" name="xraylite_basic_v2ray_json" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false" title=""></textarea>
													</td>
												</tr>
												<tr id="v2ray_binary_update_tr" style="display: none;">
													<th width="35%">其它</th>
													<td>
														<a type="button" class="xl_btn" style="cursor:pointer" onclick="xraylite_binary_update(2)">更新Xray内核</a>
													</td>
												</tr>
											</table>
										</div>
										<!-- 节点面板 -->
										<div id="xl_node_list_table_th" style="display: none; height:40px;margin:-1px 0px 0px 0px">
											<table style="margin:-1px 0px 0px 0px;table-layout:fixed;" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable1">
												<tr height="40px">
													<th style="width:150px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(17)">节点名称</a></th>
													<th style="width:120px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(18)">服务器地址</a></th>
													<th style="width:61px;">端口</th>
													<th style="width:86px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(19)">延迟评分</a></th>
													<th style="width:33px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(21)">编辑</a></th>
													<th style="width:33px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(22)">删除</a></th>
													<th style="width:65px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(23)">使用</a></th>
												</tr>
											</table>
										</div>
										<div id="xl_node_list_table_td" style="display: none;">
											<div id="xl_node_list_table_main" style="width:748px;">
												<table id="xl_node_list_table" style="margin:-1px 0px 0px 0px;" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable1">
													<tr id="hide_when_folw" height="40px" style="display: none;">
														<th style="width:150px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(17)">节点名称</a></th>
														<th style="width:120px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(18)">服务器地址</a></th>
														<th style="width:61px;">端口</th>
														<th style="width:86px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(19)">延迟评分</a></th>
														<th style="width:33px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(21)">编辑</a></th>
														<th style="width:33px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(22)">删除</a></th>
														<th style="width:65px;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(23)">使用</a></th>
													</tr>
												</table>
											</div>
										</div>
										<div id="xl_node_list_table_btn" style="display: none;width: 100%;">
											<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable">
												<tr>
													<th style="width:20%;">延迟测试</th>
													<td>
														<select id="xraylite_conf_test_node" name="xraylite_conf_test_node" style="width:124px;margin:0px 0px 0px 2px;" class="input_option">
														</select>
														<select id="xraylite_conf_test_domain" name="xraylite_conf_test_domain" style="width:160px;margin:0px 0px 0px 2px;" class="input_option">
															<option class="content_input_fd" value="https://www.google.com.hk/">google</option>
															<option class="content_input_fd" value="https://www.gstatic.com/generate_204">gstatic</option>
														</select>
														<input class="xl_btn" style="cursor:pointer;" onClick="remove_test()" type="button" value="清空结果"/>
														<input class="xl_btn" style="cursor:pointer;" onClick="web_test()" type="button" value="开始测试"/>
													</td>
												</tr>
											</table>
											<table>
												<tr>
													<td>
														<div id="node_return_button" class="apply_gen" style="margin-left: 188px;;float: left;">
															<input id="add_xl_node" class="button_gen" onClick="Add_profile()" type="button" value="添加节点"/>
														</div>
													</td>
												</tr>
											</table>
										</div>
										<!--=====tablet_2=====-->
										<div id="tablet_2" style="display: none;">
											<table style="margin:-1px 0px 0px 0px;" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable">
												<colgroup><col style="width:22%"><col></colgroup>
												<tr id="mode_select">
													<th width="20%">
														<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(1)">模式</a>
														</th>
													<td>
														<select id="xraylite_basic_mode" name="xraylite_basic_mode" style="width:164px;margin:0px 0px 0px 2px;" class="input_option" onchange="verifyFields(this, 1);" >
															<option value="1">【1】 gfwlist模式</option>
															<option value="2">【2】 大陆白名单模式</option>
															<option value="3">【3】 游戏模式</option>
															<option value="5">【4】 全局代理模式</option>
															<option value="6">【5】 回国模式</option>
														</select>
													</td>
												</tr>
												<tr id="dns_plan_china">
													<th width="20%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(25)">国内 DNS</a></th>
													<td id="dns_plan_china_td">
														<select id="xraylite_dns_china" name="xraylite_dns_china" class="input_option" onchange="update_visibility();" >
															<option value="1" selected>运营商DNS【自动获取】</option>
															<option value="2">阿里DNS1【223.5.5.5】</option>
															<option value="3">阿里DNS2【223.6.6.6】</option>
															<option value="8">oneDNS1【117.50.11.11】</option>
															<option value="9">oneDNS2【117.50.22.22】</option>
															<option value="10">百度DNS【180.76.76.76】</option>
															<option value="11">DNSpod DNS【119.29.29.29】</option>
															<option value="12">自定义</option>
														</select>
														<input type="text" class="input_xl_table" id="xraylite_dns_china_user" name="xraylite_dns_china_user" value="">
													</td>
												</tr>
												<tr id="dns_plan_foreign">
													<th width="20%">
														国外 DNS <a class="hintstyle" href="javascript:void(0);" onclick="openssHint(26)"><font color="#ffcc00"><u>[说明]</u></font></a>
													</th>
													<td>
														<select id="xraylite_foreign_dns" name="xraylite_foreign_dns" class="input_option" style="width:280px" onchange="update_visibility();" >
															<option value="10">xl_dns 分流 + DoH【推荐】</option>
															<option value="6">xl_dns 纯 DoH</option>
														</select>
													</td>
												</tr>
											<tr id="dns_plan_doh" style="display: none;">
												<th width="20%">DoH 服务器</th>
												<td>
													<select id="xraylite_doh_preset" name="xraylite_doh_preset" class="input_option" style="width:280px" onchange="updateDohPreset();" title="选预设会自动填入地址；选自定义可自行填写">
														<option value="cloudflare">Cloudflare</option>
														<option value="google">Google</option>
														<option value="quad9">Quad9</option>
														<option value="adguard">AdGuard</option>
														<option value="custom">自定义</option>
													</select>
													<div style="margin-top:6px;">
														<input type="text" class="input_xl_table" id="xraylite_doh_primary" name="xraylite_doh_primary" style="width:520px" placeholder="https://... DoH 地址，选预设自动填充" title="DoH 查询地址；需为 JSON API 格式">
													</div>
													<div style="margin-top:6px;">
														<label style="margin-right:24px;" title="DoH 请求经 Xray 代理出站，绕开 UDP 限制，推荐开启"><input type="checkbox" id="xraylite_doh_via_proxy" name="xraylite_doh_via_proxy" checked/> 经代理（推荐）</label>
														<label title="向 DoH 服务器发送 EDNS Client Subnet，改善 CDN 解析"><input type="checkbox" id="xraylite_doh_ecs" name="xraylite_doh_ecs"/> 发送 ECS</label>
													</div>
												</td>
											</tr>
															<tr id="dns_plan_chinadnsng" style="display: none;">
																<th width="20%">xl_dns 参数</th>
																<td>
																	<table width="100%" border="0" cellpadding="3" cellspacing="0" style="font-size:12px;">
																		<tr>
																			<td width="33%" title="DNS 缓存条数，0=关闭，默认 4096">缓存容量 <input type="text" class="input_xl_table" id="xraylite_chinadnsng_cache" name="xraylite_chinadnsng_cache" style="width:64px" value="4096"> 条</td>
																			<td width="33%" title="缓存过期后仍可使用的秒数，0=关闭，默认 3600">stale 缓存 <input type="text" class="input_xl_table" id="xraylite_chinadnsng_cache_stale" name="xraylite_chinadnsng_cache_stale" style="width:64px" value="3600"> 秒</td>
																			<td title="判定缓存条数，0=关闭，默认 4096">判定缓存 <input type="text" class="input_xl_table" id="xraylite_chinadnsng_verdict_cache" name="xraylite_chinadnsng_verdict_cache" style="width:64px" value="4096"> 条</td>
																		</tr>
																		<tr>
																			<td title="缓存到期前按比例提前刷新，0=关闭">预刷新 <input type="text" class="input_xl_table" id="xraylite_chinadnsng_cache_refresh" name="xraylite_chinadnsng_cache_refresh" style="width:64px" value="0"> %</td>
																			<td title="等待上游回复的秒数，范围 1-60，默认 5">上游超时 <input type="text" class="input_xl_table" id="xraylite_chinadnsng_timeout" name="xraylite_chinadnsng_timeout" style="width:64px" value="5"> 秒</td>
																			<td title="向两个上游重复查询的次数，范围 1-5，默认 1">重复次数 <input type="text" class="input_xl_table" id="xraylite_chinadnsng_repeat" name="xraylite_chinadnsng_repeat" style="width:64px" value="1"> 次</td>
																		</tr>
																		<tr>
																			<td colspan="3" title="none：用 IP 校验判定；chn：未命中按国内处理；gfw：未命中按国外处理">默认标签 <select id="xraylite_chinadnsng_default_tag" name="xraylite_chinadnsng_default_tag" class="input_option" style="width:220px">
																				<option value="none">none（IP校验，推荐）</option>
																				<option value="chn">chn（未命中走国内）</option>
																				<option value="gfw">gfw（未命中走国外）</option>
																			</select></td>
																		</tr>
																		<tr><td colspan="3" style="padding-top:6px;">
																			<label style="margin-right:20px;white-space:nowrap;" title="过滤 AAAA 查询，减少 IPv6 解析异常"><input type="checkbox" id="xraylite_chinadnsng_noipv6" name="xraylite_chinadnsng_noipv6" checked/> 屏蔽IPv6(AAAA)</label>
																			<label style="margin-right:20px;white-space:nowrap;" title="国内域名优先采用国内 DNS 结果"><input type="checkbox" id="xraylite_chinadnsng_chnfirst" name="xraylite_chinadnsng_chnfirst" checked/> 国内域名优先</label>
																			<label style="margin-right:20px;white-space:nowrap;" title="复用本地监听端口"><input type="checkbox" id="xraylite_chinadnsng_reuseport" name="xraylite_chinadnsng_reuseport"/> 复用端口</label>
																			<label style="margin-right:20px;white-space:nowrap;" title="上游返回无 IP 时按国内域名处理"><input type="checkbox" id="xraylite_chinadnsng_noip" name="xraylite_chinadnsng_noip"/> 无IP应答视为国内</label>
																		</td></tr>
																	</table>
																</td>
															</tr>
												<tr>
													<th>DNS劫持&nbsp;&nbsp;<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(106)"><font color="#ffcc00"><u>[说明]</u></font></a></th>
													<td>
														<input type="checkbox" id="xraylite_basic_dns_hijack" onclick="verifyFields(this, 1);" checked="" />
													</td>
												</tr>
												<tr>
													<th>节点域名解析 DNS&nbsp;&nbsp;<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(107)"><font color="#ffcc00"><u>[说明]</u></font></a></th>
													<td>
														<select id="xraylite_basic_server_resolver" name="xraylite_basic_server_resolver" class="input_option" onchange="update_visibility();" >
															<option value="1" selected>运营商DNS【自动获取】</option>
															<option value="2">阿里DNS1【223.5.5.5】</option>
															<option value="3">阿里DNS2【223.6.6.6】</option>
															<option value="8">oneDNS1【117.50.11.11】</option>
															<option value="9">oneDNS2【117.50.22.22】</option>
															<option value="10">百度DNS【180.76.76.76】</option>
															<option value="11">DNSpod DNS【119.29.29.29】</option>
															<option value="12">自定义</option>
														</select>
														<input type="text" class="input_xl_table" id="xraylite_basic_server_resolver_user" name="xraylite_basic_server_resolver_user" value="">
													</td>
												</tr>
												<tr>
												<th width="20%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(34)">自定义dnsmasq</a></th>
													<td>
														<textarea placeholder="# 填入自定义的dnsmasq设置，一行一个
# 例如hosts设置：
address=/weibo.com/2.2.2.2
# 防DNS劫持设置：
bogus-nxdomain=220.250.64.18" rows="12" style="width:99%; font-family:'Lucida Console'; font-size:12px;background:#475A5F;color:#FFFFFF;" id="xraylite_dnsmasq" name="xraylite_dnsmasq" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false" title=""></textarea>
													</td>
												</tr>
												<tr>
													<th>同步UDP与TCP&nbsp;&nbsp;<a class="hintstyle" href="javascript:void(0);" onclick="openssHint(116)"><font color="#ffcc00"><u>[说明]</u></font></a></th>
													<td>
														<input type="checkbox" id="xraylite_basic_udp_sync" onclick="verifyFields(this, 1);" />
													</td>
												</tr>
											</table>
										</div>
										<!--=====tablet_3=====-->
<div id="tablet_3" style="display: none;">
											<table style="margin:-1px 0px 0px 0px;" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable">
												<tr id="xraylite_wan_white_ip_tr">
													<th width="20%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(38)">IP/CIDR白名单</a><br>
														<br>
														<font color="#ffcc00">添加不需要走代理的外网ip地址</font>
													</th>
													<td>
														<textarea placeholder="# 填入不需要走代理的外网ip地址，一行一个，格式（IP/CIDR）如下
2.2.2.2
3.3.3.3
4.4.4.4/24" cols="50" rows="7" id="xraylite_wan_white_ip" name="xraylite_wan_white_ip" style="width:99%; font-family:'Lucida Console'; font-size:12px;background:#475A5F;color:#FFFFFF;" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false"></textarea>
													</td>
												</tr>
												<tr id="xraylite_wan_white_domain_tr">
													<th width="20%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(39)">域名白名单</a><br>
														<br>
														<font color="#ffcc00">添加不需要走代理的域名</font>
													</th>
													<td>
														<textarea placeholder="# 填入不需要走代理的域名，一行一个，格式如下：
google.com
facebook.com
# 需要清空电脑DNS缓存，才能立即看到效果。" cols="50" rows="7" id="xraylite_wan_white_domain" name="xraylite_wan_white_domain" style="width:99%; font-family:'Lucida Console'; font-size:12px;background:#475A5F;color:#FFFFFF;" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false"></textarea>
													</td>
												</tr>
												<tr id="xraylite_wan_black_ip_tr">
													<th width="20%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(40)">IP/CIDR黑名单</a><br>
														<br>
														<font color="#ffcc00">添加需要强制走代理的外网ip地址</font>
													</th>
													<td>
														<textarea placeholder="# 填入需要强制走代理的外网ip地址，一行一个，格式（IP/CIDR）如下：
5.5.5.5
6.6.6.6
7.7.7.7/8" cols="50" rows="7" id="xraylite_wan_black_ip" name="xraylite_wan_black_ip" style="width:99%; font-family:'Lucida Console'; font-size:12px;background:#475A5F;color:#FFFFFF;" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false"></textarea>
													</td>
												</tr>
												<tr id="xraylite_wan_black_domain_tr">
													<th width="20%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(41)">域名黑名单</a><br>
														<br>
														<font color="#ffcc00">添加需要强制走代理的域名</font>
													</th>
													<td>
														<textarea placeholder="# 填入需要强制走代理的域名，一行一个，格式如下：
baidu.com
taobao.com
# 需要清空电脑DNS缓存，才能立即看到效果。" cols="50" rows="7" id="xraylite_wan_black_domain" name="xraylite_wan_black_domain" style="width:99%; font-family:'Lucida Console'; font-size:12px;background:#475A5F;color:#FFFFFF;" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false"></textarea>
													</td>
												</tr>
											</table>
										</div>
										
										<div id="tablet_4" style="display: none;">
											<table style="margin:-1px 0px 0px 0px;" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable" >
												<tr  id="gfw_number">
													<th id="gfw_nu1" width="35%">gfwlist域名数量</th>
													<td id="gfw_nu2">
															<% nvram_get("ipset_numbers"); %>&nbsp;条，最后更新版本：
															<a href="https://github.com/qxzg/Actions/tree/master/fancyxl_rules/gfwlist.conf" target="_blank">
																<i><% nvram_get("update_ipset"); %></i>
														</a>
													</td>
												</tr>
												<tr  id="chn_number">
													<th id="chn_nu1" width="35%">大陆白名单IP段数量</th>
												<td id="chn_nu2">
													<p>
														<% nvram_get("chnroute_numbers"); %>&nbsp;行，最后更新版本：
														<a href="https://github.com/qxzg/Actions/tree/master/fancyxl_rules/chnroute.txt" target="_blank">
															<i><% nvram_get("update_chnroute"); %></i>
														</a>
													</p>
												</td>
												</tr>
												<tr  id="cdn_number">		
													<th id="cdn_nu1" width="35%">国内域名数量（cdn名单）</th>		
													<td id="cdn_nu2">		
														<p>		
														<% nvram_get("cdn_numbers"); %>&nbsp;条，最后更新版本：		
															<a href="https://github.com/qxzg/Actions/tree/master/fancyxl_rules/cdn.txt" target="_blank">		
																<i><% nvram_get("update_cdn"); %></i>		
															</a>		
														</p>		
													</td>		
												</tr>
												<tr id="update_rules">
													<th width="35%"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(44)">规则定时更新任务</a></th>
													<td>
														<select id="xraylite_basic_rule_update" name="xraylite_basic_rule_update" class="input_option" onchange="update_visibility();" >
															<option value="0">禁用</option>
															<option value="1">开启</option>
														</select>
														<select id="xraylite_basic_rule_update_time" name="xraylite_basic_rule_update_time" class="input_option" title="选择规则列表自动更新时间，更新后将自动重启SS" onchange="update_visibility();" >
															<option value="0">00:00点</option>
															<option value="1">01:00点</option>
															<option value="2">02:00点</option>
															<option value="3">03:00点</option>
															<option value="4">04:00点</option>
															<option value="5">05:00点</option>
															<option value="6">06:00点</option>
															<option value="7">07:00点</option>
															<option value="8">08:00点</option>
															<option value="9">09:00点</option>
															<option value="10">10:00点</option>
															<option value="11">11:00点</option>
															<option value="12">12:00点</option>
															<option value="13">13:00点</option>
															<option value="14">14:00点</option>
															<option value="15">15:00点</option>
															<option value="16">16:00点</option>
															<option value="17">17:00点</option>
															<option value="18">18:00点</option>
															<option value="19">19:00点</option>
															<option value="20">20:00点</option>
															<option value="21">21:00点</option>
															<option value="22">22:00点</option>
															<option value="23">23:00点</option>
														</select>
															&nbsp;
															<a id="update_choose">
																<input type="checkbox" id="xraylite_basic_gfwlist_update" title="选择此项应用gfwlist自动更新">gfwlist
																<input type="checkbox" id="xraylite_basic_chnroute_update">chnroute
																<input type="checkbox" id="xraylite_basic_cdn_update">CDN
															</a>
															<a type="button" class="xl_btn" style="cursor:pointer" onclick="updatelist(1)">保存设置</a>
															<a type="button" class="xl_btn" style="cursor:pointer" onclick="updatelist(2)">立即更新</a>
													</td>
												</tr>
											</table>
											<div style="margin-left:5px;margin-top:10px;margin-bottom:10px"><img src="/images/New_ui/export/line_export.png"/></div>
											<table id="conf_table1" style="margin:8px 0px 0px 0px;" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable">
												<thead>
												<tr>
													<td colspan="3">节点订阅设置</td>
												</tr>
												</thead>
												<tr>
													<th width="35%">订阅地址管理（支持 Vmess/Vless/Trojan/Trojan-Go）</th>
													<td>
														<textarea placeholder="填入需要订阅的地址，多个地址分行填写" rows=8 style="width:99%; font-family:'Lucida Console'; font-size:12px;background:#475A5F;color:#FFFFFF;border:1px solid gray;" id="xraylite_online_links" name="xraylite_online_links" title="" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false"></textarea>
													</td>
												</tr>
												<tr>
												<tr>
													<th width="35%">下载订阅时走节点代理网络</th>
													<td>
														<select id="xraylite_basic_online_links_goss" name="xraylite_basic_online_links_goss" class="input_option" onchange="update_visibility();" >
															<option value="0" selected="">不走代理</option>
															<option value="1">走代理</option>
														</select>
													</td>
												</tr>
												<tr>
													<th width="35%">订阅计划任务</th>
													<td>
														<select id="xraylite_basic_node_update" name="xraylite_basic_node_update" class="input_option" onchange="update_visibility();" >
															<option value="0" selected="">禁用</option>
															<option value="1">开启</option>
														</select>
														<select id="xraylite_basic_node_update_day" name="xraylite_basic_node_update_day" class="input_option" onchange="update_visibility();" >
															<option value="7" selected="">每天</option>
															<option value="1">周一</option>
															<option value="2">周二</option>
															<option value="3">周三</option>
															<option value="4">周四</option>
															<option value="5">周五</option>
															<option value="6">周六</option>
															<option value="0">周日</option>
														</select>
														<select id="xraylite_basic_node_update_hr" name="xraylite_basic_node_update_hr" class="input_option" onchange="update_visibility();" >
															<option value="0">0点</option><option value="1">1点</option><option value="2">2点</option><option value="3" selected="">3点</option><option value="4">4点</option><option value="5">5点</option><option value="6">6点</option><option value="7">7点</option><option value="8">8点</option><option value="9">9点</option><option value="10">10点</option><option value="11">11点</option><option value="12">12点</option><option value="13">13点</option><option value="14">14点</option><option value="15">15点</option><option value="16">16点</option><option value="17">17点</option><option value="18">18点</option><option value="19">19点</option><option value="20">20点</option><option value="21">21点</option><option value="22">22点</option><option value="23">23点</option>
														</select>
													</td>
												</tr>
												<tr>
													<th width="35%">删除节点</th>
													<td>
														<a type="button" class="xl_btn" style="cursor:pointer" onclick="get_online_nodes(0)">删除全部节点</a>
														<a type="button" class="xl_btn" style="cursor:pointer" onclick="get_online_nodes(1)">删除全部订阅节点</a>
													</td>
												</tr>
												<tr>
													<th width="35%">订阅操作</th>
													<td>
														<a type="button" class="xl_btn" style="cursor:pointer" onclick="get_online_nodes(2)">仅保存设置</a>
														<a type="button" class="xl_btn" style="cursor:pointer" onclick="get_online_nodes(3)">保存并订阅</a>
													</td>
												</tr>
											</table>
											<table style="margin:8px 0px 0px 0px;" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable">
												<thead>
												<tr>
													<td colspan="3">通过 vmess/vless/trojan/trojan-go 链接添加服务器</td>
												</tr>
												</thead>
												<tr>
													<th width="35%">vmess/vless/trojan/trojan-go 链接</th>
													<td>
														<textarea placeholder="填入以 vmess:// 或者 vless:// 或者 trojan:// 或者 trojan-go:// 开头的链接，多个链接请分行填写" rows=9 style="width:99%; font-family:'Lucida Console'; font-size:12px;background:#475A5F;color:#FFFFFF;border:1px solid gray;" id="xraylite_base64_links" name="xraylite_base64_links" title="" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false"></textarea>
													</td>
												</tr>
												<tr>
													<th width="35%">操作</th>
													<td>
														<a type="button" class="xl_btn" style="cursor:pointer" onclick="get_online_nodes(4)">解析并保存为节点</a>
													</td>
												</tr>
											</table>
										</div>
										<!--====LAN ACL=====-->
										<div id="tablet_5" style="display: none;">
											<table id="ACL_table" style="margin:-1px 0px 0px 0px;" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable" >
													<tr>
														<th style="width:180px;">主机IP地址</th>
														<th style="width:160px;">主机别名</th>
														<th style="width:160px;">访问控制</th>
														<th style="width:160px;">目标端口</th>
														<th style="width:60px;">添加/删除</th>
													</tr>
													<tr>
														<td>
															<input type="text" maxlength="15" class="input_15_table" id="xraylite_acl_ip" name="xraylite_acl_ip" align="left" onkeypress="return validator.isIPAddr(this, event)" style="float:left;" autocomplete="off" onClick="hideClients_Block();" autocorrect="off" autocapitalize="off">
															<img id="pull_arrow" height="14px;" src="images/arrow-down.gif" align="right" onclick="pullLANIPList(this);" title="<#select_IP#>">
															<div id="ClientList_Block" class="clientlist_dropdown" style="margin-left:2px;margin-top:25px;"></div>
														</td>
														<td>
															<input type="text" id="xraylite_acl_name" name="xraylite_acl_name" class="input_xl_table" maxlength="50" style="width:140px;" placeholder="" />
														</td>
														<td>
															<select id="xraylite_acl_mode" name="xraylite_acl_mode" style="width:160px;margin:0px 0px 0px 2px;" class="input_option" onchange="set_mode_1(this);">
																<option value="0">不通过代理</option>
																<option value="1">gfwlist模式</option>
																<option value="2">大陆白名单模式</option>
																<option value="3">游戏模式</option>
																<option value="5">全局代理模式</option>
																<option value="6">回国模式</option>
															</select>
														</td>
														<td>
															<select id="xraylite_acl_port" name="xraylite_acl_port" style="width:100px;margin:0px 0px 0px 2px;" class="input_option">
																<option value="80,443">80,443</option>
																<option value="22,80,443">22,80,443</option>
																<option value="all">all</option>
															</select>
														</td>
														<td style="width:66px">
															<input style="margin-left: 6px;margin: -3px 0px -5px 6px;" type="button" class="add_btn" onclick="addTr()" value="" />
														</td>
													</tr>
											</table>
											<div id="ACL_note">
											<div><i>1&nbsp;&nbsp;默认状态下，所有局域网的主机都会走当前节点的模式（主模式），相当于即不启用局域网访问控制。</i></div>
											<div><i>2&nbsp;&nbsp;当你添加了主机，并设置默认规则为不通过SS，则只有添加的主机才会走相应的模式。</i></div>
											<div><i>3&nbsp;&nbsp;当你添加了主机，并设置默认规则为当前节点的模式，除了添加的主机才会走相应的模式，未添加的主机会走默认规则的模式。</i></div>
											<div><i>4&nbsp;&nbsp;若节点使用了不支持 UDP 的传输方式，则无法让单个主机走游戏模式。</i></div>
											</div>
										</div>
										<!--===== addon =====-->
										<div id="tablet_6" style="display: none;">
											<table style="margin:-1px 0px 0px 0px;" width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable" >
												<tr>
													<th style="width:20%;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(24)">导出节点配置</a></th>
													<td>
														<input type="button" class="xl_btn" style="cursor:pointer;" onclick="download_SS_node();" value="导出配置">
														<input type="button" class="xl_btn" style="cursor:pointer;" onclick="remove_SS_node();" value="清空配置">
													</td>
												</tr>
												<tr>
													<th style="width:20%;"><a class="hintstyle" href="javascript:void(0);" onclick="openssHint(24)">恢复节点配置（支持 Xray json 节点）</a></th>
													<td>
														<input style="color:#FFCC00;*color:#000;width: 200px;" id="xl_file" type="file" name="file"/>
														<img id="loadingicon" style="margin-left:5px;margin-right:5px;display:none;" src="/images/InternetScan.gif"/>
														<span id="xl_file_info" style="display:none;">完成</span>
														<input type="button" class="xl_btn" style="cursor:pointer;" onclick="upload_xl_backup();" value="恢复配置"/>
													</td>
												</tr>
												<tr>
													<th	width="20%">插件定时重启设定（实验）</th>
													<td>
														<select	id="xraylite_reboot_check" name="xraylite_reboot_check"	style="margin:0px 0px 0px 2px;"	class="input_option" onchange="status_onchange();" >
															<option	value="0" selected>关闭</option>
															<option	value="1">每天</option>
															<option	value="2">每周</option>
															<option	value="3">每月</option>
															<option	value="4">每隔</option>
															<option	value="5">自定义</option>
														</select>
														<span id="_xraylite_basic_week_pre" style="display: none;">
															<select	id="xraylite_basic_week" name="xraylite_basic_week"	style="margin:0px 0px 0px 2px;"	class="input_option" >
																<option	value="1">一</option>
																<option	value="2">二</option>
																<option	value="3">三</option>
																<option	value="4">四</option>
																<option	value="5">五</option>
																<option	value="6">六</option>
																<option	value="7">日</option>
															</select>
														</span>
														<span id="_xraylite_basic_day_pre" style="display: none;">
															<select	id="xraylite_basic_day" name="xraylite_basic_day" style="margin:0px	0px	0px	2px;" class="input_option" >
																<option	value="1">1日</option>
																<option	value="2">2日</option>
																<option	value="3">3日</option>
																<option	value="4">4日</option>
																<option	value="5">5日</option>
																<option	value="6">6日</option>
																<option	value="7">7日</option>
																<option	value="8">8日</option>
																<option	value="9">9日</option>
																<option	value="10">10日</option>
																<option	value="11">11日</option>
																<option	value="12">12日</option>
																<option	value="13">13日</option>
																<option	value="14">14日</option>
																<option	value="15">15日</option>
																<option	value="16">16日</option>
																<option	value="17">17日</option>
																<option	value="18">18日</option>
																<option	value="19">19日</option>
																<option	value="20">20日</option>
																<option	value="21">21日</option>
																<option	value="22">22日</option>
																<option	value="23">23日</option>
																<option	value="24">24日</option>
																<option	value="25">25日</option>
																<option	value="26">26日</option>
																<option	value="27">27日</option>
																<option	value="28">28日</option>
																<option	value="29">29日</option>
																<option	value="30">30日</option>
																<option	value="31">31日</option>
															</select>
														</span>
														<span id="_xraylite_basic_inter_pre" style="display: none;">
															<select	id="xraylite_basic_inter_min"	name="xraylite_basic_inter_min" style="margin:0px	0px	0px	2px;" class="input_option" >
																<option	value="1">1</option>
																<option	value="5">5</option>
																<option	value="10">10</option>
																<option	value="15">15</option>
																<option	value="20">20</option>
																<option	value="25">25</option>
																<option	value="30">30</option>
															</select>
															<select	id="xraylite_basic_inter_hour" name="xraylite_basic_inter_hour"	style="display:	none; margin:0px 0px 0px 2px;" class="input_option"	>
																<option	value="1">1</option>
																<option	value="2">2</option>
																<option	value="3">3</option>
																<option	value="4">4</option>
																<option	value="5">5</option>
																<option	value="6">6</option>
																<option	value="7">7</option>
																<option	value="8">8</option>
																<option	value="9">9</option>
																<option	value="10">10</option>
																<option	value="11">11</option>
																<option	value="12">12</option>
															</select>
															<select	id="xraylite_basic_inter_day"	name="xraylite_basic_inter_day" style="display: none;	margin:0px 0px 0px 2px;" class="input_option" >
																<option	value="1">1</option>
																<option	value="2">2</option>
																<option	value="3">3</option>
																<option	value="4">4</option>
																<option	value="5">5</option>
																<option	value="6">6</option>
																<option	value="7">7</option>
																<option	value="8">8</option>
																<option	value="9">9</option>
																<option	value="10">10</option>
																<option	value="11">11</option>
																<option	value="12">12</option>
																<option	value="13">13</option>
																<option	value="14">14</option>
																<option	value="15">15</option>
																<option	value="16">16</option>
																<option	value="17">17</option>
																<option	value="18">18</option>
																<option	value="19">19</option>
																<option	value="20">20</option>
																<option	value="21">21</option>
																<option	value="22">22</option>
																<option	value="23">23</option>
																<option	value="24">24</option>
																<option	value="25">25</option>
																<option	value="26">26</option>
																<option	value="27">27</option>
																<option	value="28">28</option>
																<option	value="29">29</option>
																<option	value="30">30</option>
															</select>
															<select	id="xraylite_basic_inter_pre"	name="xraylite_basic_inter_pre" style="margin:0px	0px	0px	2px;" class="input_option" onchange="inter_pre_onchange();"	>
																<option	value="1">分钟</option>
																<option	value="2">小时</option>
																<option	value="3">天</option>
															</select>
														</span>
														<span id="_xraylite_basic_custom_pre"	style="display:	none;">
															<input type="text" id="xraylite_basic_custom"	name="xraylite_basic_custom" class="input_6_table" maxlength="50"	title="填写说明：&#13;此处填写1-23之间任意小时&#13;小时间用逗号间隔，如：&#13;当天的8点、10点、15点则填入：8,10,15" placeholder="8,10,15" style="width:150px;" /> 小时
														</span>
														<span id="_xraylite_basic_time_pre" style="display: none;">
															<select	id="xraylite_basic_time_hour"	name="xraylite_basic_time_hour" style="margin:0px	0px	0px	2px;" class="input_option" >
																<option	value="0">0时</option>
																<option	value="1">1时</option>
																<option	value="2">2时</option>
																<option	value="3">3时</option>
																<option	value="4">4时</option>
																<option	value="5">5时</option>
																<option	value="6">6时</option>
																<option	value="7">7时</option>
																<option	value="8">8时</option>
																<option	value="9">9时</option>
																<option	value="10">10时</option>
																<option	value="11">11时</option>
																<option	value="12">12时</option>
																<option	value="13">13时</option>
																<option	value="14">14时</option>
																<option	value="15">15时</option>
																<option	value="16">16时</option>
																<option	value="17">17时</option>
																<option	value="18">18时</option>
																<option	value="19">19时</option>
																<option	value="20">20时</option>
																<option	value="21">21时</option>
																<option	value="22">22时</option>
																<option	value="23">23时</option>
															</select>
															<select	id="xraylite_basic_time_min" name="xraylite_basic_time_min"	style="margin:0px 0px 0px 2px;"	class="input_option" >
																<option	value="0">0分</option>
																<option	value="1">1分</option>
																<option	value="2">2分</option>
																<option	value="3">3分</option>
																<option	value="4">4分</option>
																<option	value="5">5分</option>
																<option	value="6">6分</option>
																<option	value="7">7分</option>
																<option	value="8">8分</option>
																<option	value="9">9分</option>
																<option	value="10">10分</option>
																<option	value="11">11分</option>
																<option	value="12">12分</option>
																<option	value="13">13分</option>
																<option	value="14">14分</option>
																<option	value="15">15分</option>
																<option	value="16">16分</option>
																<option	value="17">17分</option>
																<option	value="18">18分</option>
																<option	value="19">19分</option>
																<option	value="20">20分</option>
																<option	value="21">21分</option>
																<option	value="22">22分</option>
																<option	value="23">23分</option>
																<option	value="24">24分</option>
																<option	value="25">25分</option>
																<option	value="26">26分</option>
																<option	value="27">27分</option>
																<option	value="28">28分</option>
																<option	value="29">29分</option>
																<option	value="30">30分</option>
																<option	value="31">31分</option>
																<option	value="32">32分</option>
																<option	value="33">33分</option>
																<option	value="34">34分</option>
																<option	value="35">35分</option>
																<option	value="36">36分</option>
																<option	value="37">37分</option>
																<option	value="38">38分</option>
																<option	value="39">39分</option>
																<option	value="40">40分</option>
																<option	value="41">41分</option>
																<option	value="42">42分</option>
																<option	value="43">43分</option>
																<option	value="44">44分</option>
																<option	value="45">45分</option>
																<option	value="46">46分</option>
																<option	value="47">47分</option>
																<option	value="48">48分</option>
																<option	value="49">49分</option>
																<option	value="50">50分</option>
																<option	value="51">51分</option>
																<option	value="52">52分</option>
																<option	value="53">53分</option>
																<option	value="54">54分</option>
																<option	value="55">55分</option>
																<option	value="56">56分</option>
																<option	value="57">57分</option>
																<option	value="58">58分</option>
																<option	value="59">59分</option>
															</select>
														</span>
														<span id="_xraylite_basic_send_text" style="display: none;">重启插件</span>
														<a type="button" class="xl_btn" style="cursor:pointer" onclick="set_cron(1)">保存设置</a>
													</td>
												</tr>
												<tr>
													<th>插件触发重启设定（实验）</th>
													<td>
														<select	id="xraylite_basic_tri_reboot_time" name="xraylite_basic_tri_reboot_time" style="margin:0px	0px	0px	2px;" class="input_option" onchange="update_visibility();">
															<option	value="0" selected>关闭</option>
															<option	value="2">每隔2分钟</option>
															<option	value="5">每隔5分钟</option>
															<option	value="10">每隔10分钟</option>
															<option	value="15">每隔15分钟</option>
															<option	value="20">每隔20分钟</option>
															<option	value="25">每隔25分钟</option>
															<option	value="30">每隔30分钟</option>
														</select>
														<span id="xraylite_basic_tri_reboot_time_note">解析服务器IP，如果发生变更，则重启</span>
														<select	id="xraylite_basic_tri_reboot_policy" name="xraylite_basic_tri_reboot_policy" style="margin:0px 0px 0px 2px;" class="input_option" >
															<option	value="1" selected>整个插件</option>
															<option	value="2">dnsmasq</option>
														</select>
														<a type="button" class="xl_btn" style="cursor:pointer" onclick="set_cron(2)">保存设置</a>
													</td>
												</tr>
											</table>
										</div>
										<!--log_content-->
										<div id="tablet_7" style="display: none;">
												<div id="log_content" style="margin-top:-1px;display:none;overflow:hidden;outline: 1px solid #222;">
													<textarea cols="63" rows="36" wrap="on" readonly="readonly" id="log_content1" style="width:97%; padding-left:4px; padding-right:37px; border:0px solid #222; font-family:'Lucida Console'; font-size:11px; background:#475A5F; color:#FFFFFF;outline:none;overflow-x:hidden;" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false"></textarea>
												</div>
										</div>		

										<div class="apply_gen" id="loading_icon">
											<img id="loadingIcon" style="display:none;" src="/images/InternetScan.gif">
										</div>
										<div id="apply_button" class="apply_gen">
											<input class="button_gen" type="button" onclick="save()" value="保存&应用">
											<!--<input class="button_gen" type="button" onclick="save(1)" value="保存">-->
										</div>
										<div id="warn_msg_1" style="display: none;text-align:center; line-height: 4em;"><i></i></div>
										<div id="warn_msg_2" style="display: none;text-align:center; line-height: 4em;"><i></i></div>
									</td>
								</tr>
							</table>
						</div>
					</td>
				</tr>
			</table>
		<!--=====End of Main Content=====-->
		</td>
		<td width="10" align="center" valign="top"></td>
	</tr>
</table>
</form>
<div id="footer"></div>
</body>
</html>
