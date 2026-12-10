[CmdletBinding()]
param([string]$DataRoot)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
if (!$DataRoot) {
    $appName = if ($env:NVIM_APPNAME) { $env:NVIM_APPNAME } else { 'nvim' }
    $dataBase = if ($env:XDG_DATA_HOME) { $env:XDG_DATA_HOME } else { $env:LOCALAPPDATA }
    $DataRoot = Join-Path $dataBase "$appName-data"
}
$DataRoot = [IO.Path]::GetFullPath($DataRoot)
$pluginRoot = Join-Path $DataRoot 'lazy-pinned'
$toolRoot = Join-Path $DataRoot 'pinned-tools'
$stage = Join-Path $DataRoot ('dependency-stage-' + [guid]::NewGuid().ToString('N'))
$pluginPins = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'plugin-pins.json') -Raw | ConvertFrom-Json
$toolManifest = Join-Path $PSScriptRoot 'tools'
$toolPins = Get-Content -LiteralPath (Join-Path $toolManifest 'releases.json') -Raw | ConvertFrom-Json
$null = New-Item -ItemType Directory -Path $pluginRoot,$toolRoot,$stage -Force

function Publish-Directory([string]$Source, [string]$Destination) {
    $backup = $null
    if (Test-Path -LiteralPath $Destination) {
        $backup = $Destination + '.previous-' + [guid]::NewGuid().ToString('N')
        [IO.Directory]::Move($Destination, $backup)
    }
    try {
        [IO.Directory]::Move($Source, $Destination)
    } catch {
        if ($backup) { [IO.Directory]::Move($backup, $Destination) }
        throw
    }
    if ($backup) { Write-Output "Previous version saved in $backup" }
}

try {
    $pluginUpdates = [ordered]@{}
    foreach ($entry in $pluginPins.PSObject.Properties) {
        $pin = $entry.Value
        $destination = Join-Path $pluginRoot $entry.Name
        if (Test-Path -LiteralPath (Join-Path $destination '.git')) {
            $head = & git -C $destination rev-parse HEAD
            if ($LASTEXITCODE -eq 0 -and $head -eq $pin.commit) {
                $changes = & git -C $destination status --porcelain
                if ($LASTEXITCODE -ne 0 -or $changes) {
                    throw "Review local changes in $destination before reinstalling"
                }
                continue
            }
        }
        $clone = Join-Path $stage $entry.Name
        $remote = "https://github.com/$($pin.repo).git"
        if ($pin.tag) {
            & git -c advice.detachedHead=false clone --quiet --depth 1 --branch $pin.tag $remote $clone
            if ($LASTEXITCODE -ne 0) { throw "Git clone failed for $($pin.repo)" }
        } else {
            & git init --quiet $clone
            if ($LASTEXITCODE -ne 0) { throw "Git init failed for $($pin.repo)" }
            & git -C $clone remote add origin $remote
            if ($LASTEXITCODE -ne 0) { throw "Git remote setup failed for $($pin.repo)" }
            & git -C $clone fetch --quiet --depth 1 origin $pin.commit
            if ($LASTEXITCODE -ne 0) { throw "Git fetch failed for $($pin.repo)" }
            & git -C $clone checkout --quiet --detach FETCH_HEAD
            if ($LASTEXITCODE -ne 0) { throw "Git checkout failed for $($pin.repo)" }
        }
        $head = & git -C $clone rev-parse HEAD
        if ($LASTEXITCODE -ne 0 -or $head -ne $pin.commit) { throw "Commit mismatch for $($pin.repo)" }
        $pluginUpdates[$destination] = $clone
    }

    foreach ($entry in $toolPins.PSObject.Properties) {
        $pin = $entry.Value
        $destination = Join-Path $toolRoot $pin.directory
        if (Test-Path -LiteralPath $destination) { continue }
        $tarArchive = $pin.url.EndsWith('.tar.gz')
        $extension = if ($tarArchive) { '.tar.gz' } else { '.zip' }
        $archive = Join-Path $stage ($entry.Name + $extension)
        Invoke-WebRequest -UseBasicParsing -Uri $pin.url -OutFile $archive
        if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $pin.sha256) {
            throw "SHA-256 mismatch for $($pin.url)"
        }
        $extract = Join-Path $stage $entry.Name
        if ($tarArchive) {
            $null = New-Item -ItemType Directory -Path $extract
            & tar.exe -xzf $archive -C $extract
            if ($LASTEXITCODE -ne 0) { throw "Archive extraction failed for $($pin.url)" }
        } else {
            Expand-Archive -LiteralPath $archive -DestinationPath $extract
        }
        if ($entry.Name -eq 'node') { $extract = Join-Path $extract $pin.directory }
        Publish-Directory $extract $destination
    }

    $npmProject = Join-Path $stage 'node-lsp'
    $null = New-Item -ItemType Directory -Path $npmProject
    Copy-Item -LiteralPath (Join-Path $toolManifest 'package.json'),(Join-Path $toolManifest 'package-lock.json') -Destination $npmProject
    $runtime = Join-Path $toolRoot $toolPins.node.directory
    $node = Join-Path $runtime 'node.exe'
    $npmCli = Join-Path $runtime 'node_modules\npm\bin\npm-cli.js'
    & $node $npmCli --prefix $npmProject --cache (Join-Path $stage 'npm-cache') ci --ignore-scripts --no-audit --no-fund
    if ($LASTEXITCODE -ne 0) { throw 'npm ci failed' }

    Publish-Directory $npmProject (Join-Path $toolRoot 'node-lsp')
    foreach ($destination in $pluginUpdates.Keys) {
        Publish-Directory $pluginUpdates[$destination] $destination
    }
    Write-Output "Pinned dependencies installed in $DataRoot"
} finally {
    $resolvedStage = (Resolve-Path -LiteralPath $stage).Path
    if ([IO.Path]::GetDirectoryName($resolvedStage) -eq $DataRoot.TrimEnd('\') -and
        [IO.Path]::GetFileName($resolvedStage) -match '^dependency-stage-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $resolvedStage -Recurse -Force
    }
}
