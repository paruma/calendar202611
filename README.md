# Task Calendar

1日の時間軸をドラッグして予定を組める、Tauri 製の Windows アプリです。予定をつかんで移動したり、上下の端をドラッグして時間を調整したりできます。

**[Windows x64 版をダウンロード](https://github.com/paruma/calendar202611/releases/latest/download/task-calendar-windows-x64.zip)**　｜　[ブラウザで試す](https://paruma.github.io/calendar202611/)　｜　[設計図と設計判断を読む](https://paruma.github.io/calendar202611/ael/)

## Windows 版

ZIP を展開し、`task-calendar.exe` を実行してください。WebView2 ランタイムが必要です。[リリース一覧](https://github.com/paruma/calendar202611/releases) から SHA-256 チェックサムも取得できます。

予定と設定はアプリ専用の localStorage に保存します。Chrome との同期や自動移行はありません。右クリックから **常に最前面に表示** を切り替えると、次回起動時にも設定を復元します。再度起動すると既存のウィンドウを表示します。閉じると終了します。

## Web 版

[ブラウザで開く](https://paruma.github.io/calendar202611/)と、今日の現在時刻付近が表示されます。空いている時間帯をドラッグし、タイトルを入力して Enter を押してみてください。

予定はブラウザの `localStorage` に保存します。[index.html](index.html) をローカルで直接開くこともできます。公開ページ、ローカルファイル、Windows 版の保存先はそれぞれ独立しています。

## 表示と時間の単位を変更する

時間軸を右クリックし、**設定** を開きます。1時間の高さは40〜600px（初期値80px）、マウス操作の単位は1・5・10・15分（初期値15分）から選べます。設定は Web 版と Windows 版それぞれの `localStorage` に保存します。

時刻欄には常に1分単位で入力できます。単位を変更しても既存の予定の時刻は変わりません。移動と伸縮は元の時刻を基準に、選んだ分数ずつ行います。短い予定もつかめるよう、表示の高さは最低18pxです。

## 予定を操作する

| 操作 | 結果 |
| --- | --- |
| 日付の左右の矢印をクリック | 前日・翌日を表示 |
| 空白をドラッグ | 設定した単位で時間帯を選択 |
| 空白をクリック | 60分の予定を作成。23時以降は23時から24時まで |
| 予定の右側に残る空白をドラッグ | 同じ時間帯に別の予定を追加 |
| ドラッグ中に表示領域の上下端に近づける | 端に近いほど速く自動スクロール |
| 予定の中央をドラッグ | 長さを保ったまま移動 |
| 予定の上端・下端をドラッグ | 開始・終了時刻を変更 |
| 予定をクリック | タイトルと時刻の編集、削除 |
| 予定を右クリック | 削除と設定のメニューを表示 |
| Ctrl+Z | 表示中の日の直前の変更を取り消す |
| Ctrl+Y | 取り消した変更をやり直す |
| Esc | 入力やドラッグを取り消す |

ポップアップでタイトルと時刻を入力し、Enter で保存します。時刻は `09:15` の形式で入力します。終了時刻には `24:00` も使えます。

ドラッグ中は予定の幅と左右の位置が変わりません。マウスを離すと、重なった予定が横に並びます。

取り消し履歴は日付ごとに保持し、ページを再読み込みすると消えます。別のタブで同じ日を変更した場合も、その日の履歴を破棄します。文字の入力中は Ctrl+Z と Ctrl+Y が入力欄に作用します。

## 開発時の確認

Node.js と pnpm のある環境で実行します。

```sh
pnpm install --frozen-lockfile
pnpm exec playwright install chromium
pnpm run check
pnpm run check:ael
pnpm test
```

設計判断と Tauri 版の要件は [.ael/system.k](.ael/system.k) にあります。`pnpm exec ael --no-daemon inspect index.html` で関連仕様を参照できます。AEL は HTML とテストファイルへの参照を検査します。ブラウザでの動作は `pnpm test` で確認します。

Windows の Rust MSVC 環境で次のコマンドを実行すると、`windows-app` に実行ファイルを生成します。配布用の最適化を有効にするには `-Release` を追加します。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\windows.ps1 -Test -Run
```

## 配布

[Windows build](https://github.com/paruma/calendar202611/actions/workflows/windows.yml) は main への push とプルリクエストで Windows x64 版をビルドします。配布時は package.json、Cargo.toml、tauri.conf.json のバージョンを揃え、同じ番号のタグ（例 `0.1.0`）を push します。テストとビルドが成功すると、GitHub Releases に ZIP と SHA256SUMS.txt が公開されます。

## 名前付きパイプでの操作

起動中のみ、同じ Windows ユーザーから `\\.\pipe\paruma.calendar202611.<Windows ユーザー SID>` に接続できます。1接続で UTF-8 の JSON を1行ずつ送受信します。要求は改行を含めて64 KiB 以内です。応答の `ok` が真なら `result`、偽なら `error` を確認します。応答が失われた場合は再送の前に `get` で保存結果を確認してください。

```json
{"op":"batch","date":"2027-01-15","changes":[{"op":"add","title":"資料を読む","start":540,"end":600},{"op":"add","title":"打ち合わせ","start":600,"end":630}]}
```

時刻は当日0時からの分数です。日付を省略すると表示中の日が対象になります。表示日は `show` で変更します。

| op | 項目と動作 |
| --- | --- |
| get | 予定一覧、表示日、設定を取得 |
| add | title、start、end で登録 |
| update | id と patch でタイトルや時間を更新 |
| remove | id を指定して削除 |
| batch | 同じ日の add、update、remove を changes 配列で指定。まとめて保存、取り消し |
| undo / redo | 指定日の手動操作と共通の履歴を操作 |
| show | date で表示日を指定 |
| settings | height（px）、interval（分）を変更 |
| window | action に pin、unpin、focus、minimize、maximize、restore、status を指定 |

接続例は [tests/windows-pipe.ps1](tests/windows-pipe.ps1) にあります。このテストは起動中のアプリに2099年12月28日の予定を一時登録し、検証後に削除します。
