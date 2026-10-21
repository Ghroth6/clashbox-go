// Copyright 2026 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

#include <dlfcn.h>
#include <stdio.h>
#include <unistd.h>

int main(int argc, char **argv) {
    alarm(20);
    setvbuf(stdout, NULL, _IONBF, 0);
    if (argc != 2) return 2;
    puts("TLSMODEGD_PROGRESS: dlopen begin");
    void *handle = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
    if (handle == NULL) {
        printf("DLOPEN_FAILED: %s\n", dlerror());
        return 3;
    }
    puts("TLSMODEGD_PROGRESS: dlopen returned");
    int (*value)(void) = (int (*)(void))dlsym(handle, "TLSModeGDValue");
    puts("TLSMODEGD_PROGRESS: exported Go call begin");
    if (value == NULL || value() != 42) return 4;
    puts("TLSMODEGD_PASS: dlopen and exported Go call");
    // A Go runtime cannot be unloaded safely. Process exit releases the library.
    return 0;
}
