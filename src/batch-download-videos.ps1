# Download videos listed in a TSV (num / group / url / title) with yt-dlp.
# Any URL that yt-dlp supports can be used.
# Usage:
#   powershell -ExecutionPolicy Bypass -File .\src\batch-download-videos.ps1 `
#       -VideoList .\video-list.tsv -OutDir .\output-videos
# Optional: -Referer "https://example.com/"  (needed only for domain-restricted videos)
#           -From 1 -To 100  (download only a range of "num")
# Re-running is safe: finished videos are recorded in downloaded.txt and skipped.

param(
    [Parameter(Mandatory = $true)][string]$VideoList,
    [Parameter(Mandatory = $true)][string]$OutDir,
    [string]$Referer = "",
    [int]$From = 1,
    [int]$To = 9999,
    [int]$WaitSeconds = 3
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$refererArgs = @()
if ($Referer -ne "") { $refererArgs = @("--referer", $Referer) }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$archive = Join-Path $OutDir "downloaded.txt"
$failLog = Join-Path $OutDir "failed.txt"

$rows = @(Get-Content -LiteralPath $VideoList -Encoding UTF8 |
        Select-Object -Skip 1 |
        Where-Object { $_.Trim() -ne "" } |
        ForEach-Object {
            $c = $_ -split "`t"
            [pscustomobject]@{ Num = [int]$c[0]; Group = $c[1]; Url = $c[2]; Title = $c[3] }
        } |
        Where-Object { $_.Num -ge $From -and $_.Num -le $To })

$failed = @()
$n = 0
foreach ($r in $rows) {
    $n++
    $safe = (($r.Title -replace '[\\/:*?"<>|]', '-').Trim() -replace '\s+', '-')
    $folder = Join-Path $OutDir $r.Group
    $template = Join-Path $folder (('{0:D3}' -f $r.Num) + "-" + $safe + ".%(ext)s")
    Write-Host ("[{0}/{1}] Num {2} {3}" -f $n, $rows.Count, $r.Num, $r.Title)

    yt-dlp @refererArgs `
           --download-archive $archive `
           --no-overwrites --windows-filenames `
           --retries 10 --fragment-retries 10 `
           -o $template `
           $r.Url

    if ($LASTEXITCODE -ne 0) {
        $failed += ("{0}`t{1}`t{2}" -f $r.Num, $r.Url, $r.Title)
    }
    Start-Sleep -Seconds $WaitSeconds
}

if ($failed.Count -gt 0) {
    $failed | Set-Content -LiteralPath $failLog -Encoding UTF8
    Write-Host ("Failed: {0} item(s). See {1}. Re-run the script to retry." -f $failed.Count, $failLog) -ForegroundColor Yellow
} else {
    Write-Host "All done." -ForegroundColor Green
}
