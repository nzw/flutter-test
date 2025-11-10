# Flutter × Firebase × DDD チャットAIアプリ（MVP）

このリポジトリは、Flutter（DDD 構成）と Firebase（Auth/Firestore/Functions）で最小のチャット AI アプリを実装するための骨組みです。Cloud Functions から OpenAI API を呼び出し、Firestore に会話を保存する構成を前提としています。

## ディレクトリ

- `app/` – Flutter アプリ（DDD 構成）
- `functions/` – Cloud Functions（TypeScript、callable: sendChat）
- `firestore.rules` – Firestore セキュリティルール例
- `firebase.json` / `.firebaserc` – Firebase 設定

## セットアップ（概要）

1) Firebase プロジェクト準備
- Authentication: Google を有効化
- Firestore 作成（本番モード推奨）
- Cloud Functions 有効化（課金要）
- Secret Manager に `OPENAI_API_KEY` を登録

2) Flutter 側
- `cd app`
- `flutter pub get`
- `dart run build_runner build`（必要に応じ）
- `flutterfire configure` で Firebase 設定を反映（iOS/Android/Web）
- プラットフォームごとの設定（`GoogleService-Info.plist`/`google-services.json`）を配置

3) Functions 側
- `cd functions`
- `npm i`
- `firebase functions:secrets:set OPENAI_API_KEY`
- `firebase deploy --only functions:sendChat`

4) Firestore ルール
- ルールファイルの文法・実運用は各環境に合わせ要調整
- `firebase deploy --only firestore:rules`

## 注意
- このリポジトリは雛形です。アプリのビルド/配布や詳細な権限設定、運用監視はプロジェクト要件に合わせて最終調整してください。


