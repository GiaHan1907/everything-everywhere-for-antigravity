param(
    [string]$TargetPluginsDir = "$env:USERPROFILE\.gemini\config\plugins",
    [string]$TargetSkillsDir = "$env:USERPROFILE\.agents\skills",
    [string]$TargetAgentRulesPath = "$env:USERPROFILE\.codex\AGENTS.md",
    [switch]$ForceCodex,
    [switch]$SkipCodexAgentRules
)

$ErrorActionPreference = 'Stop'
$AntigravityInstaller = Join-Path $PSScriptRoot 'install-to-antigravity.ps1'
$CodexInstaller = Join-Path $PSScriptRoot 'install-to-codex.ps1'

if (!(Test-Path -LiteralPath $AntigravityInstaller)) {
    throw "Antigravity installer not found: $AntigravityInstaller"
}
if (!(Test-Path -LiteralPath $CodexInstaller)) {
    throw "Codex installer not found: $CodexInstaller"
}

Write-Host 'Installing Antigravity plugins...'
& $AntigravityInstaller -TargetPluginsDir $TargetPluginsDir

Write-Host ''
Write-Host 'Installing Codex skills...'
$codexArguments = @{
    TargetSkillsDir = $TargetSkillsDir
    TargetAgentRulesPath = $TargetAgentRulesPath
}
if ($ForceCodex) {
    $codexArguments.Force = $true
}
if ($SkipCodexAgentRules) {
    $codexArguments.SkipAgentRules = $true
}
& $CodexInstaller @codexArguments

Write-Host ''
Write-Host 'Antigravity and Codex installation steps completed.'
