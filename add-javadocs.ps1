# Usage:
# 1. Save as add-javadocs.ps1 in project root (where src/ is).
# 2. Run: .\add-javadocs.ps1
# 3. Review backups in .backup_javadocs and modified files in-place.

# Script: add-javadocs.ps1
Param(
    [string]$SrcRoot = "src/main/java",
    [switch]$DryRun
)

function Backup-Files {
    param($files, $backupDir)
    if (-not (Test-Path $backupDir)) {
        New-Item -ItemType Directory -Path $backupDir | Out-Null
    }
    foreach ($f in $files) {
        $rel = $f.FullName.Substring((Get-Item -Path $SrcRoot).FullName.Length).TrimStart('\','/')
        $dest = Join-Path $backupDir $rel
        $destDir = Split-Path $dest -Parent
        if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir | Out-Null }
        Copy-Item -Path $f.FullName -Destination $dest -Force
    }
}

Write-Host "Scanning Java files under $SrcRoot ..." -ForegroundColor Cyan
if (-not (Test-Path $SrcRoot)) {
    Write-Error "Source root not found: $SrcRoot"
    exit 1
}

$files = Get-ChildItem -Path $SrcRoot -Recurse -Filter *.java | Where-Object { -not $_.PSIsContainer }
if ($files.Count -eq 0) {
    Write-Host "No Java files found under $SrcRoot" -ForegroundColor Yellow
    exit 0
}

$backupDir = ".backup_javadocs"
Write-Host "Backing up $($files.Count) files to $backupDir ..." -ForegroundColor Green
Backup-Files -files $files -backupDir $backupDir

$changed = @()

foreach ($file in $files) {
    $text = Get-Content -Raw -Encoding UTF8 $file.FullName

    # Normalize line endings to `\n` for regex operations (but will write using default)
    $origText = $text
    $text = $text -replace "`r`n", "`n"

    $modified = $false

    # --- CLASS-LEVEL Javadoc ---
    # Find first occurrence of class|interface|enum|record declaration not already preceded by /** */
    # A simplistic approach: find the index of first pattern for class declaration.
    $classRegex = '(^|\n)(\s*)(public\s+|protected\s+|private\s+|)\s*(final\s+|abstract\s+|static\s+|)\s*(class|interface|enum|record)\s+([A-Za-z0-9_]+)\b'
    $classMatch = [regex]::Match($text, $classRegex, [System.Text.RegularExpressions.RegexOptions]::Multiline)
    if ($classMatch.Success) {
        $start = $classMatch.Index
        # get substring up to match to check for Javadoc immediately before
        $before = $text.Substring(0, $start)
        # trim trailing whitespace
        $beforeTrim = $before.TrimEnd()
        # find last few chars to see if ends with */ (i.e., already Javadoc)
        $hasJavadoc = $false
        if ($beforeTrim.Length -ge 2) {
            $lastTwo = $beforeTrim.Substring([Math]::Max(0, $beforeTrim.Length - 2))
            if ($lastTwo -eq '*/') { $hasJavadoc = $true }
        }
        if (-not $hasJavadoc) {
            $className = $classMatch.Groups[6].Value
            $indent = $classMatch.Groups[2].Value
            $classComment = @"
${indent}/**
${indent} * ${className}
${indent} *
${indent} * <p>Class-level documentation (added automatically).
${indent} * Responsibilities:
${indent} * - Describe purpose of the class here.
${indent} *</p>
${indent} */
"@
            # Insert comment right before the class declaration
            $text = $text.Substring(0, $start) + $classComment + $text.Substring($start)
            $modified = $true
        }
    }

    # --- METHOD-LEVEL Javadoc ---
    # We'll look for method/constructor signatures:
    # - lines with visibility (public|protected|private) and '(' that are not preceded by '/**'
    # We must avoid annotation lines and interface method declarations ending with ';'
    $lines = $text -split "`n"
    $outLines = New-Object System.Collections.Generic.List[string]
    $i = 0
    while ($i -lt $lines.Length) {
        $line = $lines[$i]
        $trim = $line.TrimStart()
        $nextIsMethod = $false

        # Skip annotation-only lines (e.g., @Override) and keep them before comment insertion
        if ($trim.StartsWith('@')) {
            $outLines.Add($line)
            $i++
            continue
        }

        # simple detection for method/constructor declaration:
        # match visibility and '(' on same logical line, and not an interface method or abstract without body
        if ($trim -match '^(public|protected|private)\s+.*\(') {
            # skip if previous non-empty line ends with '/**' or '*' (already javadoc)
            $prevIndex = $outLines.Count - 1
            $alreadyDoc = $false
            while ($prevIndex -ge 0) {
                $prevLine = $outLines[$prevIndex].TrimEnd()
                if ($prevLine -eq '') { $prevIndex--; continue }
                if ($prevLine.EndsWith('*/') -or $prevLine.StartsWith('/**')) { $alreadyDoc = $true }
                break
            }

            # also skip interface methods that end with ';' (no body) - but they might still not have javadoc; we'll add javadoc only if there is a body or next non-empty char is '{'
            $hasBody = $false
            $lookAheadIdx = $i
            $signature = $line
            # gather potential multi-line method signature
            while ($signature -notmatch '\)\s*[{;]$' -and $lookAheadIdx + 1 -lt $lines.Length) {
                $lookAheadIdx++
                $signature += "`n" + $lines[$lookAheadIdx]
            }
            # check end char
            if ($signature -match '\)\s*{') { $hasBody = $true }
            if ($signature -match '\)\s*;$') { $hasBody = $false }

            if (-not $alreadyDoc -and $hasBody) {
                # Determine method name (best-effort)
                $sig = $signature -replace '\n',' '
                # remove generics to simplify
                $sigNoGen = [regex]::Replace($sig, '<.*?>', '')
                # find name by searching for word before '('
                $m = [regex]::Match($sigNoGen, '([A-Za-z0-9_]+)\s*\(')
                $methodName = if ($m.Success) { $m.Groups[1].Value } else { 'method' }

                # indentation same as line leading whitespace
                $indent = ($line -replace '([^\s].*)','')  # leading whitespace
                if ($indent -eq '') { $indent = '' }

                $methodComment = @"
${indent}/**
${indent} * ${methodName} - method (auto Javadoc).
${indent} *
${indent} * <p>Brief description of what this method does.</p>
${indent} *
${indent} * @return Mono/void/appropriate type (documented automatically)</p>
${indent} */
"@

                $outLines.Add($methodComment.TrimEnd())
                $modified = $true
            }
        }

        # add the original line
        $outLines.Add($line)
        $i++
    }

    $newText = ($outLines -join "`n")

    # If modified, write back (use original CRLF style auto-conversion by Set-Content)
    if ($modified) {
        if ($DryRun) {
            Write-Host "DRYRUN: would modify $($file.FullName)"
            $changed += $file.FullName
        } else {
            Set-Content -Path $file.FullName -Value $newText -Encoding UTF8
            Write-Host "Modified: $($file.FullName)" -ForegroundColor Green
            $changed += $file.FullName
        }
    } else {
        Write-Host "No Javadoc changes needed: $($file.FullName)" -ForegroundColor DarkGray
    }
}

Write-Host "Done. Files changed: $($changed.Count)" -ForegroundColor Cyan
if ($changed.Count -gt 0) {
    $changed | ForEach-Object { Write-Host " - $_" }
    Write-Host ""
    Write-Host "Backups are in .backup_javadocs (relative to project root). Review and commit changes as needed." -ForegroundColor Yellow
} else {
    Write-Host "No files modified." -ForegroundColor Yellow
}
