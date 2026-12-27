class_name CollectionCount
extends UiView
# How much of everything there is to catch they have

func mounted() -> void: watch(&"catches")

func render() -> Variant:
	var found := Collection.FINDS.filter(func(find: String) -> bool: return UiState.the.catches.has(find)).size()
	return H.label("%d of %d" % [found, Collection.FINDS.size()], &"MutedNumber")
