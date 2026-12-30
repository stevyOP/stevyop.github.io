<#
.SYNOPSIS
    Safely syncs ONLY Obsidian's Public/ folder into Quartz content/, validates privacy
    and secrets, builds Quartz locally, and optionally commits and pushes to GitHub.

.DESCRIPTION
    Workflow:
      1. Mirrors "%USERPROFILE%\Documents\Obsidian\Stevy Garden\Public" -> "<QuartzRepo>\content"
         (never touches or copies Private/ or .obsidian/).
      2. Validates that destination content/ exists, has index.md, and contains no Private paths.
      3. Runs a local Quartz 5 build (`npx quartz build`).
      4. Scans synced content and generated output for accidental secrets or private paths.
      5. Commits and pushes to GitHub ONLY when -Push is specified (with confirmation unless -Force).

.EXAMPLE
    .\publish.ps1
    Syncs Public/ notes, validates, and builds locally without pushing.

.EXAMPLE
    .\publish.ps1 -Push -CommitMessage "Update thoughts and journal"
    Syncs Public/ notes, validates, builds locally, then commits and pushes to GitHub.
#>

[CmdletBinding()]
param(
    [string]$VaultPublicPath = (Join-Path $env:USERPROFILE "Documents\Obsidian\Stevy Garden\Public"),
    [string]$QuartzRepoPath  = $PSScriptRoot,
    [string]$CommitMessage   = ("Publish garden updates ({0})" -f (Get-Date -Format "yyyy-MM-dd HH:mm")),
    [switch]$Push,
    [switch]$Force
)

$ErrorActionPreference = "Stop"

function Write-Step($Message) {
    Write-Host "`n==> $Message" -ForegroundColor Cyan
}

function Write-Ok($Message) {
    Write-Host "    [OK] $Message" -ForegroundColor Green
}

function Write-Fail($Message) {
    Write-Host "    [ERROR] $Message" -ForegroundColor Red
}

