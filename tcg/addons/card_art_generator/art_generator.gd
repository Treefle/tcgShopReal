extends RefCounted

const CARDS_PATH = "res://resources/cards"
const OUTPUT_PATH = "res://resources/card_art"

# Standard TCG card aspect ratio: 5:7 (2.5" × 3.5")
# Target resolution: 640×896 pixels (maintains perfect pixel ratio)
const TARGET_WIDTH = 640
const TARGET_HEIGHT = 896

enum Provider { LOCAL_SD, STABILITY_AI, OPENAI_DALLE }

var current_provider: Provider = Provider.LOCAL_SD
var api_key: String = ""
var comfyui_port: int = 7860  # Dynamic port, set by card_art_dock.gd

const STYLE_SUFFIX = ", trading card game art, fantasy card art, detailed illustration, vibrant colors, professional tcg artwork, centered composition, portrait orientation"

# Negative prompt to explicitly exclude UI elements
const NEGATIVE_PROMPT = "text, words, letters, numbers, borders, frame, card borders, abilities, stats, hp, attack, defense, description, title, label, watermark, signature, blurry, low quality, distorted, deformed"


func generate_for_card(card: CardData) -> bool:
	var prompt = build_prompt(card)
	print("Generating with prompt: %s" % prompt)
	
	var image_data: PackedByteArray
	
	match current_provider:
		Provider.STABILITY_AI:
			image_data = await call_stability_ai(prompt, api_key)
		Provider.OPENAI_DALLE:
			image_data = await call_openai_dalle(prompt, api_key)
		Provider.LOCAL_SD:
			image_data = await call_local_sd(prompt)
	
	if image_data.is_empty():
		push_error("Failed to generate image for: " + card.card_name)
		return false
	
	# Save image
	var filename = card.card_id + "_" + card.card_name.to_snake_case() + ".png"
	var output_file = OUTPUT_PATH + "/" + filename
	
	# Create output directory if needed
	if not DirAccess.dir_exists_absolute(OUTPUT_PATH):
		DirAccess.make_dir_recursive_absolute(OUTPUT_PATH)
	
	var image = Image.new()
	var error = image.load_png_from_buffer(image_data)
	if error != OK:
		error = image.load_jpg_from_buffer(image_data)
	
	if error == OK:
		var abs_output_file = ProjectSettings.globalize_path(output_file)
		image.save_png(abs_output_file)
		print("Saved image: %s" % abs_output_file)
		print("Image size: %dx%d" % [image.get_width(), image.get_height()])
		
		# Wait a moment for the file system to catch up
		await Engine.get_main_loop().process_frame
		await Engine.get_main_loop().process_frame
		
		# Load the texture - retry a few times in case of import delay
		var texture: Texture2D = null
		for attempt in range(10):
			texture = load(output_file)
			if texture:
				print("✓ Loaded texture: %s" % output_file)
				break
			else:
				print("  Wait attempt %d, trying to load..." % (attempt + 1))
				await Engine.get_main_loop().create_timer(0.2).timeout
		
		if texture:
			card.card_art = texture
			var card_path = find_card_path(card)
			if card_path:
				ResourceSaver.save(card, card_path)
				print("✓ Saved and updated: %s" % card.card_name)
				return true
		else:
			push_error("Failed to load generated texture at: " + output_file)
	
	push_error("Failed to save image")
	return false

