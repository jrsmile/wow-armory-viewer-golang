package main

/*
#include <stdlib.h>
*/
import "C"

import (
	"context"
	"fmt"
	"os"
	"path/filepath"
	"unsafe"

	"github.com/ebitengine/purego"
)

// SDL_main is called by SDL's Java activity on its own thread once libmain.so
// (this package built with -buildmode=c-shared) is loaded.
//
//export SDL_main
func SDL_main(argc C.int, argv **C.char) C.int {
	if err := prepareAndroid(); err != nil {
		fmt.Fprintln(os.Stderr, "armory:", err)
		return 1
	}
	if err := run(context.Background(), []string{"open"}); err != nil {
		fmt.Fprintln(os.Stderr, "armory:", err)
		return 1
	}
	return 0
}

// prepareAndroid points the cache lookup at the app's private storage, since
// neither HOME nor XDG_CACHE_HOME exist for Android apps.
func prepareAndroid() error {
	lib, err := purego.Dlopen("libSDL2.so", purego.RTLD_NOW|purego.RTLD_GLOBAL)
	if err != nil {
		return err
	}
	var internalPath func() unsafe.Pointer
	purego.RegisterLibFunc(&internalPath, lib, "SDL_AndroidGetInternalStoragePath")
	ptr := internalPath()
	if ptr == nil {
		return fmt.Errorf("app storage unavailable")
	}
	dir := C.GoString((*C.char)(ptr))
	os.Setenv("HOME", dir)
	os.Setenv("XDG_CACHE_HOME", filepath.Join(dir, "cache"))
	return os.MkdirAll(filepath.Join(dir, "cache"), 0o755)
}
