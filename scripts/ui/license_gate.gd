class_name LicenseGate
extends Control
## Primeira tela do jogo: ativação e login da licença (anti-pirataria).
##
## Quem acabou de comprar recebe uma chave (DEADAIR-XXXX-XXXX-XXXX). Na primeira vez, cria usuário
## e senha com ela ("Ativar"). Depois, entra com usuário e senha ("Entrar"). O servidor garante uma
## sessão por vez. Validado, segue para o menu. O "kick" (outra sessão entrou) também cai aqui.

const MENU_SCENE := "res://scenes/main_menu.tscn"

var _key: LineEdit
var _user: LineEdit
var _pass: LineEdit
var _msg: Label
var _btn_in: Button
var _btn_act: Button
var _busy: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.03)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(440, 0)
	col.add_theme_constant_override("separation", 12)
	center.add_child(col)

	var title := Label.new()
	title.text = "DEAD AIR"
	title.add_theme_font_override("font", UiTheme.stencil())
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", MenuTheme.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "LAST TRANSMISSION"
	subtitle.add_theme_font_override("font", UiTheme.stencil())
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color(MenuTheme.INK, 0.8))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(subtitle)

	var sub := Label.new()
	sub.text = "ATIVAÇÃO"
	sub.add_theme_font_override("font", UiTheme.mono())
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", UiTheme.PHOSPHOR)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	col.add_child(_spacer(10))

	_key = _field(col, "Chave de ativação", "DEADAIR-XXXX-XXXX-XXXX")
	_user = _field(col, "Usuário", "seu nome de usuário")
	_pass = _field(col, "Senha", "sua senha", true)

	col.add_child(_spacer(6))

	_btn_in = _button("ENTRAR", UiTheme.AMBER)
	_btn_in.pressed.connect(_on_enter)
	col.add_child(_btn_in)

	_btn_act = _button("ATIVAR (primeira vez)", MenuTheme.DIM)
	_btn_act.pressed.connect(_on_activate)
	col.add_child(_btn_act)

	_msg = Label.new()
	_msg.add_theme_font_override("font", UiTheme.sans())
	_msg.add_theme_font_size_override("font_size", 15)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size = Vector2(440, 44)
	col.add_child(_msg)

	var quit := Label.new()
	quit.text = "Pressione Esc para sair"
	quit.add_theme_font_override("font", UiTheme.mono())
	quit.add_theme_font_size_override("font_size", 12)
	quit.add_theme_color_override("font_color", Color(MenuTheme.DIM, 0.6))
	quit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(quit)

	# pré-preenche a chave/usuário salvos
	_key.text = License.key
	_user.text = License.user

	License.signed_in.connect(_on_signed_in)
	License.sign_in_failed.connect(_on_failed)
	License.activated.connect(_on_activated)
	License.kicked.connect(_on_failed)

	if License.user != "":
		_user.grab_focus()
	else:
		_key.grab_focus()


func _spacer(h: int) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	return s


func _field(parent: VBoxContainer, label: String, placeholder: String, secret: bool = false) -> LineEdit:
	var l := Label.new()
	l.text = label
	l.add_theme_font_override("font", UiTheme.mono())
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", MenuTheme.DIM)
	parent.add_child(l)
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.secret = secret
	e.custom_minimum_size = Vector2(440, 40)
	e.add_theme_font_override("font", UiTheme.sans())
	e.add_theme_font_size_override("font_size", 18)
	parent.add_child(e)
	return e


func _button(text: String, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(440, 46)
	b.add_theme_font_override("font", UiTheme.stencil())
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", Color.BLACK)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.border_color = color
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	var hover := StyleBoxFlat.new()
	hover.bg_color = color
	hover.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", normal)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()
	elif event.is_action_pressed("ui_accept") and not _busy:
		_on_enter()


func _set_busy(on: bool, what: String) -> void:
	_busy = on
	_btn_in.disabled = on
	_btn_act.disabled = on
	if on:
		_show(what, UiTheme.PHOSPHOR)


func _show(text: String, color: Color) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", color)


func _on_enter() -> void:
	if _busy:
		return
	if _key.text.strip_edges() == "" or _user.text.strip_edges() == "" or _pass.text == "":
		_show("Preencha chave, usuário e senha.", UiTheme.AMBER)
		return
	_set_busy(true, "Entrando...")
	await License.sign_in(_key.text, _user.text, _pass.text)
	_set_busy(false, "")


func _on_activate() -> void:
	if _busy:
		return
	if _key.text.strip_edges() == "" or _user.text.strip_edges() == "" or _pass.text == "":
		_show("Preencha a chave, escolha um usuário e uma senha.", UiTheme.AMBER)
		return
	_set_busy(true, "Ativando...")
	await License.activate(_key.text, _user.text, _pass.text)
	_set_busy(false, "")


func _on_activated(message: String) -> void:
	_show(message, UiTheme.PHOSPHOR)


func _on_signed_in(_user_name: String) -> void:
	_show(tr("menu.loading"), UiTheme.PHOSPHOR)   # (the menu's 3D room holds the screen while it readies)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_failed(message: String) -> void:
	_set_busy(false, "")
	_show(message, Color(0.9, 0.3, 0.3))
