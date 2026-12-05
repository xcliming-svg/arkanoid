# Download the pinned official release directly; never copy from the reference project.
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)
$version = '2026.11.10'
$name = "fusion-pixel-font-10px-proportional-ttf-v$version.zip"
$dest = Join-Path (Get-Location).Path 'assets/ui/fonts'
$work = Join-Path (Join-Path (Get-Location).Path 'build') ("fusion_font_" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $work -Force | Out-Null
$release = Invoke-RestMethod -Uri "https://api.github.com/repos/TakWolf/fusion-pixel-font/releases/tags/$version" -Headers @{'User-Agent'='Arkanoid-font-setup';'Accept'='application/vnd.github+json'}
$asset = @($release.assets | Where-Object { $_.name -eq $name })
if ($asset.Count -ne 1) { throw "Official release asset not found: $name" }
$url = "https://github.com/TakWolf/fusion-pixel-font/releases/download/$version/$name"
if ($asset[0].browser_download_url -ne $url) { throw 'Unexpected release asset URL' }
if ($asset[0].digest -notmatch '^sha256:[a-fA-F0-9]{64}$') { throw 'Official SHA256 digest unavailable' }
$zip = Join-Path $work $name
Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip
$hash = (Get-FileHash -Path $zip -Algorithm SHA256).Hash.ToLowerInvariant()
if ("sha256:$hash" -ne $asset[0].digest.ToLowerInvariant()) { throw 'Release archive SHA256 mismatch' }
$extract = Join-Path $work 'extracted'
Expand-Archive -LiteralPath $zip -DestinationPath $extract
$ko = @(Get-ChildItem -LiteralPath $extract -Recurse -File -Filter 'fusion-pixel-10px-proportional-ko.ttf')
if ($ko.Count -ne 1) { throw 'Unexpected release archive layout' }
$root = $ko[0].Directory.FullName
$files = @('ko','latin','ja','zh_hans','zh_hant','zh_hk','zh_tw') | ForEach-Object { "fusion-pixel-10px-proportional-$_.ttf" }
$files += @('OFL.txt','LICENSES/ark-pixel/OFL.txt','LICENSES/boutique-bitmap-9x9/OFL.txt','LICENSES/galmuri/LICENSE.txt')
foreach ($relative in $files) {
    $inputFile = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $inputFile -PathType Leaf)) { throw "Missing release file: $relative" }
    if ((Get-Item -LiteralPath $inputFile).Length -le 0) { throw "Empty release file: $relative" }
}
foreach ($relative in $files) {
    $outputFile = Join-Path $dest $relative
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $outputFile) | Out-Null
    if (Test-Path -LiteralPath $outputFile) {
        if ((Get-FileHash -LiteralPath $outputFile).Hash -ne (Get-FileHash -LiteralPath (Join-Path $root $relative)).Hash) { throw "Existing file differs: $relative" }
    } else {
        Copy-Item -LiteralPath (Join-Path $root $relative) -Destination $outputFile
    }
    Get-FileHash -LiteralPath $outputFile -Algorithm SHA256
}
@("Release: $version","URL: $url","Archive SHA256: $hash","Source: upstream release (unmodified)","License: OFL.txt and LICENSES/") | Set-Content -Encoding ASCII (Join-Path $dest 'SOURCE.txt')
Write-Output "ARKANOID_FUSION_DOWNLOAD_OK $hash"
