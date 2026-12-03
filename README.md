# dotfiles

nix-darwin + home-manager で管理する macOS 環境。

Nix の役割は「パッケージの導入」「`config/` へのシンボリックリンク」「テーマ色から生成する少数の設定ファイル」の 3 つだけ。
各ツールの設定はネイティブ形式のまま `config/` に置いてあり、Nix を読まなくても理解できる。

## 構成

| パス                   | 役割                                                                                                  |
| ---------------------- | ----------------------------------------------------------------------------------------------------- |
| `config/`              | 各ツールの設定。`~/.config/*` へ直リンクされ、**編集は即反映** (rebuild 不要)                         |
| `bin/`                 | `~/.local/bin` へリンクされるスクリプト                                                               |
| `claude/`              | Claude Code のグローバル設定。`~/.claude/` へリンク ([設定メモ](docs/claude/recommended-settings.md)) |
| `flake.nix`            | エントリポイント。構成は `mac` の 1 つ (仕事用・個人用で共通)                                         |
| `modules/identity.nix` | ユーザー名とリポジトリの場所                                                                          |
| `darwin/default.nix`   | macOS 本体の設定 (キーリピート, Dock, Touch ID sudo など)                                             |
| `darwin/homebrew.nix`  | GUI アプリ (cask) と、nix で扱えない/扱いにくいものだけ                                               |
| `home/packages.nix`    | CLI パッケージ一覧 (nixpkgs)                                                                          |
| `home/links.nix`       | `config/` 等への直リンク一覧                                                                          |
| `home/theme.nix`       | テーマ色の単一ソース。fzf / Neovim / Claude Code のテーマ / Ghostty の色を生成                        |
| `home/colima.nix`      | colima (Docker ランタイム) のログイン時自動起動                                                       |
| `home/mise.nix`        | mise と、rebuild 時の `mise install`                                                                  |

マシン固有の設定 (仕事用 git identity) だけはリポジトリ管理外で、`config/git/local.gitconfig` (gitignore) に置く。
詳細は [Git User Switching](docs/git/user-switching.md)。

## 初回セットアップ

新しい Mac (Apple Silicon) に入れる手順。

1. [Determinate Nix](https://docs.determinate.systems/determinate-nix/) を macOS 用インストーラで入れる
   (Nix 本体の管理は Determinate に任せている。`darwin/default.nix` の `nix.enable = false`)
2. [Homebrew](https://brew.sh) を入れる (nix-darwin は cask の同期だけを行い、Homebrew 本体は入れない)
3. このリポジトリを `~/ghq/github.com/hforever11/dotfiles` に clone する。
   ユーザー名か置き場所が違うときは `modules/identity.nix` を直す
4. 初回だけ `darwin-rebuild` がまだ無いので、`nix run` 経由で適用する

   ```sh
   cd ~/ghq/github.com/hforever11/dotfiles
   sudo nix run nix-darwin/master#darwin-rebuild -- switch --flake .#mac
   ```

   ターミナルを開き直すと、以降は `rebuild` で反映できる。既存のファイルと衝突したものは `.pre-nix` を付けて退避される

5. Nix の外にあるものを手で設定する
   - 仕事用 Mac だけ: 仕事用の git identity ([Git User Switching](docs/git/user-switching.md))
   - `~/.ssh/config` と SSH 鍵 (リポジトリの管理外)
   - 1Password の 設定 > 開発者 > CLI と連携
   - Raycast ([Raycast 基本ガイド](docs/raycast/basics.md))
   - Claude Code 本体 ([公式の手順](https://code.claude.com/docs/en/setup)。設定は `claude/` からリンクされる)

## Usage

```sh
# 設定ファイルの編集 → 保存するだけ (直リンク)
nvim config/nvim/init.lua

# パッケージ追加・テーマ変更 → rebuild
rebuild   # = sudo darwin-rebuild switch --flake ~/ghq/github.com/hforever11/dotfiles#mac

# nixpkgs を更新
nix flake update && rebuild

# 前世代に戻す
sudo darwin-rebuild --rollback
```

## Docs

- [Docs Index](docs/README.md)
- [Nix 運用メモ](docs/nix.md)
- [Neovim Docs](docs/nvim/README.md)
