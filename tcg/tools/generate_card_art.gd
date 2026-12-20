@tool
extends EditorScript

## Card Art Generator - EditorScript version
## 
## NOTE: This script has been superseded by the Card Art Generator plugin!
## For a much better experience with a visual interface:
##
## 1. Go to: Project > Project Settings > Plugins
## 2. Enable "Card Art Generator"
## 3. Look for the new "Card Art Generator" tab in the top-right dock
##
## You can still run this script via Tools > Execute Script if needed.

func _run() -> void:
	print("╔═══════════════════════════════════════════════════════════╗")
	print("║   Card Art Generator Plugin Available!                   ║")
	print("╠═══════════════════════════════════════════════════════════╣")
	print("║  Enable it at:                                            ║")
	print("║  Project > Project Settings > Plugins                     ║")
	print("║  > Card Art Generator > Enable                            ║")
	print("║                                                           ║")
	print("║  Then find the 'Card Art Generator' tab in the            ║")
	print("║  top-right dock for a full visual interface!             ║")
	print("╚═══════════════════════════════════════════════════════════╝")


func load_all_cards() -> Array[CardData]:
	var cards: Array[CardData] = []
	var dir = DirAccess.open(CARDS_PATH)
	if not dir:
		push_error("Failed to open cards directory: " + CARDS_PATH)
		return cards
	
	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var card_path = CARDS_PATH + "/" + file_name
			var card = load(card_path) as CardData
			if card:
				cards.append(card)
		file_name = dir.get_next()
	dir.list_dir_end()
	
	return cards

func generate_card_art(card: CardData, api_key: String) -> bool:
	var prompt = build_prompt(card)
	print("Prompt: %s" % prompt)
	
	var image_data: PackedByteArray
	
	match PROVIDER:
		AIProvider.STABILITY_AI:
			image_data = await call_stability_ai(prompt, api_key)
		AIProvider.OPENAI_DALLE:
			image_data = await call_openai_dalle(prompt, api_key)
		AIProvider.LOCAL_SD:
			image_data = await call_local_sd(prompt)
	
	if image_data.is_empty():
		push_error("Failed to generate image for: " + card.card_name)
		return false
	
	# Save image
	var filename = card.card_id + "_" + card.card_name.to_snake_case() + ".png"
	var output_file = OUTPUT_PATH + "/" + filename
	
	var image = Image.new()
	var error = image.load_png_from_buffer(image_data)
	if error != OK:
		# Try jpg if png fails
		error = image.load_jpg_from_buffer(image_data)
	
	if error == OK:
		image.save_png(output_file)
		print("Saved: %s" % output_file)
		
		# Update card resource
		card.card_art = load(output_file)
		var card_path = CARDS_PATH + "/" + find_card_filename(card)
		ResourceSaver.save(card, card_path)
		print("Updated card resource")
		return true
	else:
		push_error("Failed to load image data")
		return false

func build_prompt(card: CardData) -> String:
	var prompt = ""
	
	# Card name and description
	prompt += card.card_name + ", "
	prompt += card.description + ", "
	
	# Add type-specific details
	match card.card_type:
		CardData.CardType.CHARACTER:
			prompt += "character portrait, "
		CardData.CardType.SPELL:
			prompt += "magical spell effect, "
		CardData.CardType.ITEM:
			prompt += "magical item, artifact, "
		CardData.CardType.ENERGY:
			prompt += "energy orb, power source, "
		CardData.CardType.LOCATION:
			prompt += "fantasy landscape, battlefield location, scenic environment, "
	
	# Add rarity-based quality
	match card.rarity:
		CardData.Rarity.ULTRA_RARE, CardData.Rarity.SECRET_RARE:
			prompt += "epic, legendary, highly detailed, masterpiece, "
		CardData.Rarity.HOLO_RARE, CardData.Rarity.RARE:
			prompt += "impressive, detailed, "
	
	# Add style suffix
	prompt += STYLE_SUFFIX
	
	return prompt

