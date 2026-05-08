#------------------------------------------------------------------------------
# FUNCTION: ClipD
#------------------------------------------------------------------------------
# PURPOSE: Aggregate and copy contents of files in a directory to clipboard
# ABSTRACT: Reads files (recursively with -r flag), formats with relative paths and triple backticks,
#           writes to a temp file, and copies to Windows clipboard.
# VERSION: 0.6.0
# CREATED: 2025-11-02 BY: Joe Negron <Joe@LogicWizards.NYC>
# COMPANY: LOGIC Wizards
# LICENSE: MIT
# USAGE:    clipd [-h|?] [path] [options]
#------------------------------------------------------------------------------

<#
.SYNOPSIS
    Aggregate and copy contents of all files in a directory to clipboard.

.DESCRIPTION
    Reads files matching the given patterns (default: *.*) from the specified directory,
    excludes any matching -e patterns, optionally trims whitespace,
    and copies the combined content to the clipboard. Use -r or -Recurse flag
    to include files from subdirectories.

.PARAMETER Include
    File patterns to include (default: *.*)

.PARAMETER Exclude
    File patterns to exclude

.PARAMETER Trim
    Trim whitespace from each line

.PARAMETER Recurse
    Include files from subdirectories (default: false)

.PARAMETER ShowHelp
    Show this help message

.EXAMPLE
    # Copy all PowerShell files from current directory
    clipd -Include *.ps1

.EXAMPLE
    # Copy all .ps1 and .json files recursively, excluding test files
    clipd -Include *.ps1,*.json -Exclude *.Tests.ps1 -Recurse

