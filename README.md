# StatsKun

CPU / GPU / Mem の使用率を 1 つのメニューバーアイコンで表示する
macOS 常駐アプリ（Stats ライク）。

## 機能

- メニューバー常駐（Dock に出さない）
- 1 つのアイコンに CPU / GPU / Mem の 3 本バーをリアルタイム表示
- アイコンクリックで詳細popover（％とメモリー GB 表示）
- Launch at Login（ログイン時起動）対応
- GitHub Releases を使った自動アップデート（他の kun アプリと共通の kunkit `KunUpdateKit` / `SelfUpdater`）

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

ビルドは SwiftPM（`swift build`）で行い、依存の kunkit は Package.swift で取得します。

## アップデート

起動時・6 時間ごと・スリープ復帰時に GitHub API の `/releases/latest` を確認し、
新しいバージョンがあればメニューに「Update to vX.Y.Z…」を表示します。
更新はリリースの `StatsKun.zip` をダウンロードして `.app` を入れ替え、再起動します。

## GPU 計測

GPU 使用率は IOKit のプライベート API
`IOKitPerformanceStatistics` を Swift の ObjC ランタイム経由で
取得しています（Apple の SDK ヘッダに公開されていないため）。

## 制限事項

- GPU 計測は Apple シリコンのみで動作します
