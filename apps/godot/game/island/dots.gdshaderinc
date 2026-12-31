// For edges of ever fewer dots: from 0 to 1, another number for each pixel, spread evenly. What's gone by more than that isn't drawn.
float dots_at(vec2 at) { return fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715)))); }
