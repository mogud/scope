set windows-shell := ["powershell.exe", "-NoLogo", "-NoProfile", "-Command"]

version := "0.9.1"
sha256 := "e62bd59a96cde9aaa7a469a3bb1afb86855f52cfdd847bc52de5e1889af4e61f"
ext := if os() == "windows" { ".exe" } else { "" }
local_lin := "./.lin/bin/lin" + ext
lin := if path_exists(local_lin) == "true" { local_lin } else { "lin" }
nested_lin := if path_exists(local_lin) == "true" { "../" + local_lin } else { "lin" }

default:
    @just --list

# 安装官方 Windows x64 工具链到本项目，不改系统 PATH
[windows]
setup:
    @$ErrorActionPreference = 'Stop'; \
    $pkg = 'lin-{{version}}-windows-x86_64'; \
    $zip = ".lin/tmp/$pkg.zip"; $stage = ".lin/tmp/sdk/$pkg"; \
    New-Item -ItemType Directory -Force -Path .lin/bin,.lin/tmp/sdk | Out-Null; \
    $sha = [System.Security.Cryptography.SHA256]::Create(); \
    $digest = { [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $zip).Path))).Replace('-', '') }; \
    if (!(Test-Path -LiteralPath $zip) -or (& $digest) -ne '{{sha256}}') { \
        $url = "https://github.com/mogud/lin/releases/download/{{version}}/$pkg.zip"; \
        curl.exe -fSL --retry 2 -o $zip $url; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } \
    }; \
    if ((& $digest) -ne '{{sha256}}') { throw 'Lin release SHA-256 mismatch' }; \
    $sha.Dispose(); tar.exe -xf $zip -C .lin/tmp/sdk; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }; \
    foreach ($dir in @('core', 'std', 'runtime')) { Copy-Item -LiteralPath "$stage/$dir" -Destination .lin -Recurse -Force }; \
    Copy-Item -LiteralPath "$stage/bin/lin.exe" -Destination .lin/bin/lin.exe -Force; \
    & './.lin/bin/lin.exe' version


[unix]
setup:
    sh scripts/setup.sh

elf := ".lin/bin/scope.elf"
app := "./.lin/bin/scope" + ext

# 单独构建零操作系统依赖的 RV32 固件
firmware:
    {{lin}} build --bare --target riscv32-none --soft-float -o {{elf}}

size:
    {{lin}} build --bare --target riscv32-none --soft-float --size-report -o {{elf}}

[windows]
_embed: firmware
    @Copy-Item -LiteralPath {{elf}} -Destination host/src/scope.elf -Force

[unix]
_embed: firmware
    cp {{elf}} host/src/scope.elf

check: _embed
    {{lin}} check --bare --deny-warnings
    cd host; {{nested_lin}} check --deny-warnings

# 将独立 ELF 原样嵌入宿主
build: _embed
    cd host; {{nested_lin}} build -o ../{{app}}

test *args: _embed
    cd host; {{nested_lin}} test {{args}}

run *args: build
    {{app}} {{args}}

verify: check test build
    {{app}} --keys h --frames 3 --stats --ppm .lin/bin/frozen.ppm

# 在本地桌面验证原生窗口
smoke: build
    {{app}} --smoke --frames 4 --stats

# 完整走过六个演示场景
tour: build
    {{app}} --keys d --headless --frames 145 --limit 3000000000 --stats

# 由真实固件导出完整演示周期的 PPM 序列
frames: firmware
    cd host; {{nested_lin}} build record/main.lin -o ../.lin/bin/record{{ext}}
    ./.lin/bin/record{{ext}}

# 可选的独立 QEMU 像素比对
[linux]
compare: build
    sh scripts/compare-qemu.sh

[windows]
compare: build
    wsl.exe --exec sh scripts/compare-qemu.sh

# Windows 专用字库生成器，日常构建不需要此步骤
[windows]
fonts:
    @& ./scripts/Fetch-Fonts.ps1
    cd tools; {{nested_lin}} build -o ../.lin/bin/fonts.exe
    ./.lin/bin/fonts.exe

[windows]
fmt:
    @Get-ChildItem -LiteralPath src,host/src,host/record,tools/fonts -Recurse -File -Filter '*.lin' | Where-Object { $_.Name -ne 'embedded.lin' } | ForEach-Object { & '{{lin}}' fmt -w $_.FullName; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } }

[unix]
fmt:
    find src host/src host/record tools/fonts -name '*.lin' ! -name 'embedded.lin' -exec {{lin}} fmt -w {} \;

[windows]
package: verify
    @Compress-Archive -LiteralPath .lin/bin/scope.exe,.lin/bin/scope.elf,src/lcd/OFL.txt,docs/RUN.md -DestinationPath .lin/scope-windows-x64.zip -Force

[unix]
package: verify
    tar -czf .lin/scope-$(uname -s)-$(uname -m).tar.gz -C src/lcd OFL.txt -C ../../docs RUN.md -C ../.lin/bin scope scope.elf
