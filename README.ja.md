# Entra App Cleanup Tool

*[English](README.md) | 日本語*

Microsoft Entra ID（旧 Azure AD）のアプリ登録（App Registration）を、CSV で指定した一覧に基づいて**一括削除**する PowerShell スクリプトです。

不要になったアプリ登録が大量に溜まってしまった環境を、安全確認を挟みながら整理する用途を想定しています。

## 特長

- **テナント誤爆防止**: 実行前に、ログイン中のテナント ID と、入力した想定テナント ID の一致を確認します。
- **権限チェック**: 削除に必要なロール（Global / Application / Cloud Application Administrator）を保持しているか事前に確認します。
- **有効な資格情報の保護**: 対象アプリに**有効なクライアントシークレット／証明書**が残っている場合は警告し、個別に削除可否を確認します（誤って稼働中アプリを消さないため）。
- **削除対象の外部ファイル化**: 削除対象は `apps.csv` に分離。スクリプト本体を書き換えずに対象を管理できます。
- 実行結果サマリ（成功／失敗／スキップ件数）を最後に表示します。
- **日英対応 UI**: 日本語／英語で実行できます（起動時に選択、または `-Lang` パラメータで指定）。

## 前提条件

- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli)（`az`）がインストール済みであること
- PowerShell 5.1 以降 または PowerShell 7+
- 対象テナントに `az login` 済みであること
- アプリ登録の削除権限（下記いずれかのロール、またはアプリの所有者）
  - Global Administrator
  - Application Administrator
  - Cloud Application Administrator

## セットアップ

1. リポジトリを取得します。

   ```bash
   git clone <this-repo>
   cd entra-app-cleanup-tool
   ```

2. サンプルをコピーして、削除対象を記載した `apps.csv` を用意します。

   ```bash
   cp apps.csv.example apps.csv
   ```

3. `apps.csv` を編集します。ヘッダー行は `Id,Name` 固定です。

   | 列 | 内容 |
   |------|------|
   | `Id` | アプリの **Application (client) ID**（GUID） |
   | `Name` | 表示名（ログ表示用。任意の識別名で可） |

   例:

   ```csv
   Id,Name
   00000000-0000-0000-0000-000000000001,my-old-app
   00000000-0000-0000-0000-000000000002,another-app-to-remove
   ```

   > **注意**: `apps.csv` にはテナント固有の情報が入るため、`.gitignore` によりコミット対象から除外されています。実データをコミットしないでください。

## 使い方

対象テナントに `az login` した状態で、スクリプトを実行します。

```powershell
az login --tenant <YOUR_TENANT_ID>

# 起動時に対話的に言語を選択:
./entra-app-cleanup-tool.ps1

# または言語を直接指定:
./entra-app-cleanup-tool.ps1 -Lang ja
./entra-app-cleanup-tool.ps1 -Lang en
```

実行すると、対話的に以下を確認します。

1. **テナント確認** — 想定テナント ID（GUID）の入力を求められます。空 Enter でスキップ可能ですが、その場合は現在のテナントで続行するか再確認します。
2. **権限確認** — 必要ロールの保持状況を自動チェックします。
3. **アプリごとの確認** — 有効な資格情報が残っているアプリは、削除するかを 1 件ずつ確認します（`y` で削除、それ以外でスキップ）。資格情報がないアプリはそのまま削除されます。`Id` が GUID 形式でない場合はエラーとしてスキップし、資格情報の確認自体が失敗した場合（APIエラーやスロットリングなど）も、無条件に削除せず確認を求めます。

完了後、`Total / Failed / Skipped` の件数と、失敗・スキップしたアプリの一覧が表示されます。

## 注意事項

> ⚠️ **この操作は元に戻せません。** 削除されたアプリ登録は 30 日間「削除済みアプリ」として保持され復元可能な場合がありますが、確実ではありません。本番テナントで実行する前に、必ず対象一覧を精査してください。

- テナントを間違えないよう、テナント確認プロンプトには必ず GUID を入力することを推奨します。
- 削除は API 経由で 1 件ずつ実行されるため、対象が大量にある場合は相応の時間がかかります。

## ライセンス

MIT License
