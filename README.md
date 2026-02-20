# MeetButler 🗓️⏰

> MTGの遅刻を防ぐ、macOS メニューバー常駐アプリ

> [!NOTE]
> このプロジェクトは [Claude Code](https://claude.ai/code) を使ったバイブコーディングで作られています。

![icon](MeetButler/Assets.xcassets/AppIcon.appiconset/icon_128x128.png)

---

## これは何？

「気づいたらMTG始まってた」「前のMTGが長引いて次に遅れた」

そういった悩みを解決するために作った、Google カレンダー連携のメニューバーアプリです。

---

## 主な機能

### 📅 メニューバーアイコンから今日の予定を確認

クリックすると今日の全予定が一覧表示される

![メニューバーポップアップ](docs/images/menubar-popup.png)

---

### ⚡ 開始N分前にフローティング警告

- 画面右上にカウントダウン付きの警告が出る

![警告ポップアップ](docs/images/alert-popup.png)

## セットアップ

### 1. リポジトリをクローン

```bash
git clone https://github.com/yourname/MeetButler.git
cd MeetButler
```

### 2. Google Cloud Console の設定

1. [Google Cloud Console](https://console.cloud.google.com/) でプロジェクトを作成
2. **Google Calendar API** を有効化
3. **認証情報 → OAuth 2.0 クライアントID** を作成
   - アプリケーションの種類: **iOS**
4. `client_id` を控える（`client_secret` は不要 — PKCE を使用）

### 3. Secrets.xcconfig を作成

`Secrets.xcconfig` は `.gitignore` 対象のため、テンプレートからコピーして作成します：

```bash
cp MeetButler/Secrets.xcconfig.template MeetButler/Secrets.xcconfig
```

`MeetButler/Secrets.xcconfig` を開いて `client_id` の値（`YOUR_CLIENT_ID` の部分のみ）を書き換えます：

```
GOOGLE_CLIENT_ID = 861193661159-xxxxxxxxxx
```

> **注意:** `.apps.googleusercontent.com` のサフィックスは不要です。数字とハイフンの部分だけ入力してください。

### 4. xcconfig をプロジェクトに紐付ける（初回のみ）

Xcode でプロジェクトファイルを開き、xcconfig を設定します：

1. `MeetButler.xcodeproj` を Xcode で開く
2. 左のツリーで一番上の **MeetButler**（青いアイコン）を選択
3. **PROJECT** → **MeetButler** → **Info** タブを開く
4. **Configurations** セクションの **Debug** と **Release** それぞれの `MeetButler` 行をクリック
5. ドロップダウンから `MeetButler/Secrets` を選択

## ライセンス

MIT License
