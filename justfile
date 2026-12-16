set windows-shell := ["powershell.exe", "-NoLogo", "-NoProfile", "-Command"]

version := "0.9.1"
sha256 := "e62bd59a96cde9aaa7a469a3bb1afb86855f52cfdd847bc52de5e1889af4e61f"
local_lin := "./.lin/bin/lin.exe"
lin := if path_exists(local_lin) == "true" { local_lin } else { "lin" }
app := "./.lin/bin/TypeQuest.exe"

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


check:
    {{lin}} check --deny-warnings
    {{lin}} check --deny-warnings tools/pack.lin

test *args:
    {{lin}} test {{args}}

build:
    {{lin}} build -o {{app}}

run *args: build
    {{app}} {{args}}

fmt:
    @Get-ChildItem -LiteralPath src,tools -Recurse -File -Filter '*.lin' | Where-Object { $_.Name -ne 'embedded.lin' } | ForEach-Object { & '{{lin}}' fmt -w $_.FullName; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } }

smoke: build
    {{app}} --smoke

preview: build
    {{app}} --preview .lin/tmp

soak frames="54000": build
    {{app}} --soak {{frames}}

verify: check test smoke

package: verify
    powershell.exe -NoProfile -File tools/package.ps1 -Lin "{{lin}}"
