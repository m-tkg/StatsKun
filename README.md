# StatsKun

CPU / GPU / Mem の使用率を 1 つのメニューバーアイコンで表示する
macOS 常駐アプリ（Stats ライク）。

## 機能

- メニューバー常駐（Dock に出さない）
- 1 つのアイコンに CPU / GPU / Mem の 3 本バーをリアルタイム表示
- アイコンクリックで詳細popover（％とメモリー GB 表示）
- Launch at Login（ログイン時起動）対応
- Sparkle による自動アップデート

## ビルドと実行

```sh
make app   # StatsKun.app を生成
make run   # 起動
make clean # ビルドキャッシュとアプリを削除
```

署名:
- CI（tag push）では Developer ID Application 証明書で署名します
  （リポジトリ secret `SIGNING_CERTIFICATE_P12_BASE64` /
  `SIGNING_CERTIFICATE_PASSWORD` / `SIGNING_IDENTITY` を設定してください）
- ローカルでは証明書が無い環境で `make app AD_HOC=1` を使ってください

Sparkle 2.10.1 は `Vendor/Sparkle.framework` に同梱しており、
ビルド時にアプリバンドルへ埋め込まれます。

アップデートフィードは Info.plist の `SUFeedURL`
（GitHub Releases の Atom フィード）から取得します。

## GPU 計測

GPU 使用率は IOKit のプライベート API
`IOKitPerformanceStatistics` を Swift の ObjC ランタイム経由で
取得しています（Apple の SDK ヘッダに公開されていないため）。

## Sparkle アップデート設定

- 本番リリースでは `generate_keys` で EdDSA 公開鍵を発行し、
  `SUUpdatePublicKey` を Info.plist に設定してください
  （現在は検証をスキップするため `SUValidateUpdates = false` 設定）。
- 配信には `bin/generate_appcast` を使うと楽です。

## 制限事項

- GPU 計測は Apple シリコンのみで動作します
