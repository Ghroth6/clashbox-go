# clashbox-go：OHOS 专用 Go 编译器

本仓派生自 [wefuture/golang_go 的 feature/tlsgd_mode_support 分支](https://gitee.com/wefuture/golang_go/tree/feature/tlsgd_mode_support)，用于 OHOS TLS GD 构建，保留本工程的 bootstrap 修正。普通官方 Go 发行版不能直接替代这里所需的专用编译器。

编译器准备及工程验证步骤见 [clashbox-meta](https://github.com/Ghroth6/clashbox-meta)（私有，需权限）；标准工作空间中的协调仓位于 `../../meta`。自动化协作入口见 [AGENTS.md](AGENTS.md)。当前核心构建仍使用此 OHOS Go 编译器，集成入口为应用仓 app/ENVIRONMENT.md；实际工具、制品及验收从该仓 docs/delivery/verification/README.md 定位。编译器历史准备说明从 docs/reference/README.md 的历史退役材料章节进入。

受 Git 管理的编译器源码、生成的 `bin/go.exe` 与 `local/` 中的 bootstrap 缓存分别管理。取得源码不等于已经取得可运行编译器；缓存不等于工具链制品，也不替代构建输入回执。独立工具链交付仍未收敛，不能将此仓随旧应用一并删除。

`-tlsmodegd` 保留 ARM64 路径，并为 `GOOS=linux` 的 AMD64 `c-shared` 增加 TLS descriptor 支持。AMD64 当前依赖 OHOS resolver 的具体寄存器和栈合同，不代表任意 Linux/glibc 加载器兼容；实现边界、ELF 门禁和线程／回调／信号回归入口见 [TLS 回归说明](misc/cgo/testtlsmodegd/README.md)。构建工具链须记录实际 make 时的源码提交及 `go.exe` 和全部工具摘要，不能用日后 GOROOT 的 HEAD 代替二进制来源。

## 上游原始说明

以下为 Go 上游介绍，其通用下载安装流程不等同于本工程的 OHOS 编译器准备流程。

# The Go Programming Language

Go is an open source programming language that makes it easy to build simple,
reliable, and efficient software.

![Gopher image](https://golang.org/doc/gopher/fiveyears.jpg)
*Gopher image by [Renee French][rf], licensed under [Creative Commons 4.0 Attribution license][cc4-by].*

Our canonical Git repository is located at https://go.googlesource.com/go.
There is a mirror of the repository at https://github.com/golang/go.

Unless otherwise noted, the Go source files are distributed under the
BSD-style license found in the LICENSE file.

### Download and Install

#### Binary Distributions

Official binary distributions are available at https://go.dev/dl/.

After downloading a binary release, visit https://go.dev/doc/install
for installation instructions.

#### Install From Source

If a binary distribution is not available for your combination of
operating system and architecture, visit
https://go.dev/doc/install/source
for source installation instructions.

### Contributing

Go is the work of thousands of contributors. We appreciate your help!

To contribute, please read the contribution guidelines at https://go.dev/doc/contribute.

Note that the Go project uses the issue tracker for bug reports and
proposals only. See https://go.dev/wiki/Questions for a list of
places to ask questions about the Go language.

[rf]: https://reneefrench.blogspot.com/
[cc4-by]: https://creativecommons.org/licenses/by/4.0/
