# プロジェクト名
Flutter×Firebase×DDD チャットAIアプリ（仮称）

バージョン: v1 / 作成日: 2025-11-10 / 作成者: ChatGPT（AI下書き）

---

## 0. 目的・背景
- Google アカウントでログイン後、テキストを入力して実行すると、ユーザーのアカウントに紐づけて Firebase（Cloud Functions 経由）から ChatGPT（OpenAI API）へ問い合わせ、応答を表示・保存する最小製品（MVP）を実装する。
- DDD（ドメイン駆動設計）に基づくレイヤード構成で、将来的な機能拡張（プロンプトプリセット、モデル切替、課金/利用制限、検索、ワークスペース共有等）に耐える。

---

## 1. スコープ
### 1.1 In-Scope（MVP）
- Google Sign-In（Firebase Authentication）
- 認証完了後にテキストエリアと「送信」ボタン表示
- 送信テキストを Cloud Functions に渡し、OpenAI Chat Completions で応答を取得
- Firestore にユーザー紐づけで会話ログ保存（user/assistant）
- 直近スレッドの一覧表示（ストリーム更新）
- 基本的なエラー表示／再送
- 観測可能性（ログ/トレース/基本メトリクス）

### 1.2 Out-of-Scope（将来案）
- モデル選択、ツール呼び出し、RAG、画像生成
- チャット検索／タグ／ピン留め
- 有料課金／クレジット管理
- マルチテナント／チーム共有

---

## 2. 利用者・ペルソナ
- 一般ユーザー／社内利用者が主。Google アカウント保有者。
- 非技術者でも直感で扱える UI を目指す。

---

## 3. ユーザーストーリー（抜粋）
1. ユーザーとして、Google でログインして、自分の履歴が自分だけに見える状態でチャットしたい。
   - 受入基準: 未ログイン時はログインボタンのみ／ログイン後はテキスト入力と送信が表示。
2. ユーザーとして、送信したテキストの応答が数秒で表示され、履歴に残ってほしい。
   - 受入基準: 送信→ローディング→応答表示→Firestore に保存→リスト反映。
3. ユーザーとして、エラーが起きた場合に再試行や問い合わせ先がわかること。
   - 受入基準: エラートースト／再送ボタン／軽微な障害情報文言。

---

## 4. 非機能要件
- パフォーマンス: 95% のリクエストで P95 < 5s（Functions 応答時間）。
- 可用性: 99.5%/月（Firebase Hosting/Functions 依存）。
- セキュリティ: API キーはクライアントに置かない。Functions のみから OpenAI をコール。Firestore セキュリティルールでユーザー分離。
- 観測性: Functions ログ、エラーレート、呼出回数、応答トークン量のメトリクス収集。
- コスト: 月間利用上限のガード（1ユーザー/日リクエスト回数上限、トークン上限）。
- プライバシー: 個人情報は Firebase Auth 情報の最小限のみ。会話ログの二次利用/学習はしない旨を明記。

---

## 5. システム構成・アーキテクチャ
```
Flutter App (iOS/Android/Web)
  └─ Firebase Auth (Google Sign-In)
  └─ Firestore (messages/threads)
  └─ Cloud Functions (HTTPS callable)
         └─ OpenAI Chat Completions API
  └─ Firebase Hosting (Web/静的)
```

### 5.1 Mermaid（シーケンス）
```mermaid
sequenceDiagram
  participant U as User
  participant A as Flutter App
  participant Auth as FirebaseAuth
  participant F as Cloud Functions
  participant O as OpenAI API
  participant S as Firestore

  U->>A: アプリ起動
  A->>Auth: Google Sign-In
  Auth-->>A: idToken/uid
  U->>A: テキスト入力→送信
  A->>F: call sendChat({uid, text, threadId})
  F->>O: ChatCompletion(prompt)
  O-->>F: response
  F->>S: save messages(user/assistant)
  F-->>A: response
  A-->>U: 応答表示 + ストリーム更新
```

---

## 6. DDD（レイヤ＆サブドメイン）
- **Auth（認証）**: ユーザーの識別と権限境界
- **Chat（会話）**: メッセージ送受信、スレッド管理
- **Usage（利用制限/コスト）**: （MVPは簡易カウンタのみ）

