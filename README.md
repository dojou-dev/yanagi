# yanagi

[English](README.en.md)

Yanagi は Apple Silicon Mac（macOS 15 以降）向けの日本語入力アプリです。入力した読みを dojou に送り、返ってきた変換候補を表示します。

変換には dojou の Common Conversion API を使います。設定画面では、dojou で選択したエンジンが対応する変換設定と学習履歴を管理できます。

## 入力と変換

- 入力中のアプリで文章を編集しながら変換候補を選べます。候補の文字サイズは設定で変更できます。
- 未確定の文字列を変換するには、`F6`（ひらがな）、`F7`（全角カタカナ）、`F8`（半角カタカナ）、`F9`（全角英数字）、`F10`（半角英数字）を使います。動作は変換エンジンの設定によって異なります。
- dojou の `config.toml` で `[engines.mozc]` の `live_conversion` を `true` にして dojou を再起動すると、Space を押さなくても入力中に変換結果が表示されます。既定はオフです。
- `:` に続けて英語のキーワードを入力すると、絵文字を検索できます。`:` の直後に Tab を押すと絵文字の一覧が開き、最近使った絵文字が先頭に並びます。

### 英語入力と Auto Spacing

`Shift + Space` で入力中の文字を確定し、日本語と英語を切り替えます。切り替え自体では空白を入力しません。英語は Yanagi 内で編集でき、Space で半角スペースを入力できます。Enter で確定して英語入力を続け、Esc で未確定の英語を取り消せます。入力先が Yanagi を非アクティブにすると未確定の英語を確定し、日本語に戻ります。

設定の「Auto Spacing」（既定はオフ）は日本語・英語のどちらでも使えます。オンにすると確定時に和文と半角英数字の間や、数値と対応する単位の間に半角スペースを入れます。例えば `CPU使用率は95%です。` は `CPU 使用率は 95% です。`、`メモリは16GBです。` は `メモリは 16 GB です。` になります。

直前の文字を取得できない場合（Word、Excel、PowerPoint、Evernote、文書が 1,000 UTF-16 コード単位を超える場合など）は、今回確定する文字列の中だけを整形します。数値と単位はまとめて確定してください。

## インストール

1. `brew install dojou-dev/tap/dojou` で dojou をインストールします。既定の Mozc で変換する場合は、[Mozc Server の手順](https://github.com/dojou-dev/mozc-server-macos#readme) に従って別途起動します。ログインユーザーで `brew services start dojou` を実行します。
2. `brew install --cask dojou-dev/tap/yanagi` を使うか、[Releases](https://github.com/dojou-dev/yanagi/releases) の Yanagi.zip を展開して Yanagi.app を `~/Library/Input Methods/` に配置します。
3. ログイン中のユーザーで `open "$HOME/Library/Input Methods/Yanagi.app"` を実行して入力ソースを登録します。アドホック署名のため隔離属性で起動できない場合は、配布元と SHA256SUMS を確認し、`xattr -dr com.apple.quarantine "$HOME/Library/Input Methods/Yanagi.app"` を実行してから再度開きます。配置先を変更した場合はそのパスを指定してください。
4. ログアウトして再ログインし、入力メニューで「Hiragana (Yanagi)」を選びます。

Cask の更新には `brew upgrade --cask dojou-dev/tap/yanagi` を使います。更新前のプロセスが残る場合は再ログインしてください。

dojou は起動時に設定ファイルがなければ全項目の既定値を書き出します。保存先は dojou の起動環境の `$XDG_CONFIG_HOME/dojou/config.toml`、macOS の既定は `~/Library/Application Support/dojou/config.toml` です。編集後は `brew services restart dojou` で反映します。v0.4.1 以前からの更新では、Yanagi と dojou を一緒に更新し、両方を再起動してください。

## ユーザー辞書

追加辞書は `dojou dict` で管理します。Mozc 利用時は既存のユーザー辞書も変換に使われます。

## アンインストール

Cask 版は別の入力ソースに切り替えてから `brew uninstall --cask dojou-dev/tap/yanagi` で削除します。入力メニューに残る場合は再ログインしてください。

手動インストールの場合は「Uninstall Yanagi.app」または `scripts/uninstall-ime.sh` で Yanagi を削除できます。外部の Mozc Server とユーザー辞書、学習データ、設定は保持されます。システム全体にインストールした場合は、スクリプトに `--system` を指定してください。

## パフォーマンス目標

- キー入力から候補ウィンドウの描画まで、目標 16 ms 以内、上限 50 ms。
- アプリと外部 Mozc Server の常駐メモリは通常 150 MB 以下。
- ログイン後の最初のキー入力から初回描画まで 300 ms 以内。

## ソースからのビルド

Swift 6.2 以降と Homebrew を用意し、リポジトリのルートで実行します。

```sh
./scripts/fetch-emoji-annotations.sh
./scripts/install-ime.sh
```

再ログイン後、テキストエディットで「Hiragana (Yanagi)」を選び、読みを入力してスペースキーで変換を確認します。
ライブ変換を確認するには、dojou でライブ変換を有効にして再起動し、Space を押さずに「わたしはとうけいがく」と入力して、変換結果が表示されることを確かめます。

## ライセンス

Apache License 2.0。nagi の著作権表示とクレジットを継承します。 [LICENSE](LICENSE) · [nagi](https://github.com/nv-leo/nagi)
