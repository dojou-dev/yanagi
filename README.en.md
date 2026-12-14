# yanagi

[日本語](README.md)

Yanagi is a Japanese input method for Apple Silicon Macs running macOS 15 or later. It sends readings to dojou and displays the conversion candidates it receives.

Conversion uses dojou’s Common Conversion API. The settings window shows the preferences and history controls supported by the engine selected in dojou.

## Typing and conversion

- Choose candidates while keeping keyboard focus in the app you are typing in. You can adjust the candidate font size in settings.
- During composition, use `F6` for hiragana, `F7` for full-width katakana, `F8` for half-width katakana, `F9` for full-width alphanumerics, and `F10` for half-width alphanumerics. Behavior depends on the conversion engine and its settings.
- Set `live_conversion = true` under `[engines.mozc]` in dojou’s `config.toml` and restart dojou to see converted text as you type without pressing Space. This setting is off by default.
- Type `:` followed by an English keyword to search for emoji. Press Tab immediately after `:` to browse the full list, with recently used emoji first.

### English input and Auto Spacing

Press `Shift + Space` to commit the current text and switch between Japanese and English. Switching adds no space. In English mode, Yanagi handles input locally. Space inserts a space, Enter commits without leaving English mode, and Esc cancels uncommitted English text. When the client deactivates Yanagi, it commits pending English text and resets to Japanese.

Auto Spacing is off by default. Enable it in Settings to add spaces between Japanese and ASCII letters or digits and before supported units in either mode. For example, `CPU使用率は95%です。` becomes `CPU 使用率は 95% です。`, and `メモリは16GBです。` becomes `メモリは 16 GB です。`.

When the preceding character is unavailable (including Word, Excel, PowerPoint, Evernote, and documents over 1,000 UTF-16 code units), spacing applies only within the current commit. Commit numbers and their units together.

## Install

1. Install dojou with `brew install dojou-dev/tap/dojou`. For conversion with the default Mozc engine, follow the [Mozc Server setup instructions](https://github.com/dojou-dev/mozc-server-macos/blob/main/README.en.md) to install and start it separately. Run `brew services start dojou` as your login user.
2. Install Yanagi with `brew install --cask dojou-dev/tap/yanagi`, or extract Yanagi.zip from [Releases](https://github.com/dojou-dev/yanagi/releases) into `~/Library/Input Methods/`.
3. Run `open "$HOME/Library/Input Methods/Yanagi.app"` as the logged-in user to register the input source. If quarantine blocks the ad-hoc signed app, verify the download against SHA256SUMS from the release, run `xattr -dr com.apple.quarantine "$HOME/Library/Input Methods/Yanagi.app"`, then open it again. Substitute the actual path if you customized the destination.
4. Log out and back in, then select “Hiragana (Yanagi)” in the input menu.

Update with `brew upgrade --cask dojou-dev/tap/yanagi`. Log out and back in if the previous version is still running.

dojou writes all default settings at startup if the file is missing. It uses `$XDG_CONFIG_HOME/dojou/config.toml` from the daemon’s environment, with `~/Library/Application Support/dojou/config.toml` as the macOS default. After editing, run `brew services restart dojou`. When upgrading from Yanagi v0.4.1 or earlier, update and restart both Yanagi and dojou together.

## User dictionary

Manage additional dictionaries with `dojou dict`. The Mozc engine also uses its existing user dictionary.

## Uninstall

For cask installations, switch to another input source and run `brew uninstall --cask dojou-dev/tap/yanagi`. Log out and back in if Yanagi still appears in the input menu.

For manual installations, use “Uninstall Yanagi.app” or `scripts/uninstall-ime.sh` to remove Yanagi. The external Mozc service, dictionary, learning data, and settings stay in place. Pass `--system` to the script for a system-wide installation.

## Performance targets

- Candidate window paint after a keystroke within 16 ms, with a ceiling of 50 ms.
- Typical resident memory of 150 MB or less for Yanagi and the external Mozc Server.
- First paint within 300 ms of the first keystroke after login.

## Build from source

With Swift 6.2 or later and Homebrew installed, run these commands from the repository root.

```sh
./scripts/fetch-emoji-annotations.sh
./scripts/install-ime.sh
```

Log out and back in, select “Hiragana (Yanagi)” in TextEdit, type a reading, and press Space to check conversion.
With live conversion enabled in dojou, type `watashihatoukeigaku` without pressing Space. The converted text should appear as you type.

## License

Apache License 2.0. Yanagi retains nagi's copyright notices and credits. [LICENSE](LICENSE) · [nagi](https://github.com/nv-leo/nagi)
