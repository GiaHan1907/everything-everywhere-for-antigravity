param(
    [string]$TargetSkillsDir = "$env:USERPROFILE\.agents\skills",
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$PluginsSource = Join-Path $RepoRoot 'plugins'

if (!(Test-Path -LiteralPath $PluginsSource)) {
    throw "Plugin source folder not found: $PluginsSource"
}

function ConvertTo-CodexSkillName([string]$Name) {
    $normalized = [regex]::Replace($Name.ToLowerInvariant(), '[^a-z0-9]+', '-').Trim('-')
    if ([string]::IsNullOrWhiteSpace($normalized)) {
        throw "Cannot convert skill name to a Codex-compatible value: $Name"
    }
    if ($normalized.Length -gt 64) {
        $normalized = $normalized.Substring(0, 64).Trim('-')
    }
    return $normalized
}

$manifestFiles = @(Get-ChildItem -LiteralPath $PluginsSource -Recurse -File -Filter 'SKILL.md')
$skills = foreach ($manifest in $manifestFiles) {
    $text = Get-Content -LiteralPath $manifest.FullName -Raw -Encoding UTF8
    $frontMatter = [regex]::Match($text, '(?s)\A---\r?\n(.*?)\r?\n---')
    if (!$frontMatter.Success) {
        throw "SKILL.md has no YAML front matter: $($manifest.FullName)"
    }

    $nameMatch = [regex]::Match($frontMatter.Groups[1].Value, '(?m)^name:\s*(.*?)\s*$')
    if (!$nameMatch.Success) {
        throw "SKILL.md has no name field: $($manifest.FullName)"
    }

    $originalName = $nameMatch.Groups[1].Value.Trim().Trim('"').Trim("'")
    $baseName = ConvertTo-CodexSkillName $originalName
    $relativePath = $manifest.FullName.Substring($PluginsSource.Length).TrimStart('\', '/')
    $pluginName = ($relativePath -split '[\\/]')[0]

    [pscustomobject]@{
        Manifest = $manifest
        Text = $text
        FrontMatter = $frontMatter
        OriginalName = $originalName
        BaseName = $baseName
        PluginName = $pluginName
        SourceDir = $manifest.DirectoryName
    }
}

if ($skills.Count -eq 0) {
    throw "No SKILL.md files were found under $PluginsSource"
}

$nameGroups = $skills | Group-Object BaseName
foreach ($group in $nameGroups) {
    foreach ($skill in $group.Group) {
        $targetName = $skill.BaseName
        if ($group.Count -gt 1) {
            $prefix = ConvertTo-CodexSkillName $skill.PluginName
            $maxBaseLength = 64 - $prefix.Length - 1
            if ($targetName.Length -gt $maxBaseLength) {
                $targetName = $targetName.Substring(0, $maxBaseLength).Trim('-')
            }
            $targetName = "$prefix-$targetName"
        }
        $skill | Add-Member -MemberType NoteProperty -Name CodexName -Value $targetName -Force
    }
}

$remainingCollisions = $skills | Group-Object CodexName | Where-Object Count -gt 1
foreach ($group in $remainingCollisions) {
    $index = 0
    foreach ($skill in $group.Group) {
        $index++
        $suffix = "-$index"
        $prefixLength = 64 - $suffix.Length
        $skill.CodexName = $skill.CodexName.Substring(0, [Math]::Min($prefixLength, $skill.CodexName.Length)).Trim('-') + $suffix
    }
}

New-Item -ItemType Directory -Path $TargetSkillsDir -Force | Out-Null
$installed = 0
$skipped = 0

foreach ($skill in $skills) {
    $targetDir = Join-Path $TargetSkillsDir $skill.CodexName
    if ((Test-Path -LiteralPath $targetDir) -and !$Force) {
        Write-Host "SKIP existing Codex skill: $($skill.CodexName)"
        $skipped++
        continue
    }

    New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    Get-ChildItem -LiteralPath $skill.SourceDir -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $targetDir -Recurse -Force
    }

    $targetManifest = Join-Path $targetDir 'SKILL.md'
    $headerLength = $skill.FrontMatter.Index + $skill.FrontMatter.Length
    $header = $skill.Text.Substring(0, $headerLength)
    $body = $skill.Text.Substring($headerLength)
    $convertedHeader = [regex]::Replace($header, '(?m)^name:\s*.*$', "name: $($skill.CodexName)")
    $convertedText = $convertedHeader + $body
    [System.IO.File]::WriteAllText($targetManifest, $convertedText, [System.Text.UTF8Encoding]::new($false))
    $installed++
}

Write-Host "Codex skills found: $($skills.Count)"
Write-Host "Installed: $installed; skipped existing: $skipped"
Write-Host "Destination: $TargetSkillsDir"
Write-Host 'Start a new Codex session to discover the installed skills.'
