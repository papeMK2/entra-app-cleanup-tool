# ============================================
#  Entra App Cleanup Tool
#  Make sure you have run `az login` and are pointing at the correct tenant/subscription before running.
#  実行前に az login 済みであること、対象テナント/サブスクリプションが正しいことを確認してください。
# ============================================

param(
    [ValidateSet("ja", "en")]
    [string]$Lang
)

# ---------- 言語選択 / Language selection ----------
if (-not $Lang) {
    $langInput = Read-Host "Select language / 言語を選択してください [ja/en] (default: ja)"
    if ($langInput -match '^(en|e)$') { $Lang = "en" } else { $Lang = "ja" }
}

$messages = @{
    ja = @{
        header             = "===== Entra App Cleanup Tool ====="
        noAccount          = "ERROR: az login されていないか、アカウント情報を取得できませんでした。"
        currentTenant      = "現在のテナントID : {0}"
        currentUser        = "サインイン中アカウント: {0}"
        askTenant          = "対象テナントID (GUID) を入力してください。未確認でよければ空Enter"
        tenantMismatch     = "ERROR: 入力されたテナントIDと現在ログイン中のテナントが一致しません。処理を中止します。"
        inputValue         = "  入力値  : {0}"
        currentValue       = "  現在の値: {0}"
        tenantMatch        = "テナント一致を確認しました。"
        askContinueTenant  = "テナントIDが未入力です。上記のテナント/アカウントで続行しますか？ (y/N)"
        aborted            = "処理を中止しました。"
        checkingRoles      = "サインイン中アカウントの権限を確認しています..."
        rolesOk            = "権限確認OK: {0} ロールを保持しています。"
        rolesScoped        = "警告: 保持しているロール ({0}) は特定のリソースにスコープされている可能性があり、一覧内の全アプリに対する削除権限があるとは限りません。"
        rolesMissing       = "警告: App の削除に必要なロール ({0}) が確認できませんでした。"
        ownerNote          = "(アプリの所有者であれば削除できる場合があります)"
        askContinue        = "このまま続行しますか？ (y/N)"
        rolesFetchFailed   = "警告: 権限情報の取得に失敗しました(APIエラーまたは権限不足)。手動でご確認ください。"
        csvNotFound        = "ERROR: 対象アプリ一覧ファイルが見つかりません: {0}"
        csvEmpty           = "ERROR: {0} に対象アプリが1件もありません。"
        csvLoaded          = "対象アプリ一覧を読み込みました: {0} ({1} 件)"
        invalidId          = "  ERROR: Id が有効な GUID 形式ではありません。スキップします: {0} ({1})"
        checking           = "Checking {0} ({1}) ..."
        activeCredsFound   = "  有効な証明書/シークレットが見つかりました:"
        credLine           = "    - {0}: {1} まで有効"
        askDeleteApp       = "  このアプリを削除しますか？ (y/N)"
        credCheckFailed    = "  警告: 証明書/シークレットの状態を確認できませんでした(API呼び出し失敗)。安全のため削除前に確認します。"
        askDeleteUnknown   = "  資格情報の状態が不明です。それでもこのアプリを削除しますか？ (y/N)"
        skipped            = "  -> スキップしました: {0} ({1})"
        noActiveCreds      = "  有効な証明書/シークレットはありません。"
        deleting           = "  Deleting {0} ({1}) ..."
        failed             = "  -> FAILED: {0} ({1})"
        summary            = "Done. Total: {0}, Failed: {1}, Skipped: {2}"
        failedApps         = "Failed apps:"
        skippedApps        = "Skipped apps (有効な証明書/シークレットあり):"
    }
    en = @{
        header             = "===== Entra App Cleanup Tool ====="
        noAccount          = "ERROR: Not signed in with az login, or account information could not be retrieved."
        currentTenant      = "Current tenant ID : {0}"
        currentUser        = "Signed-in account : {0}"
        askTenant          = "Enter the target tenant ID (GUID). Press Enter to skip if you don't need to verify"
        tenantMismatch     = "ERROR: The entered tenant ID does not match the currently signed-in tenant. Aborting."
        inputValue         = "  Entered : {0}"
        currentValue       = "  Current : {0}"
        tenantMatch        = "Tenant match confirmed."
        askContinueTenant  = "No tenant ID entered. Continue with the tenant/account shown above? (y/N)"
        aborted            = "Operation aborted."
        checkingRoles      = "Checking the permissions of the signed-in account..."
        rolesOk            = "Permission check OK: you hold the role(s) {0}."
        rolesScoped        = "Warning: the role(s) you hold ({0}) appear to be scoped to specific resources and may not grant delete permission for every app in the list."
        rolesMissing       = "Warning: could not confirm the roles required to delete apps ({0})."
        ownerNote          = "(You may still be able to delete apps you own.)"
        askContinue        = "Continue anyway? (y/N)"
        rolesFetchFailed   = "Warning: failed to retrieve permission info (API error or insufficient permissions). Please verify manually."
        csvNotFound        = "ERROR: Target app list file not found: {0}"
        csvEmpty           = "ERROR: {0} contains no target apps."
        csvLoaded          = "Loaded target app list: {0} ({1} entries)"
        invalidId          = "  ERROR: Id is not a valid GUID. Skipping: {0} ({1})"
        checking           = "Checking {0} ({1}) ..."
        activeCredsFound   = "  Active certificate(s)/secret(s) found:"
        credLine           = "    - {0}: valid until {1}"
        askDeleteApp       = "  Delete this app? (y/N)"
        credCheckFailed    = "  Warning: could not verify certificate/secret status (API call failed). Asking for confirmation before deletion, to be safe."
        askDeleteUnknown   = "  Credential status is unknown. Delete this app anyway? (y/N)"
        skipped            = "  -> Skipped: {0} ({1})"
        noActiveCreds      = "  No active certificate/secret."
        deleting           = "  Deleting {0} ({1}) ..."
        failed             = "  -> FAILED: {0} ({1})"
        summary            = "Done. Total: {0}, Failed: {1}, Skipped: {2}"
        failedApps         = "Failed apps:"
        skippedApps        = "Skipped apps (have active certificate/secret):"
    }
}

