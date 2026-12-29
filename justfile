set windows-shell := ["powershell.exe", "-NoLogo", "-NoProfile", "-Command"]

version := "0.22.0-beta.3"
sha256 := "001dce24ffa7cb64886fbee7dfdf9084e7f9d3410bae4b200ffffc84a0de9f35"
local_lin := "./.lin/sdk/" + version + "/bin/lin.exe"
lin := if path_exists(local_lin) == "true" { local_lin } else { "lin" }
app := "./.lin/bin/TypeQuest.exe"

default:
    @just --list

# 安装官方 Windows x64 工具链到本项目，不改系统 PATH
[windows]
setup:
    @$ErrorActionPreference = 'Stop'; \
    $pkg = 'lin-{{version}}-windows-x86_64'; \
    $zip = ".lin/tmp/$pkg.zip"; $sdk = ".lin/sdk/{{version}}"; \
    New-Item -ItemType Directory -Force -Path .lin/bin,.lin/tmp,$sdk | Out-Null; \
    $sha = [System.Security.Cryptography.SHA256]::Create(); \
    $digest = { [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $zip).Path))).Replace('-', '') }; \
    if (!(Test-Path -LiteralPath $zip) -or (& $digest) -ne '{{sha256}}') { \
        $url = "https://github.com/linlang-dev/lin/releases/download/{{version}}/$pkg.zip"; \
        curl.exe -fSL --retry 2 -o $zip $url; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } \
    }; \
    if ((& $digest) -ne '{{sha256}}') { throw 'Lin release SHA-256 mismatch' }; \
    $sha.Dispose(); tar.exe -xf $zip --strip-components=1 -C $sdk; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }; \
    & "$sdk/bin/lin.exe" version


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
    @Get-ChildItem -LiteralPath src,tools -Recurse -File -Filter '*.lin' | ForEach-Object { & '{{lin}}' fmt -w $_.FullName; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } }

smoke: build
    {{app}} --smoke

preview: build
    {{app}} --preview .lin/tmp

soak frames="54000": build
    {{app}} --soak {{frames}}

verify: check test smoke

package: verify
    powershell.exe -NoProfile -File tools/package.ps1 -Lin "{{lin}}"
