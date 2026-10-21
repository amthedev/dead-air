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
var _bar: ProgressBar
var _retry: Button


func _ready() -> void:
	if Demo.on():   # (the free first night: no licence, straight to the menu)
		get_tree().change_scene_to_file.call_deferred("res://scenes/main_menu.tscn")
		return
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

	_key = _field(col, "Link da compra no itch.io (ou chave de ativação)", "cole aqui o link de download da sua compra")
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

	# The game's download after login (ContentPack: the launcher from itch.io carries only this screen).
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(440, 18)
	_bar.show_percentage = false
	_bar.visible = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiTheme.PHOSPHOR
	fill.set_corner_radius_all(4)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.08)
	back.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", back)
	col.add_child(_bar)
	_retry = _button("TENTAR DE NOVO", UiTheme.AMBER)
	_retry.visible = false
	_retry.pressed.connect(_install_and_enter)
	col.add_child(_retry)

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

	# The game asked for the update and handed the session over: the launcher takes the job (it
	# downloads the new pack and opens the game again), no password asked (19/10).
	var handoff: Dictionary = License.peek_handoff()
	if str(handoff.get("mode", "")) == "launcher" and License.take_handoff():
		print("license_gate: the session came with the handoff (%s)" % License.user)
		_on_signed_in.call_deferred(License.user)
		return
	if ContentPack.present() and License.take_handoff():   # opened by the launcher: already signed in
		_on_signed_in.call_deferred(License.user)
		return
	if not ContentPack.present() and FileAccess.file_exists(License.HANDOFF):
		push_error("license_gate: opened with a session handed over but without the game's files (main pack: %s)" % ProjectSettings.globalize_path("res://"))
	for arg in OS.get_cmdline_user_args():   # opened by the launcher after the download: already signed in
		if arg.begins_with("--session=") and ContentPack.present():
			var q := arg.trim_prefix("--session=").split(":")
			if q.size() == 3:
				License.adopt(q[0], q[1], q[2])
				_on_signed_in.call_deferred(q[2])
				return
	for arg in OS.get_cmdline_user_args():   # dev only (a debug build): --login=KEY:user:password signs in at once
		if arg.begins_with("--login="):   # (fills the fields; the server still checks them)
			var p := arg.trim_prefix("--login=").split(":")
			if p.size() == 3:
				_key.text = p[0]
				_user.text = p[1]
				_pass.text = p[2]
				_on_enter.call_deferred()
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
	print("license_gate: ", text)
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
	_key.text = License.key   # (the purchase link becomes the licence the server made for it)
	_show(message, UiTheme.PHOSPHOR)


func _on_signed_in(_user_name: String) -> void:
	_install_and_enter()


## The game downloaded and mounted if this is the launcher (ContentPack), then the menu.
func _install_and_enter() -> void:
	_retry.visible = false
	if not ContentPack.present():
		_set_busy(true, "Preparando o jogo...")
		_btn_in.visible = false
		_btn_act.visible = false
		var pack := ContentPack.new()
		add_child(pack)
		pack.status.connect(func(t: String) -> void: _show(t, UiTheme.PHOSPHOR))
		pack.progress.connect(func(done: int, total: int) -> void:
			_bar.visible = true
			_bar.max_value = maxf(1.0, float(total))
			_bar.value = float(done)
			if total > 0:
				_show("Baixando o jogo... %d%% (%.0f de %.0f MB)" % [int(100.0 * done / total), done / 1048576.0, total / 1048576.0], UiTheme.PHOSPHOR))
		var err := await pack.ensure()
		if err == "quit":   # the game opened in its own process
			return
		pack.queue_free()
		_bar.visible = false
		if err != "":
			_busy = false
			_show(err, Color(0.9, 0.3, 0.3))
			_retry.visible = true
			return
	_show(tr("menu.loading"), UiTheme.PHOSPHOR)   # (the menu's 3D room holds the screen while it readies)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_failed(message: String) -> void:
	_set_busy(false, "")
	_show(message, Color(0.9, 0.3, 0.3))
