extends RefCounted
## Les textures de vue/textures/, réunies pour les shaders. Déposer un .png du même nom les remplace.
## Seul leur dessin sert : la teinte moyenne vient des palettes de vue/peinture.gdshaderinc.

const DOSSIER := "res://vue/textures/"
const COUCHES := ["herbe", "terre_foret", "sable", "sable_rouge", "cendre", "neige", "roche_claire", "roche_rouge", "basalte", "glace"]
const COTE := 1024

static var _sols: Texture2DArray
static var _moyennes := PackedVector3Array()
static var _bruit: Texture2D


static func brancher(mat: ShaderMaterial) -> void:
	if not _sols:
		_lire()
	mat.set_shader_parameter("sols", _sols)
	mat.set_shader_parameter("sols_moyens", _moyennes)
	mat.set_shader_parameter("bruit", _bruit)


static func _lire() -> void:
	var images: Array[Image] = []
	for nom: String in COUCHES:
		var image := (load(DOSSIER + nom + ".png") as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGB8)
		if image.get_width() != COTE or image.get_height() != COTE:
			image.resize(COTE, COTE, Image.INTERPOLATE_LANCZOS)
		var petite: Image = image.duplicate()
		petite.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
		image.generate_mipmaps()
		images.append(image)
		var c := petite.get_pixel(0, 0)
		_moyennes.append(Vector3(c.r, c.g, c.b))
	_sols = Texture2DArray.new()
	_sols.create_from_images(images)
	var source := FastNoiseLite.new()
	source.frequency = 0.012
	source.fractal_octaves = 3
	var image := source.get_seamless_image(512, 512)
	image.generate_mipmaps()
	_bruit = ImageTexture.create_from_image(image)
