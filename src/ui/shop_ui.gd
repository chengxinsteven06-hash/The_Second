extends PanelContainer

## 商店界面：买入 NPC 出售物品 & 卖出背包物品（卡斯珀夜间收购禁忌物 1.5 倍价）。

@onready var _title: Label = $VBox/Header/Title
@onready var _gold: Label = $VBox/Header/Gold
@onready var _buy_list: VBoxContainer = $VBox/Columns/BuyScroll/BuyList
@onready var _sell_list: VBoxContainer = $VBox/Columns/SellScroll/SellList
@onready var _btn_close: Button = $VBox/BtnClose

var _npc_id: String = "casper"


func _ready() -> void:
	visible = false
	_btn_close.pressed.connect(func() -> void: visible = false)


func open_shop(npc_id: String) -> void:
	_npc_id = npc_id
	visible = true
	refresh()


func refresh() -> void:
	for c in _buy_list.get_children():
		c.queue_free()
	for c in _sell_list.get_children():
		c.queue_free()
	var ndef: Dictionary = Registry.get_npc(_npc_id)
	_title.text = "%s 的商店" % str(ndef.get("name", _npc_id))
	_gold.text = "金币 %d" % WorldState.get_gold(Net.local_player_id)

	var shop: Array = ndef.get("shop", []) as Array
	for item_var in shop:
		var item_id: String = str(item_var)
		var idef: Dictionary = Registry.get_item(item_id)
		var price: int = int(idef.get("buy_price", 0))
		var btn: Button = Button.new()
		btn.text = "买 %s (%d金)" % [str(idef.get("name", item_id)), price]
		btn.pressed.connect(func() -> void:
			var r: Dictionary = Net.submit(Commands.shop_buy(_npc_id, item_id, 1))
			if bool(r.get("ok", false)):
				EventBus.toast_requested.emit("购买了 %s" % str(idef.get("name", item_id)), "info")
			else:
				EventBus.toast_requested.emit("金币不足", "warn")
			refresh()
		)
		_buy_list.add_child(btn)

	var p: Dictionary = WorldState.get_player(Net.local_player_id)
	var inv: Array = p.get("inventory", []) as Array
	for i in range(inv.size()):
		var entry: Dictionary = inv[i] as Dictionary
		var iid: String = str(entry.get("item_id", ""))
		var idef2: Dictionary = Registry.get_item(iid)
		var sp: int = int(idef2.get("sell_price", 0))
		if sp <= 0:
			continue
		var slot_idx: int = i
		var sbtn: Button = Button.new()
		sbtn.text = "卖 %s (+%d金)" % [str(idef2.get("name", iid)), sp]
		sbtn.pressed.connect(func() -> void:
			Net.submit(Commands.shop_sell(_npc_id, slot_idx, 1))
			refresh()
		)
		_sell_list.add_child(sbtn)
