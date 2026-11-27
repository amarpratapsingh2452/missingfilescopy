# Copy only MISSING files from any Android phone folder to any laptop folder via ADB.
# Does NOT delete or modify anything on the phone.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8   # so non-English file names display correctly
$ErrorActionPreference = "Stop"

$configDir  = Join-Path $env:APPDATA "ADBMissingCopy"
$configFile = Join-Path $configDir "config.json"
$logDir     = Join-Path $PSScriptRoot "adb_copy_logs"

# ---------- helpers ----------

function Load-Config {
    if (Test-Path -LiteralPath $configFile) {
        try { return Get-Content -LiteralPath $configFile -Raw | ConvertFrom-Json } catch {}
    }
    return [PSCustomObject]@{ adb = ""; lastPhone = "/sdcard"; lastLaptop = "" }
}

function Save-Config($cfg) {
    if (!(Test-Path -LiteralPath $configDir)) { New-Item -ItemType Directory -Path $configDir -Force | Out-Null }
    $cfg | ConvertTo-Json | Set-Content -LiteralPath $configFile -Encoding UTF8
}

function Quote-Android([string]$p) {
    # Safely wrap a path in single quotes for the phone's shell
    return "'" + $p.Replace("'", "'\''") + "'"
}

function Find-Adb($cfg) {
    if ($cfg.adb -and (Test-Path -LiteralPath $cfg.adb)) { return $cfg.adb }
    $cmd = Get-Command adb.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $guesses = @(
        (Join-Path $PSScriptRoot "adb.exe"),
        (Join-Path $PSScriptRoot "platform-tools\adb.exe"),
        "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe",
        "C:\platform-tools\adb.exe"
    )
    foreach ($g in $guesses) { if (Test-Path -LiteralPath $g) { return $g } }

    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title  = "Select adb.exe from Android platform-tools"
    $dlg.Filter = "adb.exe|adb.exe|All files|*.*"
    if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return $null }
    return $dlg.FileName
}

function Get-PhoneSubfolders($adb, $serial, [string]$path) {
    $out = & $adb -s $serial shell ("ls -p " + (Quote-Android $path)) 2>&1
    $dirs = @()
    foreach ($line in $out) {
        $t = "$line".Trim()
        if ($t.EndsWith("/")) { $dirs += $t.TrimEnd("/") }
    }
    return ($dirs | Sort-Object)
}