$M = $messages[$Lang]
$guidPattern = '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'

Write-Host $M.header -ForegroundColor Magenta

# ---------- 事前チェック: テナント確認 / Pre-check: tenant ----------
$account = az account show --output json 2>$null | ConvertFrom-Json
if (-not $account) {
    Write-Host $M.noAccount -ForegroundColor Red
    exit 1
}

$currentTenantId = $account.tenantId
$currentUser = $account.user.userPrincipalName
if (-not $currentUser) { $currentUser = $account.user.name }

Write-Host ""
Write-Host ($M.currentTenant -f $currentTenantId)
Write-Host ($M.currentUser -f $currentUser)

$expectedTenantId = Read-Host $M.askTenant
if ($expectedTenantId) {
    if ($expectedTenantId -ne $currentTenantId) {
        Write-Host $M.tenantMismatch -ForegroundColor Red
        Write-Host ($M.inputValue -f $expectedTenantId)
        Write-Host ($M.currentValue -f $currentTenantId)
        exit 1
    }
    Write-Host $M.tenantMatch -ForegroundColor Green
}
else {
    $confirm = Read-Host $M.askContinueTenant
    if ($confirm -notmatch '^(y|yes)$') {
        Write-Host $M.aborted -ForegroundColor Yellow
        exit 1
    }
}

# ---------- 事前チェック: 権限確認 / Pre-check: permissions ----------
Write-Host ""
Write-Host $M.checkingRoles -ForegroundColor Cyan

$requiredRoles = @("Global Administrator", "Application Administrator", "Cloud Application Administrator")
$rolesJson = az rest --method get --url "https://graph.microsoft.com/v1.0/me/memberOf?`$select=displayName" --output json 2>$null

if ($LASTEXITCODE -eq 0 -and $rolesJson) {
    $roleNames = ($rolesJson | ConvertFrom-Json).value.displayName
    $matchedRoles = $roleNames | Where-Object { $requiredRoles -contains $_ }

    if ($matchedRoles) {
        # memberOf だけではロール割り当てが特定リソースにスコープされているか判別できないため、
        # 可能であれば roleAssignments を確認し、テナント全体スコープでないものはスコープ付きとして警告する。
        # (権限不足等でこの追加確認自体が失敗した場合は、従来通り rolesOk として扱う)
        $scopedOnly = $false
        $meId = az ad signed-in-user show --query id --output tsv 2>$null
        if ($LASTEXITCODE -eq 0 -and $meId -and $meId -match $guidPattern) {
            $assignUrl = "https://graph.microsoft.com/v1.0/roleManagement/directory/roleAssignments?`$filter=principalId eq '$meId'&`$expand=roleDefinition(`$select=displayName)"
            $assignJson = az rest --method get --url $assignUrl --output json 2>$null
            if ($LASTEXITCODE -eq 0 -and $assignJson) {
                $matchedAssignments = ($assignJson | ConvertFrom-Json).value | Where-Object { $requiredRoles -contains $_.roleDefinition.displayName }
                if ($matchedAssignments) {
                    $tenantWide = $matchedAssignments | Where-Object { -not $_.appScopeId -and ($_.directoryScopeId -eq '/' -or -not $_.directoryScopeId) }
                    $scopedOnly = -not $tenantWide
                }
            }
        }

        if ($scopedOnly) {
            Write-Host ($M.rolesScoped -f ($matchedRoles -join ', ')) -ForegroundColor Yellow
            Write-Host $M.ownerNote
            $confirm = Read-Host $M.askContinue
            if ($confirm -notmatch '^(y|yes)$') {
                Write-Host $M.aborted -ForegroundColor Yellow
                exit 1
            }
        }
        else {
            Write-Host ($M.rolesOk -f ($matchedRoles -join ', ')) -ForegroundColor Green
        }
    }
    else {
        Write-Host ($M.rolesMissing -f ($requiredRoles -join ', ')) -ForegroundColor Yellow
        Write-Host $M.ownerNote
        $confirm = Read-Host $M.askContinue
        if ($confirm -notmatch '^(y|yes)$') {
            Write-Host $M.aborted -ForegroundColor Yellow
            exit 1
        }
    }
}
else {
    Write-Host $M.rolesFetchFailed -ForegroundColor Yellow
    $confirm = Read-Host $M.askContinue
    if ($confirm -notmatch '^(y|yes)$') {
        Write-Host $M.aborted -ForegroundColor Yellow
        exit 1
    }
}

