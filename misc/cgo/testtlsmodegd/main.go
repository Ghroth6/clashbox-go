// Copyright 2026 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

package main

/*
#include <stdint.h>
uintptr_t tlsmodegd_thread_id(void);
void tlsmodegd_set_cookie(int);
int tlsmodegd_cookie(void);
int tlsmodegd_round_trip(uintptr_t);
*/
import "C"

import (
	"os"
	"os/signal"
	"runtime"
	"sync"
	"sync/atomic"
	"syscall"
	"time"

	"testtlsmodegd/asmcheck"
)

var signals atomic.Uint64

func init() {
	runtime.GOMAXPROCS(4)
	ch := make(chan os.Signal, 32)
	signal.Notify(ch, syscall.SIGUSR1)
	go func() {
		for range ch {
			signals.Add(1)
		}
	}()
}

//export TLSModeGDValue
func TLSModeGDValue() C.int { return 42 }

//export TLSModeGDCallback
func TLSModeGDCallback(thread C.uintptr_t, cookie C.int) C.int {
	if C.tlsmodegd_thread_id() != thread || cookie != 77 || C.tlsmodegd_cookie() != 77 {
		return -1
	}
	return 42
}

//go:noinline
func stackProbe(depth int) int {
	var frame [256]byte
	frame[depth&255] = byte(depth)
	if depth == 0 {
		return 0
	}
	value := stackProbe(depth - 1)
	runtime.KeepAlive(&frame)
	return value + int(frame[depth&255])
}

func exercise() int {
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	thread := C.tlsmodegd_thread_id()
	C.tlsmodegd_set_cookie(77)
	if !asmcheck.Check() {
		return 1
	}
	if C.tlsmodegd_round_trip(thread) != 42 {
		return 2
	}
	if stackProbe(64) != 2080 {
		return 3
	}
	runtime.Gosched()
	if C.tlsmodegd_thread_id() != thread || C.tlsmodegd_cookie() != 77 {
		return 4
	}
	return 0
}

//export TLSModeGDExercise
func TLSModeGDExercise() C.int { return C.int(exercise()) }

//export TLSModeGDGoroutines
func TLSModeGDGoroutines() C.int {
	var failures atomic.Int32
	var done sync.WaitGroup
	for i := 0; i < 16; i++ {
		done.Add(1)
		go func() {
			defer done.Done()
			for j := 0; j < 50; j++ {
				if exercise() != 0 {
					failures.Add(1)
				}
			}
		}()
	}
	done.Wait()
	runtime.GC()
	return C.int(failures.Load())
}

//export TLSModeGDSignalCount
func TLSModeGDSignalCount() C.ulonglong { return C.ulonglong(signals.Load()) }

//export TLSModeGDPreemption
func TLSModeGDPreemption() C.int {
	prior := runtime.GOMAXPROCS(1)
	defer runtime.GOMAXPROCS(prior)
	var ready uint32
	finished := make(chan struct{})
	go func() {
		time.Sleep(20 * time.Millisecond)
		atomic.StoreUint32(&ready, 1)
		close(finished)
	}()
	asmcheck.WaitBetweenABI0Calls(&ready)
	<-finished
	value := 42
	asmcheck.BarrierBetweenABI0Calls(&value)
	return 0
}

func main() {}
