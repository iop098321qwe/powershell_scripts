# Disable an Active Directory user

`disable_ad_user.ps1` is an interactive offboarding script for Active Directory.
It saves the user's group memberships before disabling the account and changing
group memberships and password settings. It can also move the account to another
organizational unit (OU).

## Requirements

- Run Windows PowerShell as administrator on a domain controller with the
  `ActiveDirectory` module available.
- Use an account with permission to read and update the target user, change
  group memberships, reset the password, and move the account if needed.
- Ensure the process can write to the local Public Documents folder.

## Run the script

From the directory containing the script:

```powershell
.\disable_ad_user.ps1
```

1. Enter the user's `sAMAccountName` or user principal name (UPN). Review the
   displayed identity and confirm that it is the account you intend to disable.
2. The script writes the primary group and direct group memberships to
   `%PUBLIC%\Documents\<FirstName>_<LastName>_groups.md`. It prompts for any
   missing first or last name and stops if the export file already exists.
3. The script sets the description to `Disabled YYYY-MM-DD`, disables the
   account, switches a non-default primary group to the domain's default user
   group (RID 513), and removes non-default direct memberships.
4. Enter and confirm a new password when prompted. The script resets the
   password and sets it to never expire.
5. Choose and confirm a destination OU, or enter `Q` at the OU prompt to skip
   the move. Skipping the move does not undo the earlier changes.

## Verify the result

Review the final summary, then check the account's enabled status, description,
group memberships, password settings, and OU in Active Directory.

If a step fails, earlier updates can remain in effect. Review the account and
preserve the original export before retrying. The export records direct group
memberships and the primary group; it is not a complete account backup.
