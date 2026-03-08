@tool
extends Control

const COMFYUI_PATH = "C:\\Users\\zaiah\\Desktop\\ComfyUI"
const CARDS_PATH = "res://resources/cards"
const OUTPUT_PATH = "res://resources/card_art"
const DEFAULT_COMFYUI_PORT = 7860
const PORT_RANGE = [7860, 7861, 7862, 7863, 7864]  # Try multiple ports if default fails

# UI References
@onready var status_label: Label = $VBox/StatusPanel/StatusLabel
@onready var start_comfy_btn: Button = $VBox/ComfyUIPanel/VBox/StartButton
@onready var stop_comfy_btn: Button = $VBox/ComfyUIPanel/VBox/StopButton
@onready var cpu_mode_check: CheckBox = $VBox/ComfyUIPanel/VBox/CPUModeCheck
@onready var comfy_status: Label = $VBox/ComfyUIPanel/VBox/ComfyStatus
@onready var provider_option: OptionButton = $VBox/ProviderPanel/VBox/ProviderOption
@onready var api_key_input: LineEdit = $VBox/ProviderPanel/VBox/APIKeyInput
@onready var card_list: ItemList = $VBox/CardsPanel/VBox/CardList
@onready var generate_selected_btn: Button = $VBox/CardsPanel/VBox/HBox/GenerateSelected
@onready var generate_all_btn: Button = $VBox/CardsPanel/VBox/HBox/GenerateAll
@onready var progress_bar: ProgressBar = $VBox/ProgressPanel/VBox/ProgressBar
@onready var progress_label: Label = $VBox/ProgressPanel/VBox/ProgressLabel
@onready var preview_texture: TextureRect = $VBox/PreviewPanel/PreviewTexture
@onready var preview_label: Label = $VBox/PreviewPanel/PreviewLabel

# State
var comfy_process_id: int = -1
var comfyui_port: int = DEFAULT_COMFYUI_PORT  # Track detected port
var is_generating: bool = false
var all_cards: Array[CardData] = []

enum Provider { LOCAL_SD, STABILITY_AI, OPENAI_DALLE }
var current_provider: Provider = Provider.LOCAL_SD

func _ready() -> void:
	# Connect buttons
	start_comfy_btn.pressed.connect(_on_start_comfy_pressed)
	stop_comfy_btn.pressed.connect(_on_stop_comfy_pressed)
	generate_selected_btn.pressed.connect(_on_generate_selected_pressed)
	generate_all_btn.pressed.connect(_on_generate_all_pressed)
	provider_option.item_selected.connect(_on_provider_changed)
	card_list.item_selected.connect(_on_card_selected)
	
	# Setup provider dropdown
	provider_option.add_item("Local Stable Diffusion (Free)", Provider.LOCAL_SD)
	provider_option.add_item("Stability AI (Cheap)", Provider.STABILITY_AI)
	provider_option.add_item("OpenAI DALL-E (Expensive)", Provider.OPENAI_DALLE)
	provider_option.select(0)
	
	# Add a refresh button to the card list panel (in the VBox with the CardList)
	var card_panel_vbox = $VBox/CardsPanel/VBox
	var refresh_button = Button.new()
	refresh_button.text = "Refresh Card List"
	refresh_button.pressed.connect(_on_refresh_pressed)
	card_panel_vbox.add_child(refresh_button)
	card_panel_vbox.move_child(refresh_button, 2)  # Place near top
	
	# Load cards
	refresh_card_list()
	update_ui_state()
	
	# Check if ComfyUI is already running
	check_comfy_status()

func _process(_delta: float) -> void:
	if comfy_process_id != -1:
		# Check if process is still alive
		if not OS.is_process_running(comfy_process_id):
			comfy_process_id = -1
			update_ui_state()