func call_stability_ai(prompt: String, api_key: String) -> PackedByteArray:
	var http = HTTPClient.new()
	var error = http.connect_to_host("https://api.stability.ai", 443)
	if error != OK:
		push_error("Connection failed")
		return PackedByteArray()
	
	while http.get_status() == HTTPClient.STATUS_CONNECTING or http.get_status() == HTTPClient.STATUS_RESOLVING:
		http.poll()
		await Engine.get_main_loop().process_frame
	
	if http.get_status() != HTTPClient.STATUS_CONNECTED:
		push_error("Could not connect")
		return PackedByteArray()
	
	var headers = [
		"Authorization: Bearer " + api_key,
		"Content-Type: application/json"
	]
	
	var body = JSON.stringify({
		"text_prompts": [{"text": prompt}],
		"cfg_scale": 7,
		"height": 768,
		"width": 512,
		"samples": 1,
		"steps": 30,
	})
	
	error = http.request(HTTPClient.METHOD_POST, "/v1/generation/stable-diffusion-xl-1024-v1-0/text-to-image", headers, body)
	if error != OK:
		push_error("Request failed")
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

func call_openai_dalle(prompt: String, api_key: String) -> PackedByteArray:
	var http = HTTPClient.new()
	var error = http.connect_to_host("https://api.openai.com", 443)
	if error != OK:
		push_error("Connection failed")
		return PackedByteArray()
	
	while http.get_status() == HTTPClient.STATUS_CONNECTING or http.get_status() == HTTPClient.STATUS_RESOLVING:
		http.poll()
		await Engine.get_main_loop().process_frame
	
	var headers = [
		"Authorization: Bearer " + api_key,
		"Content-Type: application/json"
	]
	
	var body = JSON.stringify({
		"model": "dall-e-3",
		"prompt": prompt,
		"n": 1,
		"size": "1024x1792",
		"quality": "standard"
	})
	
	error = http.request(HTTPClient.METHOD_POST, "/v1/images/generations", headers, body)
	if error != OK:
		push_error("Request failed")
		return PackedByteArray()
	
	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		http.poll()
		await Engine.get_main_loop().process_frame
	
	var response = await http.request_completed
	http.queue_free()
	
	if response[1] == 200:
		var json = JSON.parse_string(response[3].get_string_from_utf8())
		if json and json.has("data") and json.data.size() > 0:
			var image_url = json.data[0].url
			return await download_image(image_url)
	
	return PackedByteArray()

func call_local_sd(prompt: String) -> PackedByteArray:
	var http = HTTPClient.new()
	var error = http.connect_to_host("http://127.0.0.1", 7860)
	if error != OK:
		push_error("Connection failed")
		return PackedByteArray()
	
	while http.get_status() == HTTPClient.STATUS_CONNECTING or http.get_status() == HTTPClient.STATUS_RESOLVING:
		http.poll()
		await Engine.get_main_loop().process_frame
	
	var body = JSON.stringify({
		"prompt": prompt,
		"negative_prompt": "blurry, low quality, distorted, ugly, bad anatomy, text, watermark",
		"steps": 25,
		"width": 512,
		"height": 768,
		"cfg_scale": 7,
		"sampler_name": "DPM++ 2M Karras"
	})
	
	var headers = ["Content-Type: application/json"]
	error = http.request(HTTPClient.METHOD_POST, "/sdapi/v1/txt2img", headers, body)
	if error != OK:
		push_error("Request failed")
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
		if json and json.has("images") and json.images.size() > 0:
			return Marshalls.base64_to_raw(json.images[0])
	
	return PackedByteArray()

func download_image(url: String) -> PackedByteArray:
	var http = HTTPRequest.new()
	add_child(http)
	
	var error = http.request(url)
	if error != OK:
		return PackedByteArray()
	
	var response = await http.request_completed
	http.queue_free()
	
	if response[1] == 200:
		return response[3]
	
	return PackedByteArray()

func find_card_filename(card: CardData) -> String:
	var dir = DirAccess.open(CARDS_PATH)
	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		if file_name.ends_with(".tres"):
			var test_card = load(CARDS_PATH + "/" + file_name) as CardData
			if test_card == card:
				return file_name
		file_name = dir.get_next()
	return ""
