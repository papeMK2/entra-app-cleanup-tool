# Entra App Cleanup Tool

*English | [日本語](README.ja.md)*

A PowerShell script that **bulk-deletes** Microsoft Entra ID (formerly Azure AD) app registrations based on a list you provide as a CSV file.

It is designed for cleaning up environments where a large number of unused app registrations have accumulated, with safety checks along the way.

## Features

- **Tenant-mismatch protection**: Before running, it verifies that the signed-in tenant ID matches the expected tenant ID you enter.
- **Permission check**: It confirms up front whether you hold a role required for deletion (Global / Application / Cloud Application Administrator).
- **Protection for active credentials**: If a target app still has an **active client secret or certificate**, it warns you and asks for per-app confirmation (so you don't accidentally delete an app still in use).
- **Externalized target list**: Targets live in `apps.csv`, so you can manage them without editing the script itself.
- Prints a summary (succeeded / failed / skipped counts) at the end.
- **Bilingual UI**: Runs in Japanese or English (select at startup or via the `-Lang` parameter).

## Prerequisites

- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) (`az`) installed
- PowerShell 5.1+ or PowerShell 7+
- Signed in to the target tenant via `az login`
- Permission to delete app registrations (one of the roles below, or ownership of the app)
  - Global Administrator
  - Application Administrator
  - Cloud Application Administrator

## Setup

1. Clone the repository.

   ```bash
   git clone <this-repo>
   cd entra-app-cleanup-tool
   ```

2. Copy the sample and create your own `apps.csv` listing the apps to delete.

   ```bash
   cp apps.csv.example apps.csv
   ```

3. Edit `apps.csv`. The header row is fixed as `Id,Name`.

   | Column | Description |
   |--------|-------------|
   | `Id`   | The app's **Application (client) ID** (GUID) |
   | `Name` | Display name (for log output only; any identifier works) |

   Example:

   ```csv
   Id,Name
   00000000-0000-0000-0000-000000000001,my-old-app
   00000000-0000-0000-0000-000000000002,another-app-to-remove
   ```

   > **Note**: `apps.csv` holds tenant-specific data and is excluded from commits via `.gitignore`. Do not commit real data.

## Usage

Sign in to the target tenant, then run the script.

```powershell
az login --tenant <YOUR_TENANT_ID>

# Select language interactively at startup:
./entra-app-cleanup-tool.ps1

# Or specify the language directly:
./entra-app-cleanup-tool.ps1 -Lang en
./entra-app-cleanup-tool.ps1 -Lang ja
```

The script then prompts you interactively:

1. **Tenant check** — You are asked to enter the expected tenant ID (GUID). You may press Enter to skip, in which case it re-confirms before continuing with the current tenant.
2. **Permission check** — It automatically checks whether you hold the required roles.
3. **Per-app confirmation** — For each app that still has active credentials, it asks whether to delete it (`y` to delete, anything else to skip). Apps with no active credentials are deleted directly. Entries whose `Id` is not a valid GUID are skipped as errors, and if the credential check itself fails (e.g. API error or throttling), the script asks for confirmation instead of silently deleting.

When finished, it displays the `Total / Failed / Skipped` counts and lists the failed and skipped apps.

## Caution

> ⚠️ **This operation cannot be undone.** Deleted app registrations are retained as "deleted apps" for 30 days and may be recoverable, but this is not guaranteed. Always review the target list carefully before running against a production tenant.

- To avoid targeting the wrong tenant, it is strongly recommended to enter the GUID at the tenant confirmation prompt.
- Deletion is performed one app at a time via the API, so a large target list will take a corresponding amount of time.

## License

MIT License