### 6.1 レイヤ責務
- Presentation: 画面・状態管理（Riverpod/Bloc など）
- Application: UseCase（loginWithGoogle / sendChatMessage / loadChatHistory）
- Domain: Entity/ValueObject/RepositoryIF/DomainService
- Infrastructure: Firebase 実装、Functions、OpenAI API クライアント、Mapper

### 6.2 主要ドメインモデル
- Entity: `User(uid, email, displayName)`
- Entity: `ChatMessage(id, threadId, uid, role, text, createdAt)`
- VO: `MessageText(value)`／`Role(user|assistant)`／`CreatedAt`
- Repository IF: `UserRepository`, `ChatRepository`
- DomainService: `ChatCompletionService`（必要時）

---

## 7. データモデル（Firestore）
```
users/{uid}
  └─ threads/{threadId}
       └─ messages/{messageId}
          - role: "user" | "assistant"
          - text: string
          - createdAt: timestamp (serverTime)
          - tokensPrompt: number (optional)
          - tokensCompletion: number (optional)

// 代替: messages コレクション直下 + threadId 紐づけでもOK
```

### 7.1 インデックス（例）
- users/*/threads/*/messages: `createdAt` 昇順

### 7.2 セキュリティルール（方針）
- 読み書き: `request.auth.uid != null`
- ドキュメントの `uid` が `request.auth.uid` に一致する場合のみ許可
- 書込時は `role` が user/assistant のみ、`text` 長さ上限、`createdAt` は serverTimestamp を強制

---

## 8. API 契約（Cloud Functions）
### 8.1 `sendChat`（callable or HTTPS）
- 入力: `{ uid, text, threadId? }`
- バリデーション: `uid==auth.uid`、text 長さ 1..4000、レート制限
- 処理: Firestore へ user メッセージ保存 → OpenAI 呼出 → assistant 保存 → レスポンス返却
- 出力: `{ messageId, threadId, answer, usage: {promptTokens, completionTokens} }`
- エラー: `INVALID_ARGUMENT`, `PERMISSION_DENIED`, `RESOURCE_EXHAUSTED`, `INTERNAL`

### 8.2 `createThread`（任意）
- 入力: `{ uid, title? }` → 初回送信時に自動作成でもよい

---

## 9. Flutter ディレクトリ構成（例）
```
lib/
 ├─ presentation/
 │   ├─ pages/
 │   │   └─ chat_page.dart
 │   ├─ widgets/
 │   └─ viewmodels/ (riverpod or bloc)
 │       └─ chat_view_model.dart
 ├─ application/
 │   ├─ usecases/
 │   │   ├─ login_with_google.dart
 │   │   ├─ send_chat_message.dart
 │   │   └─ load_chat_history.dart
 │   └─ dto/
 ├─ domain/
 │   ├─ entities/
 │   │   ├─ user.dart
 │   │   └─ chat_message.dart
 │   ├─ repositories/
 │   │   ├─ user_repository.dart
 │   │   └─ chat_repository.dart
 │   └─ value_objects/
 │       ├─ message_text.dart
 │       └─ created_at.dart
 ├─ infrastructure/
 │   ├─ firebase/
 │   │   ├─ user_repository_impl.dart
 │   │   ├─ chat_repository_impl.dart
 │   │   └─ firebase_service.dart
 │   ├─ api/
 │   │   └─ chatgpt_api.dart
 │   └─ mapper/
 ├─ core/
 │   ├─ error/
 │   ├─ exception/
 │   └─ logger.dart
 └─ main.dart
```

---

## 10. エラーハンドリング/リトライ方針
- ネットワーク系は指数バックオフ（最大 3 回）
- OpenAI エラーは種別別メッセージ（RateLimit/Timeout/Server error）
- Firestore 書込失敗はローカルキュー→再送（任意）

---

## 11. 観測性・ログ・監査
- Functions: `info/warn/error` ログ、リクエストID紐付け
- 指標: リクエスト数、エラー率、P95、トークン消費
- 監査: 重要操作（削除など）が発生したら監査ログ（将来）

