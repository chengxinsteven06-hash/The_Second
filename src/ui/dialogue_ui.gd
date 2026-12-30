extends PanelContainer

## NPC 对话弹窗：显示姓名、身份、羁绊心数、分支条件选项，以及商店/祈祷/圣堂/赠礼快捷入口。

const _NpcSystem = preload("res://src/core/npc_system.gd")

@onready var _header: Label = $VBox/Header
@onready var _body: RichTextLabel = $VBox/Body
@onready var _options: VBoxContainer = $VBox/Options

var _npc_id: String = ""
var _node_id: String = "start"


func _ready() -> void:
	visible = false


func open_npc(npc_id: String, node_id: String = "start") -> void:
	_npc_id = npc_id
	_node_id = node_id
	visible = true
	refresh()


func refresh() -> void:
	for c in _options.get_children():
		c.queue_free()
	var ndef: Dictionary = Registry.get_npc(_npc_id)
	var hearts: int = _NpcSystem.get_bond_hearts(Net.local_player_id, _npc_id)
	_header.text = "%s · %s   ♥ %d/10" % [str(ndef.get("name", _npc_id)), str(ndef.get("role", "")), hearts]

	var npc_dlgs: Dictionary = Registry.dialogues.get(_npc_id, {}) as Dictionary
	var node: Dictionary = npc_dlgs.get(_node_id, {}) as Dictionary
	if node.is_empty():
		_body.text = "“灰雾越来越浓了……今天有什么需要吗？”"
		var shop_items: Array = ndef.get("shop", []) as Array
		if not shop_items.is_empty():
			_add_opt("打开商店", func() -> void: _open_shop())
		_add_opt("赠礼（手中选中物品）", func() -> void: _gift_selected())
		if _npc_id == "edwin" or _npc_id == "martina":
			_add_opt("打开公会 / 转职圣堂", func() -> void: _open_sibling("ClassSanctumUI", "open_panel"))
		if _npc_id == "leah":
			_add_opt("打开铁匠锻造", func() -> void: _open_sibling("ForgeUI", "open_panel"))
		if _npc_id == "martina":
			_add_opt("祈祷恢复理智", func() -> void:
				Net.submit({"type": "pray_church"})
				EventBus.toast_requested.emit("理智已恢复清醒！", "info")
				visible = false
			)
		_add_opt("离开", func() -> void: visible = false)
		return

	_body.text = str(node.get("text", ""))
	var opts: Array = node.get("options", []) as Array
	for o_var in opts:
		var o: Dictionary = o_var as Dictionary
		var cond: String = str(o.get("condition", ""))
		if cond != "" and not _NpcSystem.check_dialogue_condition(Net.local_player_id, cond):
			continue
		var label_txt: String = str(o.get("label", "继续"))
		var action: String = str(o.get("action", ""))
		var next_node: String = str(o.get("next", ""))
		_add_opt(label_txt, func() -> void:
			if action == "shop":
				_open_shop()
			elif action == "pray":
				Net.submit({"type": "pray_church"})
				EventBus.toast_requested.emit("祈祷完毕，理智已回满！", "info")
				visible = false
			elif action == "sanctum":
				_open_sibling("ClassSanctumUI", "open_panel")
			elif next_node != "":
				_node_id = next_node
				refresh()
			else:
				visible = false
		)
	var shop2: Array = ndef.get("shop", []) as Array
	if not shop2.is_empty():
		_add_opt("打开商店", func() -> void: _open_shop())
	_add_opt("赠礼（手中选中物品）", func() -> void: _gift_selected())


func _open_shop() -> void:
	visible = false
	var shop: Node = get_parent().get_node_or_null("ShopUI")
	if shop != null:
		shop.call("open_shop", _npc_id)


func _open_sibling(sname: String, method: String) -> void:
	visible = false
	var n: Node = get_parent().get_node_or_null(sname)
	if n != null and n.has_method(method):
		n.call(method)


func _gift_selected() -> void:
	var p: Dictionary = WorldState.get_player(Net.local_player_id)
	var idx: int = int(p.get("hotbar_index", 0))
	var r: Dictionary = Net.submit(Commands.gift_npc(_npc_id, idx))
	if bool(r.get("ok", false)):
		EventBus.toast_requested.emit("赠送成功！好感 +%d" % int(r.get("gain", 0)), "info")
	else:
		EventBus.toast_requested.emit("赠送失败：%s" % str(r.get("error", "")), "warn")
	refresh()


func _add_opt(text_val: String, cb: Callable) -> void:
	var btn: Button = Button.new()
	btn.text = text_val
	btn.pressed.connect(cb)
	_options.add_child(btn)
