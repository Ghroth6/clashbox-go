// Copyright 2026 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

package asmcheck

import "sync/atomic"

var barrierPointer *int

// BarrierBetweenABI0Calls supplies a real write-barrier unsafe/safe transition
// between compiler-generated TLS reloads after assembly calls.
//
//go:noinline
func BarrierBetweenABI0Calls(pointer *int) {
	noOp()
	barrierPointer = pointer
	noOp()
}

// WaitBetweenABI0Calls must keep the ordinary loop asynchronously preemptible.
// Neither an explicit Go call nor a channel operation yields inside the loop.
//
//go:noinline
func WaitBetweenABI0Calls(ready *uint32) {
	noOp()
	for atomic.LoadUint32(ready) == 0 {
	}
	noOp()
}

func noOp()