try {
    # 1. Pre-flight safety checks
    Write-Step "1/5 Validating source and destination paths"

    if (-not (Test-Path -LiteralPath $VaultPublicPath -PathType Container)) {
        throw "Obsidian Public folder not found: $VaultPublicPath"
    }

    $resolvedSource = (Resolve-Path -LiteralPath $VaultPublicPath).Path
    if ((Split-Path -Leaf $resolvedSource) -ine "Public") {
        throw "Safety check failed: Source folder must be named 'Public'. Got: $resolvedSource"
    }

    if (-not (Test-Path -LiteralPath $QuartzRepoPath -PathType Container)) {
        throw "Quartz repository folder not found: $QuartzRepoPath"
    }

    $quartzContentPath = Join-Path $QuartzRepoPath "content"
    $quartzPublicPath  = Join-Path $QuartzRepoPath "public"

    if (-not (Test-Path -LiteralPath (Join-Path $QuartzRepoPath "package.json"))) {
        throw "Quartz package.json not found in $QuartzRepoPath"
    }

    if (-not (Test-Path -LiteralPath $quartzContentPath)) {
        New-Item -ItemType Directory -Path $quartzContentPath -Force | Out-Null
    }

    Write-Ok "Source (Public only): $resolvedSource"
    Write-Ok "Destination:          $quartzContentPath"

    # 2. Mirror Public/ -> content/ (excluding .obsidian, Private, .git)
    Write-Step "2/5 Copying Public notes into Quartz content/"

    $robocopyArgs = @(
        $resolvedSource,
        $quartzContentPath,
        "/MIR",
        "/R:2",
        "/W:2",
        "/NFL",
        "/NDL",
        "/NJH",
        "/NJS",
        "/XD", ".obsidian", "Private", "private", ".git", ".trash",
        "/XF", ".DS_Store", "Thumbs.db", "*.tmp"
    )

    & robocopy @robocopyArgs | Out-Null
    $rc = $LASTEXITCODE
    # Robocopy exit codes 0-7 indicate success; >= 8 indicates failure
    if ($rc -ge 8) {
        throw "Robocopy failed with exit code $rc"
    }
    Write-Ok "Synced Public/ -> content/ (robocopy exit code: $rc)"

    # 3. Destination validation & privacy checks
    Write-Step "3/5 Validating destination content and privacy boundaries"

    if (-not (Test-Path -LiteralPath (Join-Path $quartzContentPath "index.md"))) {
        throw "Validation failed: content/index.md is missing."
    }

    $privateMatches = Get-ChildItem -LiteralPath $quartzContentPath -Recurse -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(?i)private$' -or $_.FullName -match '(?i)\\private(\\|$)' }

    if ($privateMatches) {
        throw "PRIVACY VIOLATION: Found 'Private' item inside Quartz content/: $($privateMatches[0].FullName)"
    }

    $mdCount = (Get-ChildItem -LiteralPath $quartzContentPath -Recurse -Filter "*.md" -File).Count
    Write-Ok "Found $mdCount Markdown note(s) in content/ with no Private paths."

    # Scan synced content for common secret patterns before building/committing
    $secretPatterns = @(
        'ghp_[A-Za-z0-9]{20,}',
        'gho_[A-Za-z0-9]{20,}',
        'github_pat_[A-Za-z0-9_]{20,}',
        'sk-[A-Za-z0-9]{20,}',
        'AKIA[0-9A-Z]{16}',
        '-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----',
        'PRIVATE_NOTE_SENTINEL_DO_NOT_PUBLISH'
    )
    $combinedPattern = ($secretPatterns -join '|')
    $textFiles = Get-ChildItem -LiteralPath $quartzContentPath -Recurse -File -Include *.md,*.txt,*.json,*.yaml,*.yml
    foreach ($file in $textFiles) {
        $match = Select-String -LiteralPath $file.FullName -Pattern $combinedPattern -Quiet
        if ($match) {
            throw "SECURITY CHECK FAILED: Potential secret or private sentinel detected in $($file.FullName)"
        }
    }
    Write-Ok "Secret and privacy scan passed."

    # 4. Local Quartz build
    Write-Step "4/5 Building Quartz 5 site locally"
    Push-Location $QuartzRepoPath
    try {
        & npx quartz build
        if ($LASTEXITCODE -ne 0) {
            throw "Quartz build failed with exit code $LASTEXITCODE"
        }

        if (-not (Test-Path -LiteralPath (Join-Path $quartzPublicPath "index.html"))) {
            throw "Build validation failed: public/index.html was not generated."
        }

        $publicPrivateMatches = Get-ChildItem -LiteralPath $quartzPublicPath -Recurse -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match '^(?i)private$' -or $_.FullName -match '(?i)\\private(\\|$)' }

        if ($publicPrivateMatches) {
            throw "PRIVACY VIOLATION: Found 'Private' item in generated public/ output: $($publicPrivateMatches[0].FullName)"
        }

        Write-Ok "Quartz build succeeded and generated public/index.html cleanly."
    } finally {
        Pop-Location
    }

    # 5. Optional Git commit & push
    Write-Step "5/5 Git status & publishing"
    Push-Location $QuartzRepoPath
    try {
        $status = git status --porcelain
        if (-not $status) {
            Write-Ok "No Git changes to commit. Everything is already up to date."
            exit 0
        }

        Write-Host "Pending Git changes:" -ForegroundColor Yellow
        git status --short

        if (-not $Push) {
            Write-Host "`nLocal sync and build succeeded. Re-run with -Push to commit and deploy to GitHub Pages." -ForegroundColor Yellow
            exit 0
        }

        if (-not $Force) {
            $confirm = Read-Host "`nCommit and push these changes to GitHub (public repository)? Type 'yes' to continue"
            if ($confirm -ne "yes") {
                Write-Host "Publish cancelled before commit/push." -ForegroundColor Yellow
                exit 0
            }
        }

        git add -A
        git commit -m $CommitMessage
        if ($LASTEXITCODE -ne 0) {
            throw "git commit failed."
        }

        git push
        if ($LASTEXITCODE -ne 0) {
            throw "git push failed."
        }

        Write-Ok "Changes committed and pushed! GitHub Actions will deploy https://stevyop.github.io shortly."
    } finally {
        Pop-Location
    }
}
catch {
    Write-Fail $_.Exception.Message
    exit 1
}
