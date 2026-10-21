//go:build ignore

// Copyright 2026 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

#include <dlfcn.h>
#include <stdio.h>
#include <pthread.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>

static pthread_mutex_t ready_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t ready_cond = PTHREAD_COND_INITIALIZER;
static int ready;
static int (*exercise)(void);
static atomic_int stop_signals;

static void *run_exercise(void *unused) {
    (void)unused;
    pthread_mutex_lock(&ready_lock);
    while (!ready) pthread_cond_wait(&ready_cond, &ready_lock);
    pthread_mutex_unlock(&ready_lock);
    for (int i = 0; i < 20; ++i) {
        int result = exercise();
        if (result != 0) return (void *)(intptr_t)result;
    }
    return NULL;
}

static void *send_signals(void *unused) {
    (void)unused;
    for (int i = 0; i < 1000 && !atomic_load(&stop_signals); ++i) {
        if (kill(getpid(), SIGUSR1) != 0) return (void *)1;
        usleep(1000);
    }
    return NULL;
}

int main(int argc, char **argv) {
    alarm(45);
    setvbuf(stdout, NULL, _IONBF, 0);
    if (argc < 2 || argc > 3) return 2;
    int stress = argc == 3 && strcmp(argv[2], "--stress") == 0;
    int preempt = argc == 3 && strcmp(argv[2], "--preempt") == 0;
    if (preempt) alarm(5);
    pthread_t existing[8];
    if (stress) {
        for (int i = 0; i < 8; ++i) {
            if (pthread_create(&existing[i], NULL, run_exercise, NULL)) return 5;
        }
        puts("TLSMODEGD_PROGRESS: 8 C threads created before dlopen");
    }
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
    if (preempt) {
        int (*progress)(void) = (int (*)(void))dlsym(handle, "TLSModeGDPreemption");
        if (!progress) return 14;
        puts("TLSMODEGD_PROGRESS: GOMAXPROCS(1) ABI0/atomic-loop/ABI0 begin");
        if (progress() != 0) return 15;
        puts("TLSMODEGD_PREEMPT_PASS: timer goroutine ran during the atomic loop");
    }
    if (stress) {
        exercise = (int (*)(void))dlsym(handle, "TLSModeGDExercise");
        int (*goroutines)(void) = (int (*)(void))dlsym(handle, "TLSModeGDGoroutines");
        unsigned long long (*signal_count)(void) = (unsigned long long (*)(void))dlsym(handle, "TLSModeGDSignalCount");
        if (!exercise || !goroutines || !signal_count) return 6;
        pthread_t sender;
        if (pthread_create(&sender, NULL, send_signals, NULL)) return 7;
        pthread_mutex_lock(&ready_lock);
        ready = 1;
        pthread_cond_broadcast(&ready_cond);
        pthread_mutex_unlock(&ready_lock);
        for (int i = 0; i < 8; ++i) {
            void *result;
            if (pthread_join(existing[i], &result) || result) {
                printf("TLSMODEGD_FAIL: preexisting C thread %d result=%ld\n", i, (long)result);
                return 8;
            }
        }
        puts("TLSMODEGD_PROGRESS: preexisting C threads and nested callbacks passed");
        pthread_t fresh[8];
        for (int i = 0; i < 8; ++i) {
            if (pthread_create(&fresh[i], NULL, run_exercise, NULL)) return 9;
        }
        for (int i = 0; i < 8; ++i) {
            void *result;
            if (pthread_join(fresh[i], &result) || result) {
                printf("TLSMODEGD_FAIL: new C thread %d result=%ld\n", i, (long)result);
                return 10;
            }
        }
        puts("TLSMODEGD_PROGRESS: new C threads and nested callbacks passed");
        if (goroutines() != 0) return 11;
        puts("TLSMODEGD_PROGRESS: 16 goroutines x 50 calls, stack growth and GC passed");
        usleep(10000);
        atomic_store(&stop_signals, 1);
        void *sender_result;
        if (pthread_join(sender, &sender_result) || sender_result) return 12;
        unsigned long long count = signal_count();
        if (count == 0) return 13;
        printf("TLSMODEGD_STRESS_PASS: C threads, Go/C/Go, AX/non-AX TLS, flags, XMM, SP canaries, stack growth, GC, signals=%llu\n", count);
    }
    // A Go runtime cannot be unloaded safely. Process exit releases the library.
    return 0;
}
