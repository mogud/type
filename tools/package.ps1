param([string]$Lin = (just --evaluate lin))
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)

# Keep console diagnostics in the development build. Only decorate a new copy.
New-Item -ItemType Directory -Force -Path dist,.lin/tmp | Out-Null
& $Lin build tools/pack.lin -o .lin/bin/resource.exe
if ($LASTEXITCODE -ne 0) { throw "Resource tool build failed: $LASTEXITCODE" }
Copy-Item -LiteralPath .lin/bin/TypeQuest.exe -Destination dist/TypeQuest.exe -Force
& ./.lin/bin/resource.exe
if ($LASTEXITCODE -ne 0) { throw "Resource update failed: $LASTEXITCODE" }
$app = Get-Item -LiteralPath dist/TypeQuest.exe
$version = $app.VersionInfo.FileVersion
if (!$version -or $app.VersionInfo.ProductName -ne 'TypeQuest') { throw 'Invalid version resource' }
$log = Join-Path $PWD '.lin/tmp/packaged-smoke.log'
$probe = Start-Process -FilePath $app.FullName -ArgumentList '--smoke' -WindowStyle Hidden -RedirectStandardOutput $log -Wait -PassThru
Get-Content -LiteralPath $log
if ($probe.ExitCode -ne 0) { throw "Packaged application test failed: $($probe.ExitCode)" }

$archive = "dist/TypeQuest-$version-windows-x64.zip"
Compress-Archive -LiteralPath $app.FullName,docs/Play.txt,examples -DestinationPath $archive -Force
$sha = [Security.Cryptography.SHA256]::Create()
try {
    $hash = [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $archive).Path))).Replace('-', '').ToLowerInvariant()
} finally {
    $sha.Dispose()
}
[IO.File]::WriteAllText("$PWD/$archive.sha256", "$hash  $(Split-Path -Leaf $archive)`n", [Text.UTF8Encoding]::new($false))
Write-Output "$archive  SHA-256 $hash"