---

## 12. セキュリティ・プライバシー
- OpenAI API キーは Functions の環境変数で管理、Secret Manager を推奨
- 最小権限の Firebase ルール
- PII 最小化、プライバシーポリシーと利用規約の用意
- テスト用\/審査用の固定データとアカウントを準備

---

## 13. 受入基準（抜粋）
- [ ] 未ログイン時はログイン画面のみ
- [ ] ログイン→入力→送信→応答→履歴保存が一連で成功
- [ ] Firestore でユーザー分離が担保されている
- [ ] 連続 50 回の送受信でクラッシュなし
- [ ] P95 応答 < 5s（モバイル回線考慮）

---

## 14. リスクと対応
- OpenAI レート制限／コスト: レート制限＆1日上限、軽量モデル選択
- ストア審査遅延: 早期にメタデータ・プライバシー開示を整備
- データ漏えい: ルール堅牢化／権限テストの自動化

---

## 15. スケジュール（例）
- W1: 設計確定／Firebase プロジェクト作成／骨組み
- W2: Auth & Firestore 実装／Functions プロト
- W3: UI 結合／ローディング・エラー UX
- W4: テスト／ストア提出資材準備
- W5: ストア申請・修正対応

---

# 付録A. 詳細設計

## A-1. UI 仕様（MVP）
- 画面1: AuthGate（未ログイン→Google ボタン、ログイン済→Chat）
- 画面2: Chat 画面
  - テキスト入力（最大 2000 文字／カウンタ）
  - 送信ボタン（送信中はスピナー）
  - メッセージリスト（自分右寄せ、AI 左寄せ、時刻）
  - 無限スクロール（任意）

## A-2. ステート管理
- Riverpod or Bloc 推奨
- 状態: `authState`, `chatState{messages, loading, error}`

## A-3. UseCase 詳細
- `loginWithGoogle()` → Firebase Auth
- `sendChatMessage(text, threadId?)`
  - バリデーション
  - `ChatRepository.saveUserMessage()`
  - `Functions.sendChat()`
  - `ChatRepository.saveAssistantMessage()`
- `loadChatHistory(threadId, limit, cursor)` → Firestore クエリ

## A-4. Repository IF
- `UserRepository.getCurrent()`
- `ChatRepository.streamMessages(threadId)`
- `ChatRepository.saveUserMessage(m)`
- `ChatRepository.saveAssistantMessage(m)`

## A-5. Firestore ルール（例・擬似）
- `allow read, write: if request.auth != null && resource.data.uid == request.auth.uid;`
- 構文・詳細は実プロジェクトで調整

## A-6. Functions 実装方針
- Runtime: Node.js 20 or Python（Node 推奨）
- Callable: `sendChat`
- Env: `OPENAI_API_KEY`（Secret Manager）、`MODEL= gpt-4o-mini` など
- レート制限: `uid` 単位で 1min あたり N 回
- ログ: `uid`, `threadId`, `usage`

## A-7. OpenAI 呼び出しポリシー
- システムプロンプト（簡易）を固定
- 直近 N 件の履歴をコンテキストとして送信（トークン上限内）
- 失敗時は 429/5xx をリトライ（最大 2）

## A-8. テレメトリ
- Cloud Logging、Error Reporting、（任意）BigQuery Export

---

# 付録B. 人間が行う設定・手順（チェックリスト）

## B-1. Firebase プロジェクト準備
- [ ] Firebase Console で新規プロジェクト作成（dev/stg/prod を推奨）
- [ ] Authentication → サインイン方法 → Google を有効化
- [ ] Firestore を本番モードで作成（ルールは dev で緩め→本番で締める）
- [ ] Cloud Functions 有効化（課金有効化が必要）
- [ ] Firebase Hosting（Web 対応する場合）
- [ ] Secret Manager で `OPENAI_API_KEY` 登録

## B-2. OAuth 同意画面（Google Cloud Console）
- [ ] 外部/内部の選択（一般提供なら外部）
- [ ] スコープ最小化（email, profile）
- [ ] テストユーザー登録（審査前）
- [ ] プライバシーポリシー URL／利用規約 URL を準備

