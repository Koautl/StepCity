class_name StepCityExpansionMarketScreen
extends Control

## Touch-first supply market for land deeds, tools, and neighbor exchanges.

signal closed
signal toast_requested(message: String)
signal purchase_completed(offer_id: String)

var game_state: StepCityState
var _list: VBoxContainer
var _coin_label: Label
var _stride_label: Label
var _refresh_button: Button
var _refresh_caption: Label
var _timer: Timer

func configure(state: StepCityState) -> StepCityExpansionMarketScreen:
	game_state = state
	return self

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 95
	_build()
	_refresh()
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.autostart = true
	_timer.timeout.connect(_refresh_timer_caption)
	add_child(_timer)

func _build() -> void:
	add_child(StepCityMobileUI.modal_shade())
	var sheet := StepCityMobileUI.bottom_sheet(0.12, StepCityMobileUI.CREAM)
	add_child(sheet)
	var margin := StepCityMobileUI.margin_container(13, 6, 13, 11)
	sheet.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	margin.add_child(layout)
	layout.add_child(StepCityMobileUI.sheet_handle())
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 9)
	header.add_child(StepCityMobileUI.icon_badge("crate", StepCityMobileUI.GOLD, 48))
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", -1)
	var title := Label.new()
	title.text = "Land Supply Market"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", StepCityMobileUI.INK)
	labels.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Trade what you have for the tools you need"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	labels.add_child(subtitle)
	header.add_child(labels)
	header.add_child(StepCityMobileUI.round_icon_button("close", StepCityMobileUI.INK_SOFT, _close, 42, "Close"))
	layout.add_child(header)
	var wallet := HBoxContainer.new()
	wallet.add_theme_constant_override("separation", 6)
	var coin_chip := StepCityMobileUI.resource_chip("coins", 0)
	_coin_label = coin_chip["label"]
	wallet.add_child(coin_chip["root"])
	var stride_chip := StepCityMobileUI.resource_chip("strides", 0)
	_stride_label = stride_chip["label"]
	wallet.add_child(stride_chip["root"])
	var summary := Label.new()
	summary.text = "Offers reset daily"
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	summary.add_theme_font_size_override("font_size", 11)
	summary.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	wallet.add_child(summary)
	layout.add_child(wallet)
	var refresh_panel := PanelContainer.new()
	refresh_panel.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color("#EAF6FC"), 17, Color("#B7DCEC"), 1, 3, Vector2(0, 2)))
	var refresh_margin := StepCityMobileUI.margin_container(9, 7, 9, 7)
	refresh_panel.add_child(refresh_margin)
	var refresh_row := HBoxContainer.new()
	refresh_row.add_theme_constant_override("separation", 8)
	refresh_margin.add_child(refresh_row)
	_refresh_caption = Label.new()
	_refresh_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_refresh_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_refresh_caption.add_theme_font_size_override("font_size", 12)
	_refresh_caption.add_theme_color_override("font_color", StepCityMobileUI.SKY_DARK)
	refresh_row.add_child(_refresh_caption)
	_refresh_button = StepCityMobileUI.icon_button("Refresh", "sparkle", StepCityMobileUI.SKY, _reroll, Vector2(116, 42))
	refresh_row.add_child(_refresh_button)
	layout.add_child(refresh_panel)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)

func _refresh() -> void:
	if game_state == null or _list == null:
		return
	game_state.expansion_market.ensure_current_day(game_state.get_level())
	_coin_label.text = StepCityMobileUI.compact_number(game_state.coins)
	_stride_label.text = StepCityMobileUI.compact_number(game_state.strides)
	_clear(_list)
	var views := game_state.expansion_market.get_market_view(game_state.get_expansion_context(), game_state.expansion)
	for offer: Dictionary in views:
		_list.add_child(_build_offer_card(offer))
	if views.is_empty():
		_list.add_child(StepCityMobileUI.empty_state("Market board is empty", "Return tomorrow for a fresh selection of land supplies.", "clock", StepCityMobileUI.SKY))
	_refresh_timer_caption()

