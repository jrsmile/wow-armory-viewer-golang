package viewer

import "github.com/ebitengine/purego"

func openSDL() (uintptr, error) {
	return purego.Dlopen("libSDL2.so", purego.RTLD_NOW|purego.RTLD_LOCAL)
}

func closeSDL(lib uintptr) {}
