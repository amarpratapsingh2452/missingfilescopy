# ADB Copy Only Missing Phone Files

A small Windows tool that copies files from **any folder on your Android phone** to **any folder on your laptop** over a USB cable, and copies **only the files that are missing** on the laptop.

Files that already exist in the laptop folder are skipped, so you can run it again and again without creating duplicates or re-copying everything. Nothing is ever deleted or changed on your phone.

---

## Features

- Pick **any phone folder** using a built-in folder browser
- Pick **any laptop folder** using a standard Windows dialog
- Copies **only missing files** (compares relative paths, case-insensitive)
- Keeps the original **subfolder structure**
- Shows a summary and asks for **confirmation** before copying
- **Never deletes or modifies** anything on the phone
- Saves a **report of missing files** and a list of **failed files**
- Remembers your last adb.exe, phone folder and laptop folder
- Supports file names with spaces, apostrophes and non-English characters
- Asks which phone to use if more than one is connected

---

## Requirements

| Requirement | Details |
|---|---|
| Laptop OS | Windows 10 or Windows 11 |
| PowerShell | Windows PowerShell 5.1 (already included in Windows) |
| ADB | Android SDK Platform-Tools (free, download below) |
| Phone | Android phone with **USB debugging** turned on |
| Cable | A USB cable that supports **data transfer** (not charge-only) |

No other software, Python, or Android Studio is needed.

---

## Installation

### 1. Download this project

Click **Code → Download ZIP** on this GitHub page, then extract the ZIP, or clone it:

```bash
git clone https://github.com/<your-username>/<your-repo-name>.git
```

You should have these two files in the same folder:

```
ADB_Copy_Only_Missing_Phone_Files.ps1
Run_ADB_Missing_File_Copy.bat
```

### 2. Download Android Platform-Tools (ADB)

1. Go to the official page: <https://developer.android.com/tools/releases/platform-tools>
2. Download **SDK Platform-Tools for Windows**.
3. Extract the ZIP to a simple location, for example `C:\platform-tools`.
4. Confirm that `adb.exe` is inside that folder.

> **Tip:** If you place `adb.exe` (or the `platform-tools` folder) next to the script, or add it to your system PATH, the tool finds it automatically. Otherwise it asks you to select `adb.exe` the first time and remembers it afterward.

### 3. Install your phone's USB driver (only if needed)

Most phones work with the default Windows driver. If `adb devices` never shows your phone, install your manufacturer's USB driver (Samsung, Xiaomi, OnePlus, Google, etc.) from their official website.

---

## Turn on USB Debugging on your phone

### Step 1: Enable Developer Options

1. Open **Settings → About phone**.
2. Find **Build number**. On some phones it is under **Software information**.
3. Tap **Build number 7 times**.
4. Enter your screen lock PIN or password if asked.
5. You will see a message like "You are now a developer!"

### Step 2: Turn on USB debugging

1. Go back to **Settings** and open **Developer options**. It is usually under **System** or **Additional settings**.
2. Turn **Developer options** on if it is off.
3. Scroll down and turn on **USB debugging**.
4. Confirm the prompt.

### Step 3: Connect and authorize the phone

1. Connect the phone to the laptop with a USB cable.
2. Unlock the phone.
3. When the USB connection notification appears, choose **File Transfer / Transferring files (MTP)**.
4. A popup titled **"Allow USB debugging?"** should appear on the phone.
5. Tick **Always allow from this computer** and tap **Allow**.

### Step 4: Check that it works

Open Command Prompt or PowerShell in the platform-tools folder and run:

```
adb devices
```

You should see something like:

```
List of devices attached
ABC123XYZ    device
```

