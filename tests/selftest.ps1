Describe 'clipd v0.6.0 Module Tests' {
    BeforeAll {
        # Import module
        Import-Module "$PSScriptRoot\module\clipd.psm1" -Force
        
        # Store original location and save location stack
        $script:originalLocation = (Get-Location).Path
        $script:locationStack = @()
        
        # Create test directory structure with unique name
        $script:testDir = Join-Path $env:TEMP "clipd_test_$(Get-Random)"
        $script:subDir = Join-Path $testDir "subdir"
        New-Item -ItemType Directory -Path $testDir -Force | Out-Null
        New-Item -ItemType Directory -Path $subDir -Force | Out-Null

        # Create test files
        Set-Content -Path (Join-Path $testDir "file1.md") -Value "#This is a test file. ##There are many like it but this one's mine..`n**Some Stuff** - lorem ipsum `n - yadda yadda `n - blah blah `n`n ### Content Here."
        Set-Content -Path (Join-Path $testDir "file2.ps1") -Value "Write-Host 'This is a simple script'"
        Set-Content -Path (Join-Path $subDir "file3.txt") -Value "Subdirectory TEXT-File"
        Set-Content -Path (Join-Path $subDir "file4.ps1") -Value "Write-Host 'Subdir Script'"
        Set-Content -Path (Join-Path $testDir "spaces file.txt") -Value "File with spaces"
        Set-Content -Path (Join-Path $testDir "test.log") -Value "Log file content"
        
        # Store the working directory
        Push-Location $testDir
    }

    AfterEach {
        # Clean up any leftover location changes
        while ((Get-Location).Path -ne $script:testDir) {
            Pop-Location -ErrorAction SilentlyContinue
        }
    }

    AfterAll {
        # Restore to a known good location first
        Set-Location $env:TEMP
        
        # Clean up test directory
        Start-Sleep -Milliseconds 500  # Give a moment for file handles to close
        if (Test-Path $script:testDir) {
            Remove-Item -Path $script:testDir -Recurse -Force -ErrorAction SilentlyContinue
        }

        # Try to restore original location if it still exists
        if (Test-Path $script:originalLocation) {
            Set-Location $script:originalLocation
        }
    }

    Context 'Basic Functionality' {
        It 'Should set CLIPD_TEMPFILE environment variable' {
            clipd -Include *.txt
            $env:CLIPD_TEMPFILE | Should -Not -BeNullOrEmpty
            Test-Path $env:CLIPD_TEMPFILE | Should -BeTrue
        }

        It 'Should copy expected content to clipboard' {
            clipd -Include *.txt
            # Compare content line by line to avoid line ending issues
            $content = Get-Content $env:CLIPD_TEMPFILE
            $clipboard = Get-Clipboard
            $content.Count | Should -Be $clipboard.Count
            for ($i = 0; $i -lt $content.Count; $i++) {
                $content[$i].TrimEnd() | Should -BeExactly $clipboard[$i].TrimEnd()
            }
        }
    }

    Context 'Non-Recursive Behavior (Default)' {
        It 'Should only include files from current directory by default' {
            clipd -Include *.txt
            $content = Get-Content $env:CLIPD_TEMPFILE -Raw
            $content | Should -Match "Hello World"
            $content | Should -Not -Match "Subdirectory File"
        }

        It 'Should handle multiple file patterns in current directory' {
            clipd -Include *.txt,*.ps1
            $content = Get-Content $env:CLIPD_TEMPFILE -Raw
            $content | Should -Match "Hello World"
            $content | Should -Match "Test Script"
            $content | Should -Not -Match "Subdir Script"
        }
    }

    Context 'Recursive Behavior' {
        It 'Should include subdirectory files when -Recurse is used' {
            clipd -Include *.txt -Recurse
            $content = Get-Content $env:CLIPD_TEMPFILE -Raw
            $content | Should -Match "Hello World"
            $content | Should -Match "Subdirectory File"
        }
    }

    Context 'Path and Pattern Handling' {
        It 'Should handle wildcards in path' {
            clipd "$testDir/*.txt"
            $content = Get-Content $env:CLIPD_TEMPFILE -Raw
            $content | Should -Match "Hello World"
        }

        It 'Should handle spaces in filenames' {
            clipd -Include "*.txt"
            $content = Get-Content $env:CLIPD_TEMPFILE -Raw
            $content | Should -Match "File with spaces"
        }

        It 'Should handle absolute paths' {
            clipd -Path $testDir -Include *.txt
            $content = Get-Content $env:CLIPD_TEMPFILE -Raw
            $content | Should -Match "Hello World"
        }

        It 'Should show relative paths for files in search directory' {
            Push-Location $testDir
            clipd -Include *.txt
            $content = Get-Content $env:CLIPD_TEMPFILE -Raw
            $content | Should -Match '### file1.txt'
            $content | Should -Not -Match ([regex]::Escape($testDir))
            Pop-Location
        }

        It 'Should show only filenames for files outside search directory' {
            Push-Location $subDir
            clipd -Path $testDir -Include *.txt
            $content = Get-Content $env:CLIPD_TEMPFILE
            # Skip metadata lines
            $fileLines = $content | Select-Object -Skip 4
            $fileLines -join "`n" | Should -Match '### file1.txt'
            $fileLines -join "`n" | Should -Not -Match ([regex]::Escape($testDir))
            Pop-Location
        }
    }

    Context 'Filtering and Options' {
        It 'Should exclude files matching pattern' {
            clipd -Include *.txt,*.ps1 -Exclude *.ps1
            $content = Get-Content $env:CLIPD_TEMPFILE -Raw
            $content | Should -Not -Match "Test Script"
        }

        It 'Should trim whitespace when -Trim is used' {
            Set-Content -Path (Join-Path $testDir "whitespace.txt") -Value "   padded line   "
            Push-Location $testDir
            clipd -Include whitespace.txt -Trim
            $content = Get-Content $env:CLIPD_TEMPFILE
            # Find the content between the markdown code blocks
            $fileContent = $content | 
                Select-String -Pattern '^```$' -Context 0,1 | 
                Select-Object -First 1 |
                ForEach-Object { $_.Context.PostContext[0] }
            $fileContent | Should -BeExactly "padded line"
            Pop-Location
        }

        It 'Should handle multiple exclusion patterns' {
            Push-Location $testDir
            clipd -Include *.* -Exclude *.ps1,*.log
            $content = Get-Content $env:CLIPD_TEMPFILE
            # Skip metadata lines
            $fileContent = $content | Select-Object -Skip 4
            $fileContent -join "`n" | Should -Match "Hello World"
            $fileContent -join "`n" | Should -Not -Match "Test Script"
            $fileContent -join "`n" | Should -Not -Match "Log file content"
            Pop-Location
        }
    }

    Context 'Error Handling' {
        It 'Should handle invalid paths gracefully' {
            $ErrorActionPreference = 'Continue'
            $output = clipd -Path "NonExistentPath" -Include *.txt 2>&1
            $output.ToString() | Should -Match "not found|invalid"
        }

        It 'Should handle no matching files gracefully' {
            $WarningPreference = 'Continue'
            $output = clipd -Include *.xyz -WarningVariable warn -WarningAction Continue 2>&1
            $warn | Should -Match "No files found"
        }

        It 'Should not copy to clipboard when no files are found' {
            $prevClip = Get-Clipboard
            clipd -Include *.xyz
            $newClip = Get-Clipboard
            $newClip | Should -Be $prevClip
        }
    }
}