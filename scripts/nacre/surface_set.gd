class_name NacreSurfaceSet
extends Resource
## Pre-compressed texture layers. The array is created on load, which keeps the
## resource readable by headless tools and avoids import-time recompression.
@export var images: Array[Image] = []
var _array: Texture2DArray

func texture() -> Texture2DArray:
	if _array == null:
		_array = Texture2DArray.new()
		_array.create_from_images(images)
	return _array
