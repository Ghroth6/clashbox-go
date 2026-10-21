// Copyright 2026 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

#include <dlfcn.h>
#include <stdio.h>

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    void *handle = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
    if (handle == NULL) {
        printf("DLOPEN_FAILED: %s\n", dlerror());
        return 3;
    }
    int (*value)(void) = (int (*)(void))dlsym(handle, "TLSModeGDValue");
    if (value == NULL || value() != 42) return 4;
    puts("TLSMODEGD_PASS: dlopen and exported Go call");
    // A Go runtime cannot be unloaded safely. Process exit releases the library.
    return 0;
}