## B-3. Flutter プロジェクト設定
- [ ] `flutterfire configure` で iOS/Android/Web を登録
- [ ] iOS: `GoogleService-Info.plist` を `Runner/` に配置
- [ ] Android: `google-services.json` を `app/` に配置
- [ ] Android `build.gradle` と `app/build.gradle` の Google Services plugin 適用
- [ ] iOS `Info.plist` に `REVERSED_CLIENT_ID` を URL Types として追加（Google Sign-In 必須）
- [ ] iOS `Capabilities` → Keychain Sharing を有効化（必要に応じ）
- [ ] Android: SHA-1/SHA-256 証明書フィンガープリントを Firebase に登録（Google Sign-In 用）

## B-4. Firestore ルール＆インデックス
- [ ] ルールをデプロイ（`firebase deploy --only firestore:rules`）
- [ ] 必要インデックスを作成（コンソールの提案に従う）

## B-5. Cloud Functions デプロイ
- [ ] Node.js 20 プロジェクト初期化（`firebase init functions`）
- [ ] `.env` は使わず Secret Manager 経由
- [ ] `sendChat` 実装→`firebase deploy --only functions`
- [ ] CORS/Callable 設定確認

## B-6. OpenAI 側
- [ ] API キー発行（組織/プロジェクト）
- [ ] 利用上限やレートの確認
- [ ] モデル選定（コスト/速度のバランス）

## B-7. iOS 配布準備（App Store）
- [ ] Apple Developer Program 加入
- [ ] Bundle ID 作成
- [ ] App Store Connect でアプリ登録（名前、サブタイトル、カテゴリ、年齢区分）
- [ ] プライバシー（データの取扱い）入力：収集するデータ（識別子、使用データ、診断等）
- [ ] サインイン with Google の URL Scheme 設定／Sign-in 画面のスクショ用意
- [ ] 審査用テストアカウントを記載（必要な場合）
- [ ] Xcode でビルド／アーカイブ／TestFlight 配布→審査提出
- [ ] 「第三者サービス（OpenAI）利用」説明、外部通信の理由、アカウントが必要な理由をメタデータに明記

## B-8. Android 配布準備（Google Play）
- [ ] Google Play Console でアプリ登録
- [ ] パッケージ名設定、サイン鍵（App Signing）
- [ ] データセーフティフォーム入力（収集/共有/セキュリティ対策）
- [ ] コンテンツレーティング、ターゲット API レベル要件を満たす
- [ ] Google サインインの設定スクショ、プライバシーポリシー URL を登録
- [ ] 内部テスト→公開テスト→本番ロールアウト

## B-9. QA/検証
- [ ] デバイス: iPhone（最新/1世代前）、Android（Pixel系）で動作確認
- [ ] ネットワーク制限（3G/ロス）下の体感速度
- [ ] ログイン⇄ログアウト、エッジケース（テキスト空、超長文）
- [ ] 連続送信 50 回の安定性

## B-10. 運用
- [ ] エラー通知（Error Reporting）
- [ ] 月間コスト監視（Functions/Firestore/OpenAI）
- [ ] レートや上限の調整
- [ ] 利用規約／プライバシーの掲出・更新

---

# 付録C. テスト観点（例）
- 単体: UseCase、Repository、Functions の入出力
- 結合: 送信→応答→保存→再表示
- E2E: 新規ユーザー登録から会話まで
- 負荷: 同時 50 リクエストでの P95
- セキュリティ: 他ユーザーのデータ参照不可、ルールバイパス不可

---

# 付録D. 将来拡張の設計フック
- モデル切替（Domain に `ModelId` VO 追加）
- 会話検索（`messages(text)` に全文検索導入 or 外部検索）
- チーム共有（`workspaceId` 付与）
- 利用課金（Stripe + Cloud Functions + Firestore `usage` 集計）

---

## 最後に
この文書は **AIが作成した初稿** です。実装前に、組織の開発規約・法務・セキュリティレビューにかけた上で調整してください。必要であれば **コード雛形・README・Mermaid 図の追加** もすぐに用意します。

