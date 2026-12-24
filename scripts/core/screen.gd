class_name Screen
## Is it worth redrawing? Things well off the screen need not bother.


static func sees(node: CanvasItem, margin := 96.0) -> bool:
	var view := node.get_viewport().get_canvas_transform().affine_inverse() * node.get_viewport_rect()
	return view.grow(margin).has_point((node as Node2D).global_position)