function Select-PhoneFolder($adb, $serial, [string]$startPath) {
    $form = New-Object System.Windows.Forms.Form
    $form.Text = "Select the folder on your PHONE"
    $form.Size = New-Object System.Drawing.Size(560, 520)
    $form.StartPosition = "CenterScreen"

    $pathBox = New-Object System.Windows.Forms.TextBox
    $pathBox.Location = New-Object System.Drawing.Point(10, 10)
    $pathBox.Size = New-Object System.Drawing.Size(430, 24)
    $pathBox.Text = $startPath

    $goBtn = New-Object System.Windows.Forms.Button
    $goBtn.Text = "Go"
    $goBtn.Location = New-Object System.Drawing.Point(450, 9)
    $goBtn.Size = New-Object System.Drawing.Size(80, 26)

    $upBtn = New-Object System.Windows.Forms.Button
    $upBtn.Text = "Up one level"
    $upBtn.Location = New-Object System.Drawing.Point(10, 42)
    $upBtn.Size = New-Object System.Drawing.Size(110, 26)

    $hint = New-Object System.Windows.Forms.Label
    $hint.Text = "Double-click a folder to open it."
    $hint.Location = New-Object System.Drawing.Point(130, 47)
    $hint.Size = New-Object System.Drawing.Size(300, 20)

    $list = New-Object System.Windows.Forms.ListBox
    $list.Location = New-Object System.Drawing.Point(10, 78)
    $list.Size = New-Object System.Drawing.Size(520, 340)
    $list.HorizontalScrollbar = $true

    $okBtn = New-Object System.Windows.Forms.Button
    $okBtn.Text = "Select THIS folder"
    $okBtn.Location = New-Object System.Drawing.Point(330, 430)
    $okBtn.Size = New-Object System.Drawing.Size(120, 30)

    $cancelBtn = New-Object System.Windows.Forms.Button
    $cancelBtn.Text = "Cancel"
    $cancelBtn.Location = New-Object System.Drawing.Point(460, 430)
    $cancelBtn.Size = New-Object System.Drawing.Size(70, 30)
    $cancelBtn.DialogResult = [System.Windows.Forms.DialogResult]::Cancel

    $form.Controls.AddRange(@($pathBox, $goBtn, $upBtn, $hint, $list, $okBtn, $cancelBtn))
    $form.CancelButton = $cancelBtn

    $state = @{ Result = $null }

    $refresh = {
        $p = $pathBox.Text.Trim()
        if ($p.Length -gt 1) { $p = $p.TrimEnd("/") }
        if (-not $p) { $p = "/" }
        $pathBox.Text = $p
        $list.Items.Clear()
        foreach ($d in (Get-PhoneSubfolders $adb $serial $p)) { [void]$list.Items.Add($d) }
    }

    $goBtn.Add_Click($refresh)
    $upBtn.Add_Click({
        $p = $pathBox.Text.TrimEnd("/")
        $i = $p.LastIndexOf("/")
        $pathBox.Text = if ($i -le 0) { "/" } else { $p.Substring(0, $i) }
        & $refresh
    })
    $list.Add_DoubleClick({
        if ($list.SelectedItem) {
            $base = $pathBox.Text.TrimEnd("/")
            $pathBox.Text = "$base/$($list.SelectedItem)"
            & $refresh
        }
    })
    $okBtn.Add_Click({
        $state.Result = $pathBox.Text.Trim().TrimEnd("/")
        $form.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $form.Close()
    })
    $form.Add_Shown({ & $refresh })

    [void]$form.ShowDialog()
    return $state.Result
}

# ---------- main ----------

