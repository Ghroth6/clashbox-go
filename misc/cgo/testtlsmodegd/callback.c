// Copyright 2026 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

#include <pthread.h>
#include <stdint.h>
#include "_cgo_export.h"

static __thread int cookie;
uintptr_t tlsmodegd_thread_id(void) { return (uintptr_t)pthread_self(); }
void tlsmodegd_set_cookie(int value) { cookie = value; }
int tlsmodegd_cookie(void) { return cookie; }
int tlsmodegd_round_trip(uintptr_t thread) {
    if (cookie != 77) return -2;
    int result = TLSModeGDCallback(thread, 77);
    return cookie == 77 ? result : -3;
}
