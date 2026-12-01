# Outlook password popup fix

Use `outlook_password_popup_fix.ps1` when recurring password prompts in classic
Outlook are suspected to come from the Autodiscover endpoints controlled by the
Office 16.0 registry settings. The script changes those settings for selected
local Windows profiles, including profiles whose users are signed out. It does
not reset passwords or clear cached credentials.

## Requirements

- Run on the affected Windows computer in an interactive Windows PowerShell
  session opened as administrator.
- The affected users must have existing local Windows profiles. The script
  uses `Win32_UserProfile` to find them and `reg.exe` to load unloaded hives.
- The GitHub command requires network access to `raw.githubusercontent.com`.

## Run from GitHub

[Review the script on GitHub][source], then paste this command into the elevated
PowerShell session:

```powershell
irm 'https://raw.githubusercontent.com/iop098321qwe/powershell_scripts/develop/outlook_password_popup_fix.ps1' -ErrorAction Stop | iex
```

!!! warning "The command runs the current code on `develop`"
    `irm` downloads the script and `iex` runs it immediately with your current
    privileges. To run an exact version you have reviewed, save that version
    locally and use the command below.

## Run a local copy

From the directory containing the script:

```powershell
.\outlook_password_popup_fix.ps1
```

## Select profiles and confirm

1. Check the computer name and the profile list, which is ordered by most
   recent use. Each entry shows the account, profile path, SID, hive status,
   and last-used time.
2. Enter one number, comma-separated numbers such as `1,3`, or `A` for all
   listed profiles. Enter `Q` to quit without making changes.
3. Review the selected profiles and enter `Y` to apply the changes. Any other
   response cancels the operation.
4. Check the summary and have affected users restart Outlook. Confirm that the
   connection works and the prompts have stopped.

## Registry changes

The script creates or opens this key within each selected user's hive:

```text
Software\Microsoft\Office\16.0\Outlook\AutoDiscover
```

It sets and verifies both values as DWORDs with data `1`:

- `ExcludeExplicitO365Endpoint`
- `DisableAutodiscoverV2Service`

The script uses an existing loaded hive in `HKEY_USERS` when available.
Otherwise, it loads the profile's `NTUSER.DAT` temporarily and attempts to
unload it after writing.

## Troubleshoot or undo changes

- **No eligible profiles:** Confirm that the user has signed in to this
  computer before and that their local profile directory still exists. System
  profiles are excluded.
- **A profile shows `FAILED`:** Check the error in the summary for the
  affected profile. The script attempts the other selected profiles and reports
  an error at the end if any fail. A failure can occur after a write, so
  check the current registry values before retrying.
- **Prompts persist or Outlook stops connecting:** Restart Outlook and check
  whether this Autodiscover configuration is appropriate for the mailbox.
  Restore the previous values if the change did not help.

The script overwrites the two values without backing them up. Record their
original values and types, or note that they are absent, before applying the
fix. To undo it, restore the original values for each affected profile and
remove only the values that were previously absent. Restart Outlook afterward.

[source]: https://github.com/iop098321qwe/powershell_scripts/blob/develop/outlook_password_popup_fix.ps1
