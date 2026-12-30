extends PanelContainer

## 游戏基础指南面板（H 开关）：详细说明四大状态条（生命/体力/法力/理智）、操作按键与核心玩法。

@onready var _body: RichTextLabel = $VBox/Body
@onready var _btn_close: Button = $VBox/BtnClose


func _ready() -> void:
	visible = false
	_btn_close.pressed.connect(func() -> void: visible = false)
	_body.text = """[color=#f0cf7d]【四大状态条说明】[/color]
[color=#f26464]■ 生命 HP（红条）[/color]：角色存活值。受怪物攻击或理智崩溃时降低，归零后会被送回灰雾镇诊所（损失10%金币，上限1000，地下城掉落物可捡回）。可通过料理、药剂、治疗技能或睡觉回满。
[color=#5ee072]■ 体力 STA（绿条）[/color]：农务与行动能量。使用锄头/水壶/斧头/镐子与按住 Shift 冲刺时消耗。体力不足无法继续耕作或冲刺，可通过灰麦面包等料理或回家睡觉恢复满值。
[color=#5da3ff]■ 法力 MP（蓝条）[/color]：施法能量。按 Q/E/R 释放职业技能时消耗（血契剑鬼除外，改为消耗生命）。随时间自动缓慢回复，也可饮用异种秘药或睡觉回满。
[color=#c278f5]■ 理智 SAN（紫条）[/color]：沉眠之谷核心特色。
  · [color=#8ee68e]前 3 天软着陆[/color]：第1年春第1–3天免疫理智下降（提前检查封印石则解除）。
  · 清醒 (70–100)：正常状态。
  · 不安 (30–69)：画面边缘出现轻微暗角与幻听氛围。
  · 癫狂 (10–29)：掉落率 +20%、隐藏职业觉醒概率 ×1.5，但更危险。
  · 崩溃 (0–9)：持续损失生命，归零昏倒。
  · 恢复方式：睡觉回满、修女教堂祈祷、饮用驱邪花茶、守夜人提灯减缓夜行损耗。

[color=#f0cf7d]【常用操作按键】[/color]
  WASD / 方向键：移动    Shift：冲刺（消耗体力）
  鼠标左键：挥砍攻击 / 使用选中工具 / 播种 / 净化腐土
  鼠标右键 / F：互动（睡觉、进出区域、对话、商店、收获、钓鱼）
  1–0 / 滚轮：切换快捷栏    Q / E / R：职业技能 1 / 2 / 3
  Tab / I：背包    C：角色与天赋    J：任务委托    M：山谷地图
  H：游戏指南    Esc：暂停菜单    ~：调试控制台

[color=#f0cf7d]【核心玩法路线】[/color]
  1. 农场开荒：选镰刀清杂草、净化盐净化紫色腐土、锄地播种浇水、成熟后右键收获，到售卖箱出售换金币。
  2. 灰雾镇：农场向右进入小镇，找老埃德温/守夜人公会选 5 大职业；找修女祈祷或 20 级进阶转职；找莉娅强化重铸附魔武器；找卡斯珀买种子（夜晚收购禁忌物）。
  3. 探险刷宝：南下迷雾森林/沉船海岸，或从镇右下角进矿洞刷怪掉 6 档稀有度装备与词缀；满足条件时有概率觉醒 6 大隐藏强力职业（带征兆保底）。
  4. 联机合作：主菜单点击“联机合作 (LAN)”即可 2–4 人开服/加入同一世界，共享农场与时间、各自拥有职业和背包，全员睡觉后跳天。"""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_guide"):
		visible = not visible
		get_viewport().set_input_as_handled()


func open_panel() -> void:
	visible = true
