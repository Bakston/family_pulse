$outFile = "project_dump.txt"
$sb = [System.Text.StringBuilder]::new()

[void]$sb.AppendLine("# FAMILY_PULSE COMPACT DUMP")
[void]$sb.AppendLine("Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("## TREE (lib/)")

$files = Get-ChildItem -Path "lib" -Recurse -File -Filter "*.dart" |
    Where-Object { $_.Name -notmatch '\.(g|freezed|mocks)\.dart$' } |
    Sort-Object FullName

foreach ($f in $files) {
    $rel = $f.FullName.Substring((Get-Location).Path.Length + 1) -replace '\\', '/'
    [void]$sb.AppendLine("- $rel")
}

[void]$sb.AppendLine("")
[void]$sb.AppendLine("## SIGNATURES")

foreach ($f in $files) {
    $rel = $f.FullName.Substring((Get-Location).Path.Length + 1) -replace '\\', '/'
    $lines = Get-Content -Path $f.FullName -Encoding UTF8
    $matched = @()

    foreach ($line in $lines) {
        $trim = $line.Trim()
        if ($trim -match '^(class|abstract class|mixin|enum|extension type|extension)\b') {
            $matched += "  " + ($trim -replace '\s*\{.*$', '')
        }
        elseif ($trim -match '^(static\s+)?(Future|Stream|void|bool|int|double|String|Widget|State|PreferredSizeWidget|[A-Z][A-Za-z0-9_<>\?]*)\??\s+[a-zA-Z_][A-Za-z0-9_]*\s*(\<[^>]*\>)?\s*\(') {
            if ($trim -notmatch '^(if|for|while|switch|catch)\b') {
                $sig = ($trim -replace '\s*(\{|=>).*$', '')
                if ($sig.Length -le 120) {
                    $matched += "    " + $sig
                }
            }
        }
    }

    if ($matched.Count -gt 0) {
        [void]$sb.AppendLine("### $rel")
        foreach ($m in ($matched | Select-Object -Unique)) {
            [void]$sb.AppendLine($m)
        }
        [void]$sb.AppendLine("")
    }
}

[System.IO.File]::WriteAllText((Join-Path (Get-Location) $outFile), $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
Set-Clipboard -Value $sb.ToString()
Write-Host "Saved to $outFile ($($files.Count) files) and copied to clipboard."