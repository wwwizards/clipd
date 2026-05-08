# clipd - Directory Content Clipboard Tool

A PowerShell module for aggregating and copying file contents with path information to the clipboard. Perfect for documenting code snippets, sharing multiple file contents, or creating markdown documentation.

## Features

- Copy contents of multiple files to clipboard with file paths
- Flexible file pattern matching and exclusions
- Markdown-formatted output with code blocks
- Optional recursive directory scanning
- Whitespace trimming option
- Path-aware relative or absolute path display
- Metadata headers with timestamp and command info

## Installation

1. Clone or download this repository
2. Import the module:

```powershell
# One-time import
Import-Module path\to\clipd\clipd.psm1

# Or add to your PowerShell profile for permanent installation
Add-Content $PROFILE @"
Import-Module path\to\clipd\clipd.psm1
"@
```

## Usage

### Basic Usage

```powershell
# Copy all PowerShell files from current directory
clipd -Include *.ps1

# Copy specific files recursively, excluding tests
clipd -Include *.ps1,*.json -Exclude *.Tests.ps1 -Recurse

# Copy files from a specific path with trimmed whitespace
clipd ./src -Include *.ts,*.js -Exclude node_modules/* -Trim
```

### Parameters

- `[path]` - Directory to process (default: current directory)
- `-Include, -i` - File patterns to include (default: *.*)
- `-Exclude, -e` - File patterns to exclude
- `-Recurse, -r` - Include files from subdirectories
- `-Trim, -t` - Trim whitespace from each line
- `-Verbose` - Show detailed progress
- `-Help, -?` - Show help message

### Examples

```powershell
# Copy all .txt files from current directory
clipd *.txt

# Copy multiple file types, excluding test files
clipd -i *.ps1,*.json -e *.Tests.ps1

# Process files recursively
clipd ./src -i *.cs -r

# Copy with trimmed whitespace
clipd -i *.txt -t

# Use with wildcards in path
clipd ./scripts/*/*.ps1

# Show verbose output
clipd -i *.ps1 -Verbose
```

### Output Format

The tool generates markdown-formatted output with:
- Timestamp and command metadata
- File paths as headers
- File contents in code blocks
- Relative paths when possible

Example output:
```markdown
Timestamp: 2025-11-02 15:30:42
Invocation: clipd -Include *.ps1
Parameters: Include=*.ps1

### src/utils/helper.ps1
```powershell
function Get-Something {
    # ...
}
```

### src/main.ps1
```powershell
# Main script content
```
```

## Notes

- File paths are displayed relative to the search directory when possible
- Recursive search is opt-in with the `-Recurse` flag
- The output is formatted for markdown compatibility
- Temporary files are stored in `$env:TEMP`
- The module automatically creates directories if they don't exist

## Version

Current version: 0.6.0

## License

MIT License