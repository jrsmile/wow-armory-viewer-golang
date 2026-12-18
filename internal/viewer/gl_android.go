package viewer

import "strings"

// Android only offers OpenGL ES 3.0; the desktop shaders are valid ES shaders
// once the version header and default precisions are swapped.
var glAttributes = [][2]int32{{17, 3}, {18, 0}, {21, 4}, {5, 1}, {6, 24}}

const touchOnly = true

func shaderSource(src string) string {
	return strings.Replace(src, "#version 330 core", "#version 300 es\nprecision highp float;\nprecision highp int;\nprecision highp sampler2D;", 1)
}
