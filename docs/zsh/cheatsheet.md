# Zsh Cheatsheet

シェルのキーバインド・関数・エイリアス・略語のまとめ。定義は `config/zsh/.zshrc` と
`config/zsh-abbr/user-abbreviations` にある。

## キーバインド

| キー            | 説明                                                            |
| --------------- | --------------------------------------------------------------- |
| `Ctrl+g`        | ghq + fzf でリポジトリを選択して cd                             |
| `Ctrl+t`        | ghq + fzf でリポジトリの herdr workspace を作成/フォーカス      |
| `Ctrl+r`        | fzf: コマンド履歴を fuzzy 検索                                  |
| `Ctrl+o`        | fzf でファイルを選んでコマンドラインに挿入（`fzf-file-widget`） |
| `Ctrl+x Ctrl+l` | 画面クリア（herdr の中だけ）                                    |

`Ctrl+t` は既存 workspace があれば focus、無ければ作成する。詳細は [herdr Commands](../herdr/COMMANDS.md) 参照。

`Ctrl+o` は fzf 標準のファイル挿入ウィジェット。`Ctrl+t` を ghq に割り当てているため
`Ctrl+o` へ退避している。プレビューは bat（ディレクトリは eza ツリー）。

herdr の中では `Ctrl+h/j/k/l` をペイン移動が先に取るので、`Ctrl+l` の画面クリアは `Ctrl+x Ctrl+l` で行う。

それ以外は zsh 標準の emacs キーバインド（`bindkey -e`）のまま。ただし標準では `Ctrl+t` が文字の入れ替え、
`Ctrl+g` が入力の取り消しなので、上の割り当てでどちらも使えなくなっている。

## fzf コマンド

入力して実行する fzf ベースの関数。

| コマンド         | 説明                                                           |
| ---------------- | -------------------------------------------------------------- |
| `rg-fzf [query]` | ripgrep の live grep（入力ごとに再検索）→ 選択行を nvim で開く |
| `gco-fzf`        | ブランチを選んで `git switch`（単発の切替は lazygit より速い） |
| `fkill`          | プロセスを選んで kill（`Tab` で複数選択、SIGTERM）             |
| `pr-fzf`         | `gh pr list` から選んで `gh pr checkout`                       |

`rg-fzf` のプレビューは該当行をハイライト表示。`gco-fzf` はリモート名
（`remotes/origin/…`）を自動で短縮するため、選ぶだけで追跡ブランチを作成できる。

## そのほかの関数

| コマンド                | 説明                                                                  |
| ----------------------- | --------------------------------------------------------------------- |
| `assume [プロファイル]` | granted で AWS のプロファイルを選び、そのシェルに一時認証情報を入れる |
| `rebuild`               | `darwin-rebuild switch` を実行し、入れ替わったパッケージを表示する    |
| `compdump-refresh`      | 補完のキャッシュと、各ツールの init スクリプトのキャッシュを作り直す  |

- `assume` は引数なしで呼ぶと、プロファイルを一覧から選べる。認証情報は環境変数に入るので、有効なのは実行したシェルの中だけ
- `rebuild` は切り替えの前後を `nix store diff-closures` で比べる。最後に `compdump-refresh` も呼ぶ
  （詳細は [Nix 運用メモ](../nix.md)）

## エイリアス

| エイリアス | 展開先                                      |
| ---------- | ------------------------------------------- |
| `vim`      | `nvim`                                      |
| `c`        | `clear`                                     |
| `cat`      | `bat`（シンタックスハイライト付き）         |
| `diff`     | `delta`（Git スタイルの diff）              |
| `gds`      | `git diff --delta-features="+side-by-side"` |

## 略語展開（zsh-abbr）

**Space / Enter で略語をフルコマンドに自動展開**する（fish の abbr 相当）。
例: `gs` + Space → `git status` に展開される。alias と違い実行前に展開されるので、
履歴にはフルコマンドが残り、展開後に編集もできる。

- 定義ファイル: `~/.config/zsh-abbr/user-abbreviations`（リポジトリの `config/zsh-abbr/user-abbreviations` への直リンク）
- その場で追加: `abbr add xxx="..."`（定義ファイルに追記される）
- 展開させたくないとき: `Ctrl+v` を挟んで Space（quoted-insert）

### Git

| キー   | 展開先                      |
| ------ | --------------------------- |
| `g`    | `git`                       |
| `ga`   | `git add`                   |
| `gc`   | `git commit`                |
| `gco`  | `git checkout`              |
| `gd`   | `git diff`                  |
| `gp`   | `git push`                  |
| `gl`   | `git pull`                  |
| `gs`   | `git status`                |
| `glog` | `git log --oneline --graph` |

### Docker

| キー  | 展開先                 |
| ----- | ---------------------- |
| `d`   | `docker`               |
| `dc`  | `docker compose`       |
| `dcu` | `docker compose up -d` |
| `dcd` | `docker compose down`  |
| `dps` | `docker ps`            |

### Kubernetes

| キー  | 展開先               |
| ----- | -------------------- |
| `k`   | `kubectl`            |
| `kgp` | `kubectl get pods`   |
| `kgs` | `kubectl get svc`    |
| `kgd` | `kubectl get deploy` |
| `kd`  | `kubectl describe`   |
| `kl`  | `kubectl logs`       |
| `kex` | `kubectl exec -it`   |

### ナビゲーション / 一般

| キー | 展開先                 |
| ---- | ---------------------- |
| `cd` | `z`（zoxide ジャンプ） |
| `ls` | `eza --icons --git`    |
| `ll` | `eza -l --icons --git` |

## Tab 補完（fzf-tab）

Tab を押すと zsh 標準の補完候補が **fzf で絞り込める**。
zsh の補完関数が文脈を理解するので `git switch <Tab>` のブランチ一覧、
`docker stop <Tab>` のコンテナ一覧、`kubectl logs <Tab>` の Pod 一覧などが定義なしで出る。

- kubectl の補完は nix パッケージに site-functions が同梱されないため、
  zshrc が `kubectl completion zsh` を `~/.cache/zsh/completions/_kubectl` に生成してキャッシュする
- 起動を速くするため、補完の一覧はキャッシュ（`~/.cache/zsh/zcompdump`）を信頼して読む。
  新しく入れたツールの補完は自動では拾われない
- 補完が古い/おかしいとき、ツールを入れ替えたときは `compdump-refresh` を呼ぶ（`rebuild` は自動で呼ぶ）

## ツール連携

| ツール                    | 役割                                                             |
| ------------------------- | ---------------------------------------------------------------- |
| `sheldon`                 | Zsh プラグインマネージャ                                         |
| `zsh-abbr`                | 略語展開（Space/Enter）                                          |
| `fzf-tab`                 | Tab 補完の fzf UI 化                                             |
| `zsh-autosuggestions`     | 履歴から続きの候補を薄く表示する                                 |
| `zsh-syntax-highlighting` | 入力中のコマンドに色を付ける                                     |
| `zsh-completions`         | 補完関数の追加                                                   |
| `mise`                    | ランタイム管理（node/npm, python, go, rust, deno, uv, opentofu） |
| `direnv`                  | ディレクトリごとの環境変数（`.envrc`）                           |
| `fzf`                     | fuzzy finder（`Ctrl+r` 履歴 / `Ctrl+o` ファイル挿入）            |
| `starship`                | プロンプト                                                       |
| `zoxide`                  | スマート cd（`z` コマンド）                                      |