# ---------- 対象アプリの読み込み / Load target apps (external CSV) ----------
$appsCsvPath = Join-Path $PSScriptRoot "apps.csv"
if (-not (Test-Path $appsCsvPath)) {
    Write-Host ($M.csvNotFound -f $appsCsvPath) -ForegroundColor Red
    exit 1
}

$apps = Import-Csv -Path $appsCsvPath -Encoding UTF8
if (-not $apps -or $apps.Count -eq 0) {
    Write-Host ($M.csvEmpty -f $appsCsvPath) -ForegroundColor Red
    exit 1
}

Write-Host ($M.csvLoaded -f $appsCsvPath, $apps.Count) -ForegroundColor Cyan

function Get-ActiveCredentials {
    param([string]$AppId)

    $now = (Get-Date).ToUniversalTime()
    $active = @()
    $checkFailed = $false

    # クライアントシークレット / Client secrets
    $secretsJson = az ad app credential list --id $AppId --output json 2>$null
    if ($LASTEXITCODE -eq 0 -and $null -ne $secretsJson) {
        $secrets = $secretsJson | ConvertFrom-Json
        foreach ($s in $secrets) {
            $end = [datetime]$s.endDateTime
            if ($end -gt $now) {
                $active += [PSCustomObject]@{
                    Type   = "Secret"
                    EndsOn = $end
                }
            }
        }
    }
    else {
        $checkFailed = $true
    }

    # 証明書 / Certificates
    $certsJson = az ad app credential list --id $AppId --cert --output json 2>$null
    if ($LASTEXITCODE -eq 0 -and $null -ne $certsJson) {
        $certs = $certsJson | ConvertFrom-Json
        foreach ($c in $certs) {
            $end = [datetime]$c.endDateTime
            if ($end -gt $now) {
                $active += [PSCustomObject]@{
                    Type   = "Certificate"
                    EndsOn = $end
                }
            }
        }
    }
    else {
        $checkFailed = $true
    }

    return [PSCustomObject]@{
        Credentials = $active
        CheckFailed = $checkFailed
    }
}

$errors = @()
$skipped = @()

foreach ($app in $apps) {
    Write-Host ""
    Write-Host ($M.checking -f $app.Name, $app.Id) -ForegroundColor Cyan

    if ($app.Id -notmatch $guidPattern) {
        Write-Host ($M.invalidId -f $app.Name, $app.Id) -ForegroundColor Red
        $errors += $app
        continue
    }

    $result = Get-ActiveCredentials -AppId $app.Id
    $activeCreds = $result.Credentials

    if ($activeCreds.Count -gt 0) {
        Write-Host $M.activeCredsFound -ForegroundColor Yellow
        foreach ($cred in $activeCreds) {
            Write-Host ($M.credLine -f $cred.Type, $cred.EndsOn.ToString('yyyy-MM-dd'))
        }

        $answer = Read-Host $M.askDeleteApp
        if ($answer -notmatch '^(y|yes)$') {
            Write-Host ($M.skipped -f $app.Name, $app.Id) -ForegroundColor DarkYellow
            $skipped += $app
            continue
        }
    }
    elseif ($result.CheckFailed) {
        Write-Host $M.credCheckFailed -ForegroundColor Yellow
        $answer = Read-Host $M.askDeleteUnknown
        if ($answer -notmatch '^(y|yes)$') {
            Write-Host ($M.skipped -f $app.Name, $app.Id) -ForegroundColor DarkYellow
            $skipped += $app
            continue
        }
    }
    else {
        Write-Host $M.noActiveCreds -ForegroundColor Green
        $answer = Read-Host $M.askDeleteApp
        if ($answer -notmatch '^(y|yes)$') {
            Write-Host ($M.skipped -f $app.Name, $app.Id) -ForegroundColor DarkYellow
            $skipped += $app
            continue
        }
    }

    Write-Host ($M.deleting -f $app.Name, $app.Id) -ForegroundColor Cyan
    az ad app delete --id $app.Id
    if ($LASTEXITCODE -ne 0) {
        Write-Host ($M.failed -f $app.Name, $app.Id) -ForegroundColor Red
        $errors += $app
    }
}

Write-Host ""
Write-Host ($M.summary -f $apps.Count, $errors.Count, $skipped.Count) -ForegroundColor Yellow

if ($errors.Count -gt 0) {
    Write-Host $M.failedApps -ForegroundColor Red
    $errors | ForEach-Object { Write-Host "  $($_.Name) ($($_.Id))" }
}

if ($skipped.Count -gt 0) {
    Write-Host $M.skippedApps -ForegroundColor DarkYellow
    $skipped | ForEach-Object { Write-Host "  $($_.Name) ($($_.Id))" }
}
