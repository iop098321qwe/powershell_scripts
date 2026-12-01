# Personal Windows setup

`personal_windows_setup.ps1` sets up a Windows PC by optionally launching
[Win11Debloat][debloat], installing Chocolatey if it is missing, and installing
applications from a package list.

## Requirements

- Run from an interactive, elevated Windows PowerShell session in
  `FullLanguage` mode. Win11Debloat is intended for Windows 11.
- Allow outbound access to the package-list and Chocolatey sources, and to
  the Win11Debloat source if you opt in.

## Run the script

From the directory containing the script:

```powershell
.\personal_windows_setup.ps1
```

1. Answer the `Run Raphire Win11Debloat?` prompt. Answer `N` to proceed
   directly to the Chocolatey setup.
2. The script reuses an available `choco.exe` or downloads and runs the
   Chocolatey installer. When installing Chocolatey, it sets the
   PowerShell execution policy to `Bypass` for that process.
3. The script downloads the package list and runs Chocolatey with `--yes`
   for the listed packages.

## Customize the setup

- `-PackageConfigUri` points to a plain-text package list. Use one Chocolatey
  package ID per line. Blank lines and lines beginning with `#` are ignored.
  The default is the repository's [package list on `main`][package-list].
- `-Win11DebloatUri` points to the PowerShell script the bootstrap runs if
  you opt in. It defaults to `https://debloat.raphi.re/`.

Pass custom options from an already elevated session so the script does not
relaunch using defaults:

```powershell
.\personal_windows_setup.ps1 -PackageConfigUri 'https://example.com/packages.txt'
```

Replace the example URL with the location of your package list.

## Verify the result

Check the Chocolatey output and confirm that the intended applications are
installed. If setup fails partway through, earlier changes may still be in
place; check what completed before rerunning.

[debloat]: https://github.com/Raphire/Win11Debloat
[package-list]: https://github.com/iop098321qwe/powershell_scripts/blob/main/personal_windows_setup.config
