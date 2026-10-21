// Copyright 2011 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

package objabi

import (
	"internal/abi"
	"internal/buildcfg"
)

// AMD64TLSDescResolverStack is the stack used by the OHOS AMD64 TLS descriptor
// resolver, excluding CALL's return address. The supported resolver preserves
// DX and CX with two pushes and makes no further calls. This is an OHOS loader
// contract, not a bound for arbitrary ELF loaders (for example glibc).
const AMD64TLSDescResolverStack = 16

// AMD64TLSDescMaxStack includes saved flags, saved AX, CALL's return address,
// and the resolver's own stack. A TLS load can run before a stack split check
// or in morestack before switching to g0.
const AMD64TLSDescMaxStack = 8 + 8 + 8 + AMD64TLSDescResolverStack

func StackNosplit(race bool) int {
	// This arithmetic must match that in runtime/stack.go:stackNosplit.
	return abi.StackNosplitBase * stackGuardMultiplier(race)
}

// stackGuardMultiplier returns a multiplier to apply to the default
// stack guard size. Larger multipliers are used for non-optimized
// builds that have larger stack frames or for specific targets.
func stackGuardMultiplier(race bool) int {
	// This arithmetic must match that in internal/runtime/sys/consts.go:StackGuardMultiplier.
	n := 1
	// On AIX, a larger stack is needed for syscalls.
	if buildcfg.GOOS == "aix" {
		n += 1
	}
	// The race build also needs more stack.
	if race {
		n += 1
	}
	return n
}