## Try to find which port ComfyUI is running on
func find_comfyui_port() -> int:
	for port in PORT_RANGE:
		var http = HTTPClient.new()
		var error = http.connect_to_host("127.0.0.1", port)
		if error != OK:
			continue
		
		# Poll the connection a few times to let it establish
		for _attempt in range(10):
			http.poll()
			var status = http.get_status()
			
			if status == HTTPClient.STATUS_CONNECTED:
				return port
			elif status == HTTPClient.STATUS_CANT_CONNECT or status == HTTPClient.STATUS_CONNECTION_ERROR:
				break
			
			await Engine.get_main_loop().process_frame
		
		# Try a quick GET request to verify it's actually listening
		if http.get_status() == HTTPClient.STATUS_CONNECTED:
			error = http.request(HTTPClient.METHOD_GET, "/", [])
			if error == OK:
				return port
	
	return -1

## Check if ComfyUI is available on any configured port
func is_comfyui_available() -> bool:
	var port = await find_comfyui_port()
	if port != -1:
		comfyui_port = port
		return true
	return false


func refresh_card_list() -> void:
	card_list.clear()
	all_cards.clear()
	
	print("\n=== Card Art Generator Debug ===")
	print("Refreshing card list from: ", CARDS_PATH)
	
	# Convert resource path to absolute path
	var abs_cards_path = ProjectSettings.globalize_path(CARDS_PATH)
	print("Absolute path: ", abs_cards_path)
	print("Directory exists: ", DirAccess.dir_exists_absolute(abs_cards_path))
	
	var dir = DirAccess.open(abs_cards_path)
	if not dir:
		var error_msg = "Error: Cannot open cards directory at %s" % abs_cards_path
		status_label.text = error_msg
		print(error_msg)
		return
	
	dir.list_dir_begin()
	var file_name = dir.get_next()
	var cards_found = 0
	print("Starting directory scan...")
	
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var card_path = CARDS_PATH + "/" + file_name
			print("  Found .tres file: ", file_name)
			var card = load(card_path) as CardData
			if card:
				all_cards.append(card)
				cards_found += 1
				# Check for art both in card property AND in files
				var has_art = has_card_art(card)
				var indicator = "✓" if has_art else "✗"
				card_list.add_item("%s %s (%s)" % [indicator, card.card_name, card.get_rarity_name()])
				print("    -> Added to list: %s" % card.card_name)
			else:
				print("    -> Failed to load as CardData")
		file_name = dir.get_next()
	dir.list_dir_end()
	
	print("Loaded %d cards" % cards_found)
	print("=== End Debug ===")
	status_label.text = "Loaded %d cards" % all_cards.size()

func has_card_art(card: CardData) -> bool:
	# Check if card already has art property loaded
	if card.card_art:
		return true
	
	# Also check if the art file exists in the file system
	var filename = card.card_id + "_" + card.card_name.to_snake_case() + ".png"
	var art_path = OUTPUT_PATH + "/" + filename
	
	if ResourceLoader.exists(art_path):
		# Try to load it
		var texture = load(art_path)
		if texture:
			card.card_art = texture
			return true
	
	return false

func _on_refresh_pressed() -> void:
	status_label.text = "Refreshing card list..."
	refresh_card_list()
	status_label.text = "List refreshed"
	update_ui_state()

