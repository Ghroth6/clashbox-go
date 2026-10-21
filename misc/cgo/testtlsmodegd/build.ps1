[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Go,
    [Parameter(Mandatory)][string]$NativeSdk,
    [Parameter(Mandatory)][string]$Out,
    [ValidateSet('amd64','arm64')][string]$Architecture='amd64',
    [switch]$InitialExec,
    [switch]$CheckNoSplitBudget,
    [switch]$CompilerListing
)
$ErrorActionPreference='Stop'
$taskGo=(Resolve-Path -LiteralPath $Go).Path
$taskSdk=(Resolve-Path -LiteralPath $NativeSdk).Path
$taskOut=[IO.Path]::GetFullPath($Out)
New-Item -ItemType Directory -Force -Path $taskOut,(Join-Path $taskOut 'tmp'),(Join-Path $taskOut 'cache') | Out-Null
$env:GOENV='off'; $env:GOTOOLCHAIN='local'; $env:GOOS='linux'; $env:GOARCH=$Architecture
$env:CGO_ENABLED='1'; $env:GOAMD64='v1'; $env:GOFLAGS=''; $env:GOMAXPROCS='4'
$env:GOPROXY='off'; $env:GOSUMDB='off'; $env:GOCACHE=Join-Path $taskOut 'cache'
$env:GOTMPDIR=Join-Path $taskOut 'tmp'; $env:TMP=$env:GOTMPDIR; $env:TEMP=$env:GOTMPDIR
$env:CC=Join-Path $taskSdk 'llvm/bin/clang.exe'
$taskReadelf=Join-Path $taskSdk 'llvm/bin/llvm-readelf.exe'
$taskTarget=if ($Architecture -eq 'amd64') { 'x86_64-linux-ohos' } else { 'aarch64-linux-ohos' }
$taskSysroot=(Join-Path $taskSdk 'sysroot').Replace('\','/')
$env:CGO_CFLAGS="--target=$taskTarget --sysroot=$taskSysroot -D__MUSL__ -fPIC"
$env:CGO_LDFLAGS="--target=$taskTarget --sysroot=$taskSysroot"
$taskLibrary=Join-Path $taskOut 'libtlsmodegd.so'
$taskArgs=@('-C',$PSScriptRoot,'build','-buildvcs=false','-buildmode=c-shared','-o',$taskLibrary)
if (!$InitialExec) { $taskArgs+='-tlsmodegd' }
if ($CheckNoSplitBudget) { $taskArgs+=@('-tags=tlsbudgetfail') }
if ($CompilerListing) { $taskArgs+=@('-gcflags=testtlsmodegd/asmcheck=-S') }
$taskArgs+='.'
& $taskGo @taskArgs *> (Join-Path $taskOut 'build.log')
if ($CheckNoSplitBudget) {
    if ($LASTEXITCODE -eq 0) { throw 'Unsafe NOSPLIT TLS resolver frame was accepted' }
    $taskBuildLog=Get-Content -LiteralPath (Join-Path $taskOut 'build.log') -Raw
    if ($taskBuildLog -notmatch 'TooLargeNOSPLIT.*nosplit stack over 792 byte limit') {
        throw "Expected the descriptor stack budget diagnostic; see $taskOut/build.log"
    }
    Write-Output 'TLSMODEGD_NOSPLIT_PASS: rejected the 800-byte resolver path at the 792-byte limit'
    return
}
if ($LASTEXITCODE -ne 0) { throw "Go build failed; see $taskOut/build.log" }
$taskDriver=Join-Path $taskOut 'tlsmodegd_driver'
& $env:CC "--target=$taskTarget" "--sysroot=$taskSysroot" (Join-Path $PSScriptRoot 'driver.c') -ldl -pthread -o $taskDriver *> (Join-Path $taskOut 'driver-build.log')
if ($LASTEXITCODE -ne 0) { throw "C build failed; see $taskOut/driver-build.log" }
$taskElf=& $taskReadelf -h -d -r $taskLibrary
if ($LASTEXITCODE -ne 0) { throw 'ELF inspection failed' }
$taskElf | Set-Content -LiteralPath (Join-Path $taskOut 'elf.txt') -Encoding utf8NoBOM
$taskStatic=[bool]($taskElf -match 'STATIC_TLS')
$taskIE=[bool]($taskElf -match 'R_X86_64_TPOFF64|R_AARCH64_TLS_TPREL64')
$taskGD=[bool]($taskElf -match 'R_X86_64_TLSDESC|R_AARCH64_TLSDESC')
[ordered]@{
    arguments=$taskArgs; architecture=$Architecture; target=$taskTarget
    goVersion=(& $taskGo version); goSha256=(Get-FileHash -Algorithm SHA256 -LiteralPath $taskGo).Hash
    clangSha256=(Get-FileHash -Algorithm SHA256 -LiteralPath $env:CC).Hash
    librarySha256=(Get-FileHash -Algorithm SHA256 -LiteralPath $taskLibrary).Hash
    driverSha256=(Get-FileHash -Algorithm SHA256 -LiteralPath $taskDriver).Hash
    staticTLS=$taskStatic; initialExecRelocation=$taskIE; descriptorRelocation=$taskGD
    targetExecution='not run by build script'
} | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $taskOut 'result.json') -Encoding utf8NoBOM
if ($InitialExec) {
    if (!$taskStatic -or !$taskIE -or $taskGD) { throw 'Expected unchanged initial-exec TLS' }
} elseif ($taskStatic -or $taskIE -or !$taskGD) {
    throw 'General-dynamic TLS required: descriptor relocation, no initial-exec relocation or STATIC_TLS'
}
Write-Output $taskLibrary
Write-Output $taskDriver