try {
    $cfg = Load-Config

    $adb = Find-Adb $cfg
    if (-not $adb) { exit }
    $cfg.adb = $adb

    # --- check phone connection ---
    Write-Host "`nChecking ADB connection..."
    $devLines = @(& $adb devices | Where-Object { $_ -match "`tdevice$" })
    & $adb devices | ForEach-Object { Write-Host $_ }
    if ($devLines.Count -eq 0) {
        throw "Phone not authorized or not connected. Enable USB debugging, unlock the phone, reconnect the cable, and accept the 'Allow USB debugging' prompt."
    }
    $serials = @($devLines | ForEach-Object { ($_ -split "`t")[0] })
    $serial = $serials[0]
    if ($serials.Count -gt 1) {
        Write-Host "`nMore than one device is connected:"
        for ($i = 0; $i -lt $serials.Count; $i++) { Write-Host "  [$($i + 1)] $($serials[$i])" }
        $choice = [int](Read-Host "Type the number of the phone to use")
        if ($choice -lt 1 -or $choice -gt $serials.Count) { throw "Invalid choice." }
        $serial = $serials[$choice - 1]
    }

    # --- pick phone folder (source) ---
    $startPhone = if ($cfg.lastPhone) { $cfg.lastPhone } else { "/sdcard" }
    $sourceAndroid = Select-PhoneFolder $adb $serial $startPhone
    if (-not $sourceAndroid) { exit }
    $cfg.lastPhone = $sourceAndroid

    # --- pick laptop folder (destination) ---
    $destDialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $destDialog.Description = "Select the folder on your LAPTOP to copy missing files into"
    $destDialog.ShowNewFolderButton = $true
    if ($cfg.lastLaptop -and (Test-Path -LiteralPath $cfg.lastLaptop)) { $destDialog.SelectedPath = $cfg.lastLaptop }
    if ($destDialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { exit }
    $destinationRoot = $destDialog.SelectedPath
    $cfg.lastLaptop = $destinationRoot

    Save-Config $cfg

    Write-Host "`nPhone folder : $sourceAndroid"
    Write-Host "Laptop folder: $destinationRoot"

    # --- list phone files ---
    Write-Host "`nListing files on phone. Please wait..."
    $prefix = $sourceAndroid.TrimEnd("/") + "/"
    $findCommand = "find " + (Quote-Android $sourceAndroid) + " -type f"
    $phonePaths = @(
        & $adb -s $serial shell $findCommand 2>&1 |
            ForEach-Object { "$_".Trim() } |
            Where-Object { $_.StartsWith($prefix) }
    )

    if ($phonePaths.Count -eq 0) {
        throw "No files found in $sourceAndroid. Check that the folder has files and the phone is unlocked."
    }

    # --- list laptop files ---
    Write-Host "Scanning laptop folder..."
    $existing = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $rootPrefix = $destinationRoot.TrimEnd('\', '/') + '\'
    Get-ChildItem -LiteralPath $destinationRoot -File -Recurse -Force -ErrorAction SilentlyContinue |
        ForEach-Object {
            $rel = $_.FullName.Substring($rootPrefix.Length).Replace('\', '/')
            [void]$existing.Add($rel)
        }

    # --- compare ---
    $missing = New-Object System.Collections.Generic.List[object]
    foreach ($phonePath in $phonePaths) {
        $relative = $phonePath.Substring($prefix.Length)
        if (-not $existing.Contains($relative)) {
            $missing.Add([PSCustomObject]@{ PhonePath = $phonePath; RelativePath = $relative })
        }
    }

    if (!(Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
    $stamp  = Get-Date -Format "yyyyMMdd_HHmmss"
    $report = Join-Path $logDir "missing_files_$stamp.txt"
    if ($missing.Count -gt 0) { $missing | ForEach-Object { $_.RelativePath } | Set-Content -LiteralPath $report -Encoding UTF8 }

    Write-Host "`nPhone files:    $($phonePaths.Count)"
    Write-Host "Already there:  $($phonePaths.Count - $missing.Count)"
    Write-Host "Missing:        $($missing.Count)" -ForegroundColor Yellow
    if ($missing.Count -gt 0) { Write-Host "Report:         $report" }

    if ($missing.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show("No missing files found. Nothing copied.", "Complete") | Out-Null
        Read-Host "Press Enter to exit"
        exit
    }

    $confirm = [System.Windows.Forms.MessageBox]::Show(
        "Found $($missing.Count) missing file(s).`n`nFrom phone:`n$sourceAndroid`n`nTo laptop:`n$destinationRoot`n`nCopy only these? Phone originals will remain.",
        "Copy missing files",
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Question
    )
    if ($confirm -ne [System.Windows.Forms.DialogResult]::Yes) { exit }

    # --- copy ---
    $done = 0
    $failed = New-Object System.Collections.Generic.List[string]
    foreach ($item in $missing) {
        $target = Join-Path $destinationRoot ($item.RelativePath.Replace('/', '\'))
        $targetDir = Split-Path -Parent $target
        if (!(Test-Path -LiteralPath $targetDir)) {
            New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
        }

        Write-Progress -Activity "Copying missing files from phone" `
            -Status "$($done + $failed.Count + 1) / $($missing.Count): $($item.RelativePath)" `
            -PercentComplete ([int](100 * ($done + $failed.Count) / $missing.Count))

        & $adb -s $serial pull $item.PhonePath $target
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $target -PathType Leaf)) {
            $done++
        } else {
            $failed.Add($item.RelativePath)
        }
    }
    Write-Progress -Activity "Copying missing files from phone" -Completed

    if ($failed.Count -gt 0) {
        $failedPath = Join-Path $logDir "failed_files_$stamp.txt"
        $failed | Set-Content -LiteralPath $failedPath -Encoding UTF8
        Write-Host "`nFailed files list: $failedPath" -ForegroundColor Yellow
    }

    [System.Windows.Forms.MessageBox]::Show(
        "Finished.`nCopied: $done`nFailed: $($failed.Count)`n`nPhone originals were NOT deleted.",
        "Transfer complete"
    ) | Out-Null
    Read-Host "Press Enter to exit"
}
catch {
    Write-Host "`nERROR: $($_.Exception.Message)" -ForegroundColor Red
    Read-Host "Press Enter to exit"
}