func _on_start_comfy_pressed() -> void:
	if comfy_process_id != -1:
		status_label.text = "ComfyUI already running"
		return
	
	if not DirAccess.dir_exists_absolute(COMFYUI_PATH):
		status_label.text = "Error: ComfyUI not found at: " + COMFYUI_PATH
		return
	
	# Check if Python is installed
	var python_check = OS.execute("python", ["--version"], [], true)
	if python_check != 0:
		status_label.text = "Error: Python not installed!"
		push_error("Python is not installed or not in PATH")
		
		# Show helpful dialog
		var dialog = AcceptDialog.new()
		dialog.title = "Python Not Found"
		dialog.dialog_text = """Python is required to run ComfyUI but was not found.

Please install Python:
1. Download from: https://www.python.org/downloads/
2. Make sure to check "Add Python to PATH" during installation
3. After installation, restart Godot

Alternative:
- Install from Microsoft Store (search for "Python")

Once Python is installed, close and restart Godot, then try again."""
		dialog.ok_button_text = "OK"
		add_child(dialog)
		dialog.popup_centered()
		return
	
	status_label.text = "Finding available port..."
	
	# Find an available port by testing which ones ComfyUI is NOT on
	var available_port = -1
	for port in PORT_RANGE:
		var http = HTTPClient.new()
		var error = http.connect_to_host("127.0.0.1", port)
		
		# If connection initiation fails or times out, port is likely available
		if error != OK:
			available_port = port
			break
		
		# Give it a moment to fail to connect if nothing is listening
		var connected = false
		for _attempt in range(3):
			http.poll()
			if http.get_status() == HTTPClient.STATUS_CONNECTED:
				connected = true
				break
			elif http.get_status() == HTTPClient.STATUS_CANT_CONNECT or http.get_status() == HTTPClient.STATUS_CONNECTION_ERROR:
				break
			await Engine.get_main_loop().process_frame
		
		if not connected:
			available_port = port
			break
	
	if available_port == -1:
		status_label.text = "Error: No available ports. Try closing other applications."
		return
	
	comfyui_port = available_port
	
	# Check if running in CPU mode
	var cpu_flag = ""
	var python_cmd = "py -3.12"  # Using Python 3.12 for CUDA support
	if cpu_mode_check and cpu_mode_check.button_pressed:
		cpu_flag = " --cpu"
		status_label.text = "Starting ComfyUI on port %d (CPU Mode - slower)..." % available_port
	else:
		status_label.text = "Starting ComfyUI on port %d..." % available_port
	
	# Create a batch file to launch ComfyUI with better error handling
	var batch_content = """@echo off
echo Starting ComfyUI...
cd /d "%s"
if not exist "main.py" (
    echo ERROR: main.py not found in ComfyUI directory!
    echo Please make sure ComfyUI is properly installed.
    pause
    exit /b 1
)
echo Launching ComfyUI on http://127.0.0.1:%d
echo Close this window to stop ComfyUI
%s main.py --listen 127.0.0.1 --port %d%s
if errorlevel 1 (
    echo.
    echo ERROR: ComfyUI failed to start!
    echo Check if dependencies are installed
    pause
)
""" % [COMFYUI_PATH, available_port, python_cmd, available_port, cpu_flag]
	
	var batch_path = COMFYUI_PATH + "\\start_comfy_godot.bat"
	
	var file = FileAccess.open(batch_path, FileAccess.WRITE)
	if file:
		file.store_string(batch_content)
		file.close()
	
	comfy_process_id = OS.create_process("cmd.exe", ["/c", "start", "cmd.exe", "/k", batch_path])
	
	if comfy_process_id != -1:
		status_label.text = "ComfyUI starting... Wait 30-60 seconds for first launch"
		# Wait longer for first-time startup
		await get_tree().create_timer(3.0).timeout
		check_comfy_status()
	else:
		status_label.text = "Failed to start ComfyUI"
	
	update_ui_state()

func _on_stop_comfy_pressed() -> void:
	if comfy_process_id == -1:
		status_label.text = "ComfyUI not running"
		return
	
	OS.kill(comfy_process_id)
	comfy_process_id = -1
	status_label.text = "ComfyUI stopped"
	update_ui_state()

func check_comfy_status() -> void:
	# Try to find ComfyUI on any configured port
	comfy_status.text = "Status: Checking..."
	comfy_status.modulate = Color.YELLOW
	
	var port = await find_comfyui_port()
	if port != -1:
		comfyui_port = port
		comfy_status.text = "Status: Connected ✓ (Port %d)" % port
		comfy_status.modulate = Color.GREEN
	else:
		comfy_status.text = "Status: Not Connected"
		comfy_status.modulate = Color.RED

