# AllUninstaller

Uninstall apps from your Mac, together with the files they leave behind.

## Features

- List of installed apps, with search (Apple apps are excluded)
- Finds related files in the Library folders
- Clear Cache, Delete Data and Uninstall, always with confirmation
- Uncertain matches are never selected automatically
- Files go to the Trash by default; permanent deletion is optional
- History of your actions
- Light, dark or system theme
- Over 50 language variants, chosen during installation

## Requirements

- macOS 14 or later
- Apple Silicon or Intel Mac

## Installation

1. Download `AllUninstaller-1.0.pkg` from the [Releases](https://github.com/Simoo29/AllUnistaller-MacOS/releases) page.
2. Open the file. The app is not notarized, so macOS will block it: go to **System Settings > Privacy & Security** and click **Open Anyway**.
3. Follow the installer and choose your language.
4. Open AllUninstaller from the Applications folder.

## Full Disk Access

It is needed to find all files. Click **Grant Full Disk Access** in the app, turn on AllUninstaller (if it is missing, add it with **+**), then quit and reopen the app.

## Verify your download

```bash
shasum -a 256 ~/Downloads/AllUninstaller-1.0.pkg
```

The result must be:

```
44f34743db97800f35dfafe76766cabd753017f2f6ac6d6606e27932a6178ec9
```
## Build from source

Requires the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/Simoo29/AllUnistaller-MacOS.git
cd AllUnistaller-MacOS
bash build-pkg.sh
```

The installer is created in the `dist` folder.

## Disclaimer

Always check the file list before confirming. Permanently deleted files cannot be recovered. This software is provided "as is", without warranty of any kind.

## Author & License

Created by Builder29. Released under the [MIT License](LICENSE): you may use and modify it, as long as the copyright notice is kept.
