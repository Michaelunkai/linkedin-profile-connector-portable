[CmdletBinding()]
param()

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$script = Join-Path $PSScriptRoot 'Connect-LinkedInPortable.ps1'
$tokens = $null
$errors = $null
[System.Management.Automation.Language.Parser]::ParseFile($script, [ref]$tokens, [ref]$errors) | Out-Null
if ($errors.Count -gt 0) {
    $errors | ForEach-Object { Write-Error $_.ToString() }
    exit 1
}

$message = ''
try {
    & $script -DryRun -ChromiumExecutablePaths 'C:\blocked\chrome.exe' 2>&1 | Out-String | ForEach-Object { $message += $_ }
    throw 'C-drive rejection test unexpectedly succeeded.'
} catch {
    $message += $_.Exception.Message
}
if ($message -notmatch 'C drive') {
    throw 'C-drive rejection test did not report the policy violation.'
}

Write-Host 'PASS: parse ok; C-drive path rejection ok'
