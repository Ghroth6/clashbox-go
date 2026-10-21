// Copyright 2026 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

#include "textflag.h"

TEXT ·Check(SB), NOSPLIT, $24-1
	MOVQ $0x12345678, 0(SP)
	MOVQ $0x23456789, 8(SP)
	MOVQ $111, AX
	MOVQ $222, DX
	MOVQ $333, DI
	MOVQ $444, SI
	MOVQ $555, R11
	MOVQ AX, X0
	CMPQ DX, DX
	MOVQ TLS, CX
	JNE bad
	CMPQ AX, $111
	JNE bad
	CMPQ DX, $222
	JNE bad
	CMPQ DI, $333
	JNE bad
	CMPQ SI, $444
	JNE bad
	CMPQ R11, $555
	JNE bad
	MOVQ X0, BX
	CMPQ BX, $111
	JNE bad
	MOVQ 0(CX)(TLS*1), BX
	TESTQ BX, BX
	JE bad
	CMPQ DX, DX
	MOVQ TLS, AX
	JNE bad
	MOVQ 0(AX)(TLS*1), R8
	CMPQ BX, R8
	JNE bad
	XORQ R9, R9
	SUBQ $1, R9
	MOVQ TLS, R10
	JCC bad
	MOVQ 0(TLS), R10
	CMPQ BX, R10
	JNE bad
	MOVQ 0(SP), AX
	CMPQ AX, $0x12345678
	JNE bad
	MOVQ 8(SP), AX
	CMPQ AX, $0x23456789
	JNE bad
	MOVB $1, ret+0(FP)
	RET
bad:
	MOVB $0, ret+0(FP)
	RET
