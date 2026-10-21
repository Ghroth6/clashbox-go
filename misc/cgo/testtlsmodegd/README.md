# OHOS general-dynamic TLS regression

`go build -buildmode=c-shared -tlsmodegd` supports the existing ARM64 path and
an AMD64 TLS descriptor path. AMD64 requires the gc compiler and `GOOS=linux`.
The AMD64 implementation targets OHOS; it is not a claim of compatibility with
every Linux loader.

## Loader and calling contract

`MOVQ TLS, reg` still returns the offset from the thread pointer to Go's `g`
slot. The following TLS memory operand still uses FS. The descriptor resolver
preserves general and vector registers except AX, and may change processor
flags, as specified in the [x86-64 psABI](https://gitlab.com/x86-psABIs/x86-64-ABI)
and the [descriptor proposal](https://www.fsfla.org/~lxoliva/writeups/TLS/RFC-TLSDESC-x86.txt).
The assembler saves flags and, when needed, AX around a real indirect CALL.
Every push/pop has stack metadata. Each descriptor sequence and its immediately
following TLS access are asynchronous-preemption unsafe because the offset can
differ between threads. Separate accesses do not make intervening ordinary Go
code unsafe. Existing unsafe-point PCDATA breaks the marking scan so write
barrier transitions keep their meaning. Hand-written assembly already excludes
asynchronous preemption through the runtime's `FuncFlagAsm` check.

The supported OHOS AMD64 resolver must be an unsplittable leaf using at most
16 bytes below its return address. The linker counts those 16 bytes, the
CALL's 8-byte return address, and up to 16 bytes of caller saves. It also
counts this 40-byte TLS cost before `morestack` switches away from the user
stack. This is a specific loader contract: loaders that allocate memory or
save more state in their resolver require separate implementation and
validation. Runtime preloading is not part of this mode.

The runtime's retained TLS offsets do not cross scheduling calls: the
`systemstack` and `asmcgocall` intervals only cross
`gosave_systemstack_switch`, a NOSPLIT assembly helper that saves state and
does not schedule. `morestack`'s intervening error calls do not return.
The callback and C-call paths reload TLS after calls that can switch the
active goroutine or thread. Any future caller retaining an offset across
a scheduling call must reload it before the next TLS memory access.

## Build and run

On Windows, use an already built compiler and the Native SDK explicitly:

```powershell
./build.ps1 -Go '<compiler-root>/bin/go.exe' -NativeSdk '<native-sdk>' -Out '<fresh-output-directory>'
```

The script checks actual ELF dynamic flags and relocations, emits the shared
library and a C driver, and records their hashes. It does not execute a target
or connect to a device. A passing GD artifact has a TLS descriptor relocation
and neither `STATIC_TLS` nor an initial-exec TLS relocation.

After copying both outputs through the separately authorized target workflow:

```text
tlsmodegd_driver /absolute/path/libtlsmodegd.so
tlsmodegd_driver /absolute/path/libtlsmodegd.so --stress
tlsmodegd_driver /absolute/path/libtlsmodegd.so --preempt
```

The first command checks ordinary `dlopen(RTLD_NOW|RTLD_LOCAL)` and an exported
Go call. The second has a 45-second process alarm and reports stages. It checks
eight C threads created before loading, eight created afterward, nested
Go/C/Go callbacks, 16 goroutines making 50 calls each, locked thread identity,
C TLS canaries, stack growth, GC, and concurrent SIGUSR1 delivery. On AMD64,
assembly also checks AX and other TLS destinations, the direct TLS form,
zero/carry flags, XMM0, live caller registers, and SP-relative stack canaries.
The ARM64 build retains the existing descriptor path; its AMD64-specific
assembly check is omitted.

`--preempt` has a five-second process alarm. At `GOMAXPROCS(1)`, it requires a
timer goroutine to stop an atomic loop between two ABI0 calls. A broad TLS
unsafe interval starves that goroutine. `-CompilerListing` saves actual `-S`
output; `check-listing.ps1 -Listing <build.log> -Report <report.json>` decodes
unsafe-point state at each descriptor instruction, after a real write barrier,
and at the ordinary loop branch.

The budget counterexample is a separate expected-failure build:

```powershell
./build.ps1 -Go '<compiler-root>/bin/go.exe' -NativeSdk '<native-sdk>' -Out '<fresh-output-directory>' -CheckNoSplitBudget
```

It requires the linker to reject an 800-byte NOSPLIT path at the 792-byte
limit. Treating its descriptor CALL as an ordinary indirect Go call incorrectly
accepts that program. `-InitialExec` checks that the default AMD64 build still
emits the prior initial-exec model; `-Architecture arm64` checks the existing
ARM64 descriptor model. These artifact checks do not establish target execution.