.EXAMPLE
    # Copy specific file types and trim whitespace
    clipd -Path ./src -Include *.ts,*.js -Exclude node_modules/* -Trim -Recurse

.NOTES
    Author: Joe Negron <Joe@LogicWizards.NYC>
    Company: LOGIC Wizards
    License: MIT
#>

function clipd {
    [CmdletBinding()]
    param (
        [Parameter(Position = 0)]
        [string]$Path = $PWD.Path,
        [Parameter(Position = 1, ValueFromRemainingArguments = $true)]
        [Alias("i")]
        [string[]]$Include = @("*.*"),
        [switch]$Recurse,

        [Alias("e")]
        [string[]]$Exclude = @(),

        [Alias("t")]
        [switch]$Trim,

        [Alias("?", "h")]
        [switch]$ShowHelp
    )

    # Recurse is false by default unless explicitly set

    if ($ShowHelp) {
        @"
clipd - Aggregate and copy contents of files to clipboard.

USAGE:
    clipd [path] [-i|Include <patterns>] [-e|Exclude <patterns>] [-r|Recurse] [-t|Trim] [-Verbose]
    clipd -h | -?

DESCRIPTION:
    Reads files matching the given patterns from the specified directory,
    formats them with relative paths and markdown code blocks,
    and copies the combined content to the clipboard.
    Use -r flag to include files from subdirectories.

PARAMETERS:
    path             Directory to process (default: current directory)
    -i, -Include     File patterns to include (default: *.*)
    -e, -Exclude     File patterns to exclude
    -r, -Recurse     Include files from subdirectories
    -t, -Trim        Trim whitespace from each line
    -Verbose         Show verbose output (built-in)
    -h, -?           Show this help message

EXAMPLES:
    # Copy all PowerShell files from current directory
    clipd -Include *.ps1

    # Copy all .ps1 and .json files recursively, excluding test files
    clipd -i *.ps1,*.json -e *.Tests.ps1 -r

    # Process specific directory with multiple patterns
    clipd ./src -i *.ts,*.js -e node_modules/* -t -r

    # Copy configuration files and trim whitespace
    clipd ./config -i *.json,*.yaml -t
"@ | Write-Host
        return
    }

    # Handle path resolution and pattern separation
    $searchPath = $Path
    $searchPattern = $null

    # If path contains wildcards, split into path and pattern
    if ($Path -match '[*?]') {
        $searchPath = Split-Path -Path $Path -Parent
        $searchPattern = Split-Path -Path $Path -Leaf
        Write-Verbose "Split path pattern: Path='$searchPath' Pattern='$searchPattern'"
    }

    # Resolve the base search path
    try {
        if (Test-Path -Path $searchPath) {
            $searchPath = (Resolve-Path -Path $searchPath).Path
            Write-Verbose "Resolved search path: $searchPath"
        } else {
            Write-Error "Directory not found: $searchPath"
            return
        }
    } catch {
        Write-Error "Invalid path: $searchPath"
        return
    }

    # Initialize files collection
    $files = @()
    
    # If we have a pattern from the path, use that, otherwise use Include patterns
    if ($searchPattern) {
        Write-Verbose "Searching with path pattern: $searchPattern"
        $files = Get-ChildItem -Path $searchPath -Filter $searchPattern -File -Recurse:$Recurse -ErrorAction SilentlyContinue
    } else {
        Write-Verbose "Searching with include patterns: $($Include -join ', ')"
        foreach ($pattern in $Include) {
            $files += Get-ChildItem -Path $searchPath -Filter $pattern -File -Recurse:$Recurse -ErrorAction SilentlyContinue
        }
    }

    # Apply exclusion filters
    $files = $files | Where-Object {
        $excludeMatch = $false
        foreach ($pattern in $Exclude) {
            if ($_.FullName -like $pattern -or $_.Name -like $pattern) {
                $excludeMatch = $true
                break
            }
        }
        -not $excludeMatch
    }

    $tempFile = [System.IO.Path]::GetTempFileName()
    $env:CLIPD_TEMPFILE = $tempFile
    # Write a header with timestamp and the invoking command/arguments before any file content
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $invocation = if ($MyInvocation.Line) { $MyInvocation.Line } else { $MyInvocation.InvocationName }

    # Build a compact parameter summary
    $paramSummary = @()
    foreach ($kv in $PSBoundParameters.GetEnumerator()) {
        $val = $kv.Value
        if ($val -is [System.Array]) { $val = ($val -join ',') }
        $paramSummary += "$($kv.Key)=$val"
    }
    $paramString = if ($paramSummary) { $paramSummary -join '; ' } else { '' }

    Add-Content -Path $tempFile -Value "Timestamp: $timestamp"
    Add-Content -Path $tempFile -Value "Invocation: $invocation"
    if ($paramString) { Add-Content -Path $tempFile -Value "Parameters: $paramString" }
    Add-Content -Path $tempFile -Value ""
    foreach ($file in $files) {
        $relativePath = if ($file.FullName.StartsWith($searchPath, [System.StringComparison]::OrdinalIgnoreCase)) {
            $file.FullName.Substring($searchPath.Length).TrimStart('\','/')
        } else {
            $file.Name
        }
        Add-Content -Path $tempFile -Value ("`n### " + $relativePath)
        Add-Content -Path $tempFile -Value '```'
        $content = Get-Content -Path $file.FullName
        if ($Trim) {
            $content = $content | ForEach-Object { $_.Trim() }
        }
        Add-Content -Path $tempFile -Value $content
        Add-Content -Path $tempFile -Value '```'
    }

    # Copy content to clipboard only if we found files
    if ($files.Count -gt 0) {
        Get-Content -Path $tempFile | Set-Clipboard
        $pattern = if ($searchPattern) { $searchPattern } else { $($Include -join ', ') }
        Write-Host "✅ Found $($files.Count) file(s) matching '$pattern' in '$searchPath'"
        Write-Host "✅ Content copied to clipboard"
        Write-Verbose "Files processed:"
        $files | ForEach-Object { Write-Verbose "  - $($_.Name)" }
        Write-Verbose "Temporary file saved at: $tempFile"
    } else {
        $pattern = if ($searchPattern) { $searchPattern } else { $($Include -join ', ') }
        Write-Warning "No files found matching '$pattern' in '$searchPath'"
    }
}
