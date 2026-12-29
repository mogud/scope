# LinScope

用 [Lin](https://github.com/linlang-dev/lin) 编写的双通道裸机示波器。打开桌面程序就能看到运行中的波形。按 **D** 看一轮自动演示，按 **1–4** 切换信号，按 **空格**冻结画面，再按 **C** 查看另一通道的测量值和频谱。

![在 rv32 上执行 LinScope 裸机固件，依次显示正弦、脉冲、三角波、参考通道、噪声和自由运行](docs/linscope.gif)

[下载 Windows x64 便携包](https://github.com/mogud/scope/releases/latest/download/scope-windows-x64.zip) · [静态截图](docs/scope.png) · [全部按键](docs/RUN.md) · [裸机入口](src/main.lin) · [模拟器源码](https://github.com/mogud/rv32)

## 它在运行什么

这是两个独立编译的 Lin 程序。

1. **`scope.elf`** 是 RV32IM 机器码。它在没有操作系统和 GC 的环境里产生模拟采样，捕获触发沿，计算频谱和测量值，绘制 1024×600 显存，再通过 `fw_cfg` 提交给 `ramfb`。
2. **`scope.exe`** 是 Windows 原生应用。它通过 [@Embed](host/src/embedded.lin) 包含同一份 ELF，使用 [rv32](https://github.com/mogud/rv32/tree/db5339da29d4e4327bd13757f7eeb561aaa985f5) 解释执行机器指令，把客机的像素显示在原生窗口中，并通过 UART 转发输入。

图里的字、按钮、曲线、频谱和点击命中都由固件处理。信号来自软件模拟的 ADC，并未连接真实采集硬件。采样率是虚拟信号的时间尺度，桌面刷新速度取决于主机性能。

## 快速开始

拿到 Windows x64 便携包后，解压并双击 `scope.exe` 即可。单独复制 EXE 也能运行，无需安装 Lin、浏览器、WSL 或 QEMU。包内另附一份独立 ELF，方便直接装载和调试。

Linux x64 运行 `./scope`，窗口依赖 X11 或 XWayland。macOS ARM64 已交叉编译，图形窗口需要 XQuartz，尚未实机验证。无窗口模式不加载 X11。

### 从源码构建

需要 Git 和 [just](https://github.com/casey/just)。首次执行 `just setup` 时下载并校验官方 Lin 0.22.0-beta.3，SDK 仅放在本项目的 `.lin/`。宿主通过 [host/lin.toml](host/lin.toml) 的本地路径依赖 `rv32`，请将 [mogud/rv32](https://github.com/mogud/rv32) 和 `scope` 放在同一父目录。

```sh
git clone https://github.com/mogud/scope.git
cd scope
just setup
just run
```

| 命令 | 结果 |
| --- | --- |
| `just firmware` | 只构建 `.lin/bin/scope.elf`，不依赖模拟器 |
| `just size` | 查看代码段、静态存储和各函数的栈帧报告 |
| `just build` | 构建固件与内嵌固件的原生应用 |
| `just verify` | 静态检查、执行四组端到端测试、导出冻结首帧 |
| `just smoke` | 使用当前桌面测试原生窗口及画面上传 |
| `just tour` | 无窗口执行完整的六段演示，回到起始场景 |
| `just frames` | 在 `.lin/tmp/frames/` 导出 144 张 PPM 原始画面，约 253 MiB |
| `just package` | 在 `.lin/` 生成当前系统的便携包 |
| `just compare` | 可选，用 QEMU 独立执行并比对冻结帧 |

只需 Lin 即可单独构建裸机程序。下列命令从根目录执行。

```sh
lin build --bare --target riscv32-none --soft-float -o scope.elf
```

### 试着改变输入

```powershell
# 选择脉冲波，提高两档到 900 Hz，再测 CH2，可看到 1800 Hz
.\.lin\bin\scope.exe --keys 2++c

# 冻结帧、查看 CPU 状态并保存 P6 图像
.\.lin\bin\scope.exe --keys h --frames 3 --stats --regs --ppm frozen.ppm

# 传入外部固件，覆盖内嵌镜像
.\.lin\bin\scope.exe .\.lin\bin\scope.elf
```

点击底部波形和右侧操作区也可以改变设置。**空格**只冻结采集，仍可以调整时基、量程和测量通道。**F9** 暂停整个 CPU，**F10** 执行一条指令，**F5** 重新启动虚拟板。

## 信号处理

- 每次采集 1024 组双通道样本，采样率 51.2 kSa/s。CH1 可以选择正弦、脉冲、三角或宽带噪声，CH2 是缓慢移相的倍频参考。
- 默认按 CH1 上升沿的 0 V 交点触发。用相邻样本做线性插值，保留触发前 20% 的显示范围。也可以选择下降沿或自由运行。
- 峰峰值由最大值和最小值之差得到。RMS 对原始样本的平方均值取整数平方根，包含直流分量。
- 去直流、加 Hann 窗后，执行 1024 点定点 FFT。频率分辨率为 50 Hz，下方展示 0–6.4 kHz 的频谱。dBFS 采用整数近似，以 2 V 正弦峰值为参考。宽带噪声没有显著主峰时，频率栏显示 `--`。
- 固件缓存栅格背景，每帧只恢复旧轨迹覆盖的像素并重画发生变化的频谱条和数字。帧间通过机器定时器中断和 WFI 等待。

## 独立验证

[对比脚本](scripts/compare-qemu.sh) 向两台虚拟板发送同一个 `h` 字节，让固件从首次采集起保持冻结。接着分别导出图像，对 PPM 的全部字节执行 `cmp`。Linux 需要 `qemu-system-riscv32` 和 `timeout`，Windows 上的 `just compare` 使用默认 WSL 发行版运行参考端。此步骤独立于桌面版的构建和运行。

用 Lin 0.18.0 编译后，Windows x64、Linux x64 和 QEMU 8.2.2 的 `virt` 上的冻结首帧 SHA-256 均为 `b5bc2b2c0705c0c2997dffa0822dad5ad88a66792f046c12867e85fb0e736cc8`。首帧使用仓库内的字模和内置信号种子。

如要单独在 QEMU 查看固件，可执行以下命令。按键从终端串口输入。

```sh
qemu-system-riscv32 -machine virt -m 64M -bios none \
  -kernel .lin/bin/scope.elf -device ramfb -serial stdio -monitor none
```

## 源码布局

| 位置 | 职责 |
| --- | --- |
| [src/board](src/board) | UART0、机器定时器、fw_cfg 目录查找和 ramfb DMA |
| [src/signal](src/signal) | 双通道采样、触发、FFT、主频与电压测量 |
| [src/lcd](src/lcd) | 色块、抗锯齿字模、定点数字和图元 |
| [src/view](src/view) | 仪器面板、波形、频谱和显示缓存 |
| [src/control](src/control) | 串口字节、SGR 像素点击、演示切换及串口诊断 |
| [host/src](host/src) | 原生入口、内嵌 ELF 和端到端测试 |
| [host/record](host/record) | 从客机显存导出连续演示帧 |
| [tools/fonts](tools/fonts) | Windows 上的离线字模生成器 |

虚拟板为 8 MiB 连续物理内存。链接脚本配置见 [lin.toml](lin.toml)。固件映像从 `0x80000000` 起，栈和静态 RAM 位于 `0x80080000–0x800fffff`。显存从 `0x80100000` 起，栅格缓存从 `0x80360000` 起，采样和 FFT 工作区从 `0x80600000` 起，DMA 配置位于 `0x807f0000`。这些固定地址的工作区不计入编译器报告的静态 RAM 占用。

## 字体

内置 ASCII 字模源自 [IBM Plex Sans 和 IBM Plex Mono](https://github.com/IBM/plex/tree/ba3013d72a8419a22c758cc51c44e04ac7ea565b)，遵循 [SIL Open Font License 1.1](src/lcd/OFL.txt)。普通构建不需要字体文件。在 Windows 上用 `just fonts` 可按固定版本和 SHA-256 下载原字体，临时载入进程并重新生成字模。
