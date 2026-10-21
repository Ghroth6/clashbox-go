// Copyright 2026 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//go:build tlsbudgetfail

#include "textflag.h"

// Frame plus saved BP = 760. TLS saves flags/AX (16), CALL adds 8, and
// the OHOS descriptor resolver uses 16: total 800, above the 792 limit.
// The old ordinary-indirect-call assumption only counted 792 and accepted it.
TEXT ·TooLargeNOSPLIT(SB), NOSPLIT, $752-0
	MOVQ TLS, CX
	MOVQ 0(CX)(TLS*1), BX
	RET
