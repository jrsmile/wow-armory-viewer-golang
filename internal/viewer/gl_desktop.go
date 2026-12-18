//go:build (linux && !android) || (windows && amd64)

package viewer

var glAttributes = [][2]int32{{17, 3}, {18, 3}, {21, 1}, {5, 1}, {6, 24}}

const touchOnly = false

func shaderSource(src string) string { return src }