func build_prompt(card: CardData) -> String:
	var positive_prompt = ""
	
	# Focus on the subject, not text or descriptions
	positive_prompt += "artwork of " + card.card_name + ", "
	
	# Add type-specific visual elements
	match card.card_type:
		CardData.CardType.CHARACTER:
			positive_prompt += "character portrait, creature, person, "
		CardData.CardType.SPELL:
			positive_prompt += "magical spell effect, arcane magic, energy, aura, "
		CardData.CardType.ITEM:
			positive_prompt += "magical item, artifact, enchanted object, "
		CardData.CardType.ENERGY:
			positive_prompt += "energy orb, magical crystal, power source, glowing, "
		CardData.CardType.LOCATION:
			positive_prompt += "fantasy environment, dramatic landscape, strategic battleground, "
	
	# Add color and rarity-based visual styling
	match card.rarity:
		CardData.Rarity.COMMON:
			positive_prompt += "simple, clear, "
		CardData.Rarity.UNCOMMON:
			positive_prompt += "detailed, well-crafted, "
		CardData.Rarity.RARE:
			positive_prompt += "impressive, highly detailed, vibrant colors, "
		CardData.Rarity.HOLO_RARE:
			positive_prompt += "stunning, iridescent, shimmering effects, highly detailed, "
		CardData.Rarity.ULTRA_RARE:
			positive_prompt += "epic, legendary, masterpiece, ultra detailed, cinematic, "
		CardData.Rarity.SECRET_RARE:
			positive_prompt += "mythical, godlike, transcendent, breathtaking, masterpiece, ultra detailed, "
	
	# Use the description as context for visual style, but don't include it as text
	positive_prompt += "inspired by: " + card.description + ", "
	
	# Strong style and quality guidelines
	positive_prompt += STYLE_SUFFIX
	
	return positive_prompt

func call_local_sd(prompt: String) -> PackedByteArray:
	# ComfyUI uses a workflow-based API, need to create a workflow JSON
	var workflow = create_comfyui_workflow(prompt)
	
	# Log the prompts being used
	print("\n" + "═".repeat(70))
	print("POSITIVE PROMPT:")
	print(prompt)
	print("\nNEGATIVE PROMPT:")
	print(NEGATIVE_PROMPT)
	print("═".repeat(70) + "\n")
	
	# Submit the workflow
	var prompt_id = await submit_comfyui_workflow(workflow)
	if prompt_id.is_empty():
		push_error("Failed to submit workflow to ComfyUI")
		return PackedByteArray()
	
	print("Submitted workflow with prompt_id: " + prompt_id)
	
	# Wait for generation to complete and get the image
	var image_data = await wait_for_comfyui_result(prompt_id)
	return image_data

func create_comfyui_workflow(prompt_text: String) -> Dictionary:
	# Basic ComfyUI workflow for text-to-image
	# Image generation uses standard TCG aspect ratio of 5:7 (2.5" × 3.5")
	# 640×896 maintains pixel-perfect aspect ratio with zero variability
	# Auto-detect first available checkpoint model
	var checkpoint_name = get_first_checkpoint_model()
	if checkpoint_name.is_empty():
		push_error("No checkpoint models found in ComfyUI/models/checkpoints/")
		checkpoint_name = "model.safetensors"  # Fallback
	
	return {
		"prompt": {
			"3": {
				"inputs": {
					"seed": randi() % 1000000,
					"steps": 20,
					"cfg": 7.0,
					"sampler_name": "euler",
					"scheduler": "normal",
					"denoise": 1.0,
					"model": ["4", 0],
					"positive": ["6", 0],
					"negative": ["7", 0],
					"latent_image": ["5", 0]
				},
				"class_type": "KSampler"
			},
			"4": {
				"inputs": {
					"ckpt_name": checkpoint_name
				},
				"class_type": "CheckpointLoaderSimple"
			},
			"5": {
				"inputs": {
					"width": 640,
					"height": 896,
					"batch_size": 1
				},
				"class_type": "EmptyLatentImage"
			},
			"6": {
				"inputs": {
					"text": prompt_text,
					"clip": ["4", 1]
				},
				"class_type": "CLIPTextEncode"
			},
			"7": {
				"inputs": {
					"text": NEGATIVE_PROMPT,
					"clip": ["4", 1]
				},
				"class_type": "CLIPTextEncode"
			},
			"8": {
				"inputs": {
					"samples": ["3", 0],
					"vae": ["4", 2]
				},
				"class_type": "VAEDecode"
			},
			"9": {
				"inputs": {
					"filename_prefix": "godot_card",
					"images": ["8", 0]
				},
				"class_type": "SaveImage"
			}
		}
	}