The word **device** means the phone is ready. If you see something else, check the [Troubleshooting](#troubleshooting) section.

> **Xiaomi / Redmi / POCO users:** you may also need to turn on **USB debugging (Security settings)** and **Install via USB** in Developer options.

---

## How to use

1. Connect your phone, unlock it, and make sure USB debugging is allowed.
2. Double-click **`Run_ADB_Missing_File_Copy.bat`**.
3. If asked, select your **`adb.exe`** file (only needed the first time).
4. In the **phone folder browser**:
   - Double-click a folder to open it.
   - Use **Up one level** to go back.
   - Or type a path such as `/sdcard/DCIM/Camera` and click **Go**.
   - Click **Select THIS folder** when you are in the right place.
5. Choose the **laptop folder** where the files should be copied.
6. The tool scans both sides and shows how many files are on the phone, how many are already on the laptop, and how many are missing.
7. Click **Yes** in the confirmation box to copy the missing files.
8. Wait for the **Transfer complete** message.

### Common phone folder paths

| What | Typical path |
|---|---|
| Camera photos and videos | `/sdcard/DCIM/Camera` |
| All DCIM albums | `/sdcard/DCIM` |
| Downloads | `/sdcard/Download` |
| Pictures and screenshots | `/sdcard/Pictures` |
| WhatsApp media | `/sdcard/Android/media/com.whatsapp/WhatsApp/Media` |
| Documents | `/sdcard/Documents` |

Folder locations can vary by phone brand and Android version.

---

## How it works

1. Finds `adb.exe` and checks that a phone is connected and authorized.
2. Lists every file inside the chosen phone folder (including subfolders).
3. Lists every file inside the chosen laptop folder (including subfolders).
4. Compares the two lists by relative path. A file counts as missing if no file with the same relative path exists on the laptop.
5. After you confirm, copies each missing file with `adb pull`, recreating the folder structure.

---

## Files created by the tool

| Location | Contents |
|---|---|
| `adb_copy_logs\missing_files_<date>.txt` | List of files found missing before copying |
| `adb_copy_logs\failed_files_<date>.txt` | Files that failed to copy (only if there were failures) |
| `%APPDATA%\ADBMissingCopy\config.json` | Remembered adb.exe path and last used folders |

The `adb_copy_logs` folder is created next to the script. Nothing is added to the folders you are copying into, apart from the copied files themselves.

To reset the remembered settings, delete `%APPDATA%\ADBMissingCopy\config.json`.

---

## Troubleshooting

### `adb devices` shows nothing, or the tool says the phone is not connected
- Try a different USB cable. Many cables are charge-only.
- Try a different USB port, preferably one directly on the laptop.
- Make sure the phone is unlocked.
- Set the USB mode to **File Transfer (MTP)**.
- Install your phone manufacturer's USB driver.
- Restart ADB:
  ```
  adb kill-server
  adb start-server
  adb devices
  ```

### Status shows `unauthorized`
- Unlock the phone and look for the **Allow USB debugging?** popup, then tap **Allow**.
- If no popup appears: **Developer options → Revoke USB debugging authorizations**, unplug and reconnect, then accept the popup again.

### Status shows `offline`
- Unplug the cable, turn USB debugging off and on, reconnect, and run the ADB restart commands above.

### Script is blocked or "running scripts is disabled"
Use the included `.bat` launcher. It runs the script with `-ExecutionPolicy Bypass` for that one run only and does not change your system settings.

If Windows SmartScreen warns about a downloaded file, right-click the file, open **Properties**, tick **Unblock** if shown, and click **OK**.

### "No files found in ..."
- Check that the folder really contains files. Empty folders and folders that only contain empty subfolders have nothing to copy.
- Make sure the phone is unlocked.
- On Android 11 and newer, access to some folders such as `/sdcard/Android/data` is restricted and cannot be listed over ADB.

### Some files failed to copy
- Open the `failed_files_<date>.txt` file in `adb_copy_logs`.
- Common causes are a very long file path on the laptop, a locked or in-use file on the phone, low laptop disk space, or the cable being disconnected mid-copy.
- Run the tool again. It only retries files that are still missing.

### A file exists on the laptop but is damaged or incomplete
The tool only compares file paths, not size or content, so it will not re-copy that file. Delete the bad copy on the laptop and run the tool again.

---

## FAQ

**Does this delete anything from my phone?**
No. It only reads from the phone and copies files to the laptop.

**Does it overwrite files on my laptop?**
No. A file is only copied when no file with the same relative path already exists.

**Do I need to root my phone?**
No.

**Does it work with iPhone?**
No. ADB is for Android devices only.

**Does it work wirelessly?**
The tool is designed for USB. ADB wireless debugging may work if the phone shows up in `adb devices`, but this is not tested.

**Does it work on macOS or Linux?**
No. It uses Windows PowerShell and Windows Forms dialogs.

---

## Project structure

```
.
├── ADB_Copy_Only_Missing_Phone_Files.ps1   # Main PowerShell script
├── Run_ADB_Missing_File_Copy.bat           # Double-click launcher
└── README.md
```

---

## Safety notes

- The tool is read-only on the phone.
- Always check the source and destination shown in the confirmation box before clicking **Yes**.
- Keep a backup of anything important before using any file-transfer tool for the first time.

---

## Credits

Uses [Android SDK Platform-Tools (ADB)](https://developer.android.com/tools/releases/platform-tools) by Google.