func _build_offer_card(offer: Dictionary) -> Control:
	var receive: Dictionary = offer.get("receive", {})
	var give: Dictionary = offer.get("give", {})
	var accent := _offer_accent(receive)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", StepCityMobileUI.panel(Color(accent, 0.08), 18, Color(accent, 0.34), 1, 3, Vector2(0, 2)))
	var margin := StepCityMobileUI.margin_container(10, 9, 10, 9)
	card.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	margin.add_child(layout)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.add_child(StepCityMobileUI.icon_badge(_primary_receive_icon(receive), accent, 42))
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", -1)
	var title := Label.new()
	title.text = String(offer.get("name", "Supply offer"))
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", StepCityMobileUI.INK)
	labels.add_child(title)
	var availability := Label.new()
	availability.text = "SOLD OUT" if bool(offer.get("sold_out", false)) else "%d remaining today" % int(offer.get("remaining", 0))
	availability.add_theme_font_size_override("font_size", 10)
	availability.add_theme_color_override("font_color", StepCityMobileUI.DANGER if bool(offer.get("sold_out", false)) else StepCityMobileUI.INK_SOFT)
	labels.add_child(availability)
	top.add_child(labels)
	layout.add_child(top)
	var exchange := HBoxContainer.new()
	exchange.add_theme_constant_override("separation", 8)
	var balances := game_state.expansion.inventory.duplicate(true)
	balances["coins"] = game_state.coins
	balances["strides"] = game_state.strides
	var give_column := VBoxContainer.new()
	give_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var give_label := Label.new()
	give_label.text = "YOU GIVE"
	give_label.add_theme_font_size_override("font_size", 9)
	give_label.add_theme_color_override("font_color", StepCityMobileUI.INK_SOFT)
	give_column.add_child(give_label)
	give_column.add_child(StepCityMobileUI.cost_row(give, balances))
	exchange.add_child(give_column)
	var arrow := StepCityGameGlyph.new()
	arrow.icon_id = "next"
	arrow.color = accent
	arrow.secondary_color = Color(accent, 0.55)
	arrow.custom_minimum_size = Vector2(24, 24)
	exchange.add_child(arrow)
	var receive_column := VBoxContainer.new()
	receive_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var receive_label := Label.new()
	receive_label.text = "YOU GET"
	receive_label.add_theme_font_size_override("font_size", 9)
	receive_label.add_theme_color_override("font_color", accent.darkened(0.28))
	receive_column.add_child(receive_label)
	receive_column.add_child(StepCityMobileUI.cost_row(receive, receive))
	exchange.add_child(receive_column)
	layout.add_child(exchange)
	var evaluation: Dictionary = offer.get("evaluation", {})
	var action := StepCityMobileUI.icon_button("Trade", "check", accent, _purchase.bind(String(offer.get("id", ""))), Vector2(130, 44))
	action.disabled = not bool(evaluation.get("ok", false))
	if action.disabled:
		action.tooltip_text = _evaluation_message(evaluation)
	layout.add_child(action)
	return card

func _purchase(offer_id: String) -> void:
	var result := game_state.purchase_expansion_market_offer(offer_id)
	if bool(result.get("ok", false)):
		toast_requested.emit("Trade complete — new land supplies added!")
		purchase_completed.emit(offer_id)
	else:
		toast_requested.emit(_evaluation_message(result))
	_refresh()

func _reroll() -> void:
	var result := game_state.refresh_expansion_market()
	if bool(result.get("ok", false)):
		toast_requested.emit("The market board has fresh offers.")
	else:
		toast_requested.emit(_evaluation_message(result))
	_refresh()

func _refresh_timer_caption() -> void:
	if game_state == null or _refresh_caption == null:
		return
	var seconds := game_state.expansion_market.time_until_daily_refresh()
	var summary := game_state.expansion_market.get_purchase_summary()
	_refresh_caption.text = "Daily reset in %s · %d refreshes left" % [StepCityMobileUI.format_duration(seconds), int(summary.get("rerolls_remaining", 0))]
	var evaluation := game_state.expansion_market.can_refresh(game_state.get_expansion_context())
	_refresh_button.disabled = not bool(evaluation.get("ok", false))
	var cost: Dictionary = evaluation.get("cost", {})
	_refresh_button.text = "     Free" if cost.is_empty() else "     %d Coins" % int(cost.get("coins", 0))

func _offer_accent(receive: Dictionary) -> Color:
	if receive.is_empty():
		return StepCityMobileUI.SKY
	var resource_id := String(receive.keys()[0])
	var resource := StepCityPlotCatalog.get_resource(resource_id)
	return Color(String(resource.get("color", "#6BB8DF")))

func _primary_receive_icon(receive: Dictionary) -> String:
	if receive.is_empty():
		return "crate"
	var resource_id := String(receive.keys()[0])
	return String(StepCityPlotCatalog.get_resource(resource_id).get("icon", resource_id))

func _evaluation_message(evaluation: Dictionary) -> String:
	match String(evaluation.get("reason", "")):
		"missing_resources": return "You do not have everything required for that trade."
		"inventory_full": return "Use some land supplies before buying more."
		"sold_out": return "That offer is sold out for today."
		"refresh_limit": return "The market has reached today's refresh limit."
		"not_enough_coins": return "You need more Coins to refresh the board."
	return String(evaluation.get("message", "That trade is not available right now."))

func _clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _close() -> void:
	closed.emit()
	queue_free()