func submit_comfyui_workflow(workflow: Dictionary) -> String:
	var http = HTTPClient.new()
	var error = http.connect_to_host("127.0.0.1", comfyui_port)
	if error != OK:
		return ""
	
	while http.get_status() == HTTPClient.STATUS_CONNECTING or http.get_status() == HTTPClient.STATUS_RESOLVING:
		http.poll()
		await Engine.get_main_loop().process_frame
	
	if http.get_status() != HTTPClient.STATUS_CONNECTED:
		return ""
	
	var body = JSON.stringify(workflow)
	var headers = ["Content-Type: application/json"]
	error = http.request(HTTPClient.METHOD_POST, "/prompt", headers, body)
	if error != OK:
		return ""
	
	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		http.poll()
		await Engine.get_main_loop().process_frame
	
	if http.has_response():
		var rb = PackedByteArray()
		while http.get_status() == HTTPClient.STATUS_BODY:
			http.poll()
			var chunk = http.read_response_body_chunk()
			if chunk.size() == 0:
				await Engine.get_main_loop().process_frame
			else:
				rb = rb + chunk
		
		var response = JSON.parse_string(rb.get_string_from_utf8())
		if response and response.has("prompt_id"):
			return response.prompt_id
	
	return ""

func wait_for_comfyui_result(prompt_id: String) -> PackedByteArray:
	# Poll the history endpoint until the generation is complete
	var max_attempts = 120  # 2 minutes timeout
	var attempt = 0
	
	while attempt < max_attempts:
		await Engine.get_main_loop().create_timer(1.0).timeout
		
		var http = HTTPClient.new()
		var error = http.connect_to_host("127.0.0.1", comfyui_port)
		if error != OK:
			continue
		
		while http.get_status() == HTTPClient.STATUS_CONNECTING or http.get_status() == HTTPClient.STATUS_RESOLVING:
			http.poll()
			await Engine.get_main_loop().process_frame
		
		if http.get_status() != HTTPClient.STATUS_CONNECTED:
			continue
		
		error = http.request(HTTPClient.METHOD_GET, "/history/" + prompt_id, [])
		if error != OK:
			continue
		
		while http.get_status() == HTTPClient.STATUS_REQUESTING:
			http.poll()
			await Engine.get_main_loop().process_frame
		
		if http.has_response():
			var rb = PackedByteArray()
			while http.get_status() == HTTPClient.STATUS_BODY:
				http.poll()
				var chunk = http.read_response_body_chunk()
				if chunk.size() == 0:
					await Engine.get_main_loop().process_frame
				else:
					rb = rb + chunk
			
			var history = JSON.parse_string(rb.get_string_from_utf8())
			if history and history.has(prompt_id):
				var prompt_data = history[prompt_id]
				if prompt_data.has("outputs"):
					# Check if generation is complete
					for node_id in prompt_data.outputs:
						var output = prompt_data.outputs[node_id]
						if output.has("images") and output.images.size() > 0:
							var img_info = output.images[0]
							# Download the image
							var image_path = "/view?filename=%s&subfolder=%s&type=output" % [img_info.filename, img_info.get("subfolder", "")]
							return await download_comfyui_image(image_path)
		
		attempt += 1
		print("Waiting for ComfyUI... attempt %d/%d" % [attempt, max_attempts])
	
	push_error("Timeout waiting for ComfyUI generation")
	return PackedByteArray()