func _on_provider_changed(index: int) -> void:
	current_provider = index
	
	# Show/hide API key input based on provider
	api_key_input.visible = (current_provider != Provider.LOCAL_SD)
	
	# Show/hide ComfyUI controls
	$VBox/ComfyUIPanel.visible = (current_provider == Provider.LOCAL_SD)
	
	update_ui_state()

func _on_card_selected(index: int) -> void:
	if index < 0 or index >= all_cards.size():
		return
	
	var card = all_cards[index]
	preview_label.text = "%s\n%s\n%s" % [card.card_name, card.get_type_name(), card.description]
	
	if card.card_art:
		preview_texture.texture = card.card_art
	else:
		preview_texture.texture = null

func _on_generate_selected_pressed() -> void:
	var selected = card_list.get_selected_items()
	if selected.is_empty():
		status_label.text = "No cards selected"
		return
	
	var cards_to_generate: Array[CardData] = []
	for idx in selected:
		cards_to_generate.append(all_cards[idx])
	
	await generate_cards(cards_to_generate)

func _on_generate_all_pressed() -> void:
	# Generate only for cards without art
	var cards_to_generate: Array[CardData] = []
	for card in all_cards:
		if not card.card_art:
			cards_to_generate.append(card)
	
	if cards_to_generate.is_empty():
		status_label.text = "All cards already have art!"
		return
	
	await generate_cards(cards_to_generate)

func generate_cards(cards: Array[CardData]) -> void:
	if is_generating:
		status_label.text = "Already generating..."
		return
	
	if current_provider == Provider.LOCAL_SD:
		# Check ComfyUI is running and find its port
		status_label.text = "Locating ComfyUI..."
		var available = await is_comfyui_available()
		if not available:
			status_label.text = "Error: ComfyUI not running on any port (%s). Start it first!" % ", ".join(PORT_RANGE)
			return
		status_label.text = "Found ComfyUI on port %d" % comfyui_port
	
	var api_key = api_key_input.text if current_provider != Provider.LOCAL_SD else ""
	if current_provider != Provider.LOCAL_SD and api_key.is_empty():
		status_label.text = "Error: API key required"
		return
	
	is_generating = true
	update_ui_state()
	
	progress_bar.max_value = cards.size()
	progress_bar.value = 0
	
	var generator = load("res://addons/card_art_generator/art_generator.gd").new()
	generator.current_provider = current_provider
	generator.api_key = api_key
	generator.comfyui_port = comfyui_port
	
	for i in range(cards.size()):
		var card = cards[i]
		progress_label.text = "Generating %d/%d: %s" % [i + 1, cards.size(), card.card_name]
		status_label.text = "Generating: " + card.card_name
		
		var success = await generator.generate_for_card(card)
		
		if success:
			preview_texture.texture = card.card_art
			preview_label.text = "✓ Generated: " + card.card_name
		else:
			preview_label.text = "✗ Failed: " + card.card_name
		
		progress_bar.value = i + 1
		
		# Rate limiting
		if i < cards.size() - 1:
			await get_tree().create_timer(1.0).timeout
	
	is_generating = false
	status_label.text = "Complete! Generated %d images" % cards.size()
	progress_label.text = "Done"
	
	# Reload everything to pick up new art
	await Engine.get_main_loop().process_frame
	refresh_card_list()
	update_ui_state()

func update_ui_state() -> void:
	var comfy_running = comfy_process_id != -1
	start_comfy_btn.disabled = comfy_running or current_provider != Provider.LOCAL_SD
	stop_comfy_btn.disabled = not comfy_running or current_provider != Provider.LOCAL_SD
	
	generate_selected_btn.disabled = is_generating
	generate_all_btn.disabled = is_generating
	card_list.set_block_signals(is_generating)
