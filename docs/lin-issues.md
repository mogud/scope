# Lin 裸机问题复现与复测

2026-12-16 在 Windows x64 对照官方 0.9.1 和 [0.10.0](https://github.com/mogud/lin/releases/tag/0.10.0)。**以下三项均在 0.9.1 复现，0.10.0 均已修复。** 两版 ELF 先用同一个 0.9.1 构建的模拟器运行，再用新版模拟器确认新固件的结果。

| 样例 | 0.9.1 | 0.10.0 |
| --- | --- | --- |
| 跨模块常量 | 串口输出 `05` | 输出 `55` |
| 256 / 1152 条 NOP | `BBABB` / 越界退出 3 | 两次均输出 `BBABB`，退出 0 |
| `fmt -w` 处理 `@Embed` | 写入内部标识符 | 两次格式化都保留原声明 |

以下错误现象和规避措施描述 0.9.1 的行为。下文的裸机复现均使用与本仓库相同的 [lin.toml](../lin.toml)，在单独的空目录下创建相应文件。执行命令时将 `lin` 和 `scope` 替换为本地可执行文件的实际路径。

```sh
lin build --bare --target riscv32-none --soft-float -o demo.elf
scope demo.elf --headless --stats --limit 1000000
```

## 1. 跨模块读取依赖其他常量的表达式得到零

在 `src/rate/rate.lin` 中定义三个常量和一个本模块函数。

```lin
@file:NoGC

internal const RATE: I64 = 51200
internal const COUNT: I64 = 1024
internal const BIN: I64 = RATE / COUNT
internal fun Local() -> I64 { BIN }
```

在 `src/main.lin` 中分别从调用者读取常量和调用函数，并把十位数写入串口。

```lin
import src.rate
import core.arch

pub fun Main() -> I64 {
    let uart = 0x10000000 as *U8
    VolatileWrite(uart, (48 + rate.BIN / 10) as U8)
    VolatileWrite(uart, (48 + rate.Local() / 10) as U8)
    VolatileWrite(uart, 10u8)
    for true { arch.Wfi() }
    0
}
```

预期为 `55`，得到 `05`。实际界面曾在信号发生器处显示 0 Hz，而 FFT 主频正常。项目仍由 [signal.Frequency](../src/signal/state.lin) 在定义模块内完成运算。

## 2. RV32 长距离条件分支可能落到错误地址

原现象为纵轴 ±2、±4 分度标记被误画成触发箭头，同一 ELF 在 QEMU 与 rv32 中均可复现。下面的 `src/main.lin` 用可控数量的 NOP 拉大两个基本块之间的距离，单独验证长分支问题。

```lin
import core.arch

pub fun Main() -> I64 {
    for i in 0..9 {
        if i == 4 {
            for j in 0..1 {
                VolatileWrite(0x10000000 as *U8, 65u8)
                asm(".word NOPS")
            }
        } else if i % 2 == 0 {
            VolatileWrite(0x10000000 as *U8, 66u8)
        }
    }
    VolatileWrite(0x10000000 as *U8, 10u8)
    for true { arch.Wfi() }
    0
}
```

`NOPS` 是待替换文本。先将以上内容存成 `case.txt`。下列 PowerShell 会在复现目录内生成两种长度的程序，十进制 19 即 `addi x0, x0, 0`。

```powershell
$template = [IO.File]::ReadAllText((Resolve-Path case.txt).Path)
$utf8 = [Text.UTF8Encoding]::new($false)
foreach ($n in @(256,1152)) {
    $body = $template.Replace('NOPS', (@('19') * $n -join ','))
    [IO.File]::WriteAllText((Join-Path $PWD 'src/main.lin'), $body, $utf8)
    lin build --bare --target riscv32-none --soft-float -o demo.elf
    scope demo.elf --headless --stats --limit 1000000
}
```

两个版本预期都输出 `BBABB`。256 条时正常，1152 条时模拟器在 `0x7FFFF788` 因取指地址越界停止。后一份文件中 Main 内偏移 544 处的条件分支编码为 -3360 字节，目标落在函数起点之前。RISC-V 的 B 型条件分支直接编码范围为 -4096 到 +4094 字节。

0.9.1 曾在[绘图函数](../src/lcd/raster.lin)等处用空屏障 `asm("", "memory")` 限制内联，缩短条件跳转距离。0.10.0 已移除 17 处。剩余屏障用于控制体积，全部移除会使固件占用 742,098 字节，超过项目的 512 KiB Flash。当前固件为 252,834 字节，Windows、Linux 的宿主和 QEMU 8.2.2 输出[同一冻结帧](../README.md#独立验证)。

## 3. 格式化会把 Embed 的内部占位符写入源码

把以下内容存放于 `embed.lin`，在旁边放一个 `probe.txt`，执行 `lin fmt -w embed.lin`。

```lin
@Embed("probe.txt")
const NOTE: String
```

第二行变成 `const NOTE: String = __lin_embed_placeholder`。在本例中仍可构建，但源码多出了编译器内部标识符。0.10.0 的 `just fmt` 已恢复格式化[固件字模](../src/lcd/embedded.lin)与[宿主 ELF](../host/src/embedded.lin)，再构建与运行均通过。

模拟器工程另有一份[文件级注解的复现](https://github.com/mogud/rv32/blob/54e1fb2b13c1d162f81e644206b74f0e34fe932d/docs/lin-issues.md)。