func download_comfyui_image(path: String) -> PackedByteArray:
	var http = HTTPClient.new()
	var error = http.connect_to_host("127.0.0.1", comfyui_port)
	if error != OK:
		return PackedByteArray()
	
	while http.get_status() == HTTPClient.STATUS_CONNECTING or http.get_status() == HTTPClient.STATUS_RESOLVING:
		http.poll()
		await Engine.get_main_loop().process_frame
	
	if http.get_status() != HTTPClient.STATUS_CONNECTED:
		return PackedByteArray()
	
	error = http.request(HTTPClient.METHOD_GET, path, [])
	if error != OK:
		return PackedByteArray()
	
	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		http.poll()
		await Engine.get_main_loop().process_frame
	
	if http.has_response():
		var rb = PackedByteArray()
		while http.get_status() == HTTPClient.STATUS_BODY:
			http.poll()
			var chunk = http.read_response_body_chunk()
			if chunk.size() == 0:
				await Engine.get_main_loop().process_frame
			else:
				rb = rb + chunk
		return rb
	
	return PackedByteArray()

func call_stability_ai(prompt: String, key: String) -> PackedByteArray:
	var http = HTTPClient.new()
	var error = http.connect_to_host("https://api.stability.ai", 443)
	if error != OK:
		return PackedByteArray()
	
	while http.get_status() == HTTPClient.STATUS_CONNECTING or http.get_status() == HTTPClient.STATUS_RESOLVING:
		http.poll()
		await Engine.get_main_loop().process_frame
	
	var headers = [
		"Authorization: Bearer " + key,
		"Content-Type: application/json"
	]
	
	var body = JSON.stringify({
		"text_prompts": [{"text": prompt}],
		"cfg_scale": 7,
		"height": TARGET_HEIGHT,
		"width": TARGET_WIDTH,
		"samples": 1,
		"steps": 30,
	})
	
	error = http.request(HTTPClient.METHOD_POST, "/v1/generation/stable-diffusion-xl-1024-v1-0/text-to-image", headers, body)
	if error != OK:
		return PackedByteArray()
	
	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		http.poll()
		await Engine.get_main_loop().process_frame
	
	if http.has_response():
		var rb = PackedByteArray()
		while http.get_status() == HTTPClient.STATUS_BODY:
			http.poll()
			var chunk = http.read_response_body_chunk()
			if chunk.size() == 0:
				await Engine.get_main_loop().process_frame
			else:
				rb = rb + chunk
		
		var json = JSON.parse_string(rb.get_string_from_utf8())
		if json and json.has("artifacts") and json.artifacts.size() > 0:
			return Marshalls.base64_to_raw(json.artifacts[0].base64)
	
	return PackedByteArray()

func call_openai_dalle(prompt: String, key: String) -> PackedByteArray:
	# Similar implementation as stability_ai but for OpenAI
	push_error("OpenAI DALL-E not yet implemented in runtime version")
	return PackedByteArray()

func get_first_checkpoint_model() -> String:
	# Try to detect ComfyUI path from common locations
	var possible_paths = [
		"C:/Users/" + OS.get_environment("USERNAME") + "/Desktop/ComfyUI/models/checkpoints",
		"C:/ComfyUI/models/checkpoints",
		"D:/ComfyUI/models/checkpoints"
	]
	
	for path in possible_paths:
		var dir = DirAccess.open(path)
		if dir:
			dir.list_dir_begin()
			var file_name = dir.get_next()
			while file_name != "":
				if file_name.ends_with(".safetensors") or file_name.ends_with(".ckpt"):
					print("Found checkpoint model: " + file_name)
					return file_name
				file_name = dir.get_next()
			dir.list_dir_end()
	
	return ""

func find_card_path(card: CardData) -> String:
	var dir = DirAccess.open(CARDS_PATH)
	if not dir:
		return ""
	
	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		if file_name.ends_with(".tres"):
			var test_card = load(CARDS_PATH + "/" + file_name) as CardData
			if test_card == card:
				return CARDS_PATH + "/" + file_name
		file_name = dir.get_next()
	
	return ""
