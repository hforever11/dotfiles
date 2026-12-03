# Claude Code 設定メモ

グローバル設定 (`~/.claude/`) の現状と、その設計意図。

## どこに何があるか

すべて `claude/` に置き、`~/.claude/` の同名パスへ直リンクしている (`home/links.nix`)。

| ファイル | 内容 |
|---|---|
| `settings.json` | モデル / 権限 / hook / statusline / プラグインなど (下記) |
| `CLAUDE.md` | 全プロジェクト共通の指示 (「日本語で話して下さい。」のみ) |
| `keybindings.json` | `shift+enter` で改行、`ctrl+j` 無効 |
| `statusline.sh` | statusline 本体 (下記) |
| `hooks/guard.sh` | Bash/Read 前の誤操作ガード (下記) |
| `hooks/format.sh` | Edit/Write 後の formatter (下記) |
| `skills/commit/` | `/commit` スキル |

`~/.claude` はセッション履歴などのランタイム状態を含むため、ディレクトリごとはリンクしない。
`settings.json` は Claude Code 自身も書き換える (権限の許可, `/effort` の既定値, プラグインの有効化など)。
リンクは保たれたままリンク先 (リポジトリのファイル) が更新されるので、変更は git の差分として現れる
(2 段のシンボリックリンク越しでも保たれることを v2.1.283 で確認)。
Claude Code が同期する組織スキルは `claude/skills/synced/` に書かれるので gitignore している。

## `settings.json` の中身

- `modelSettings`: Opus 5.5 は `effortLevel: xhigh`。全体の既定は `effortLevel: high`
- `enabledPlugins`: pyright / lua / typescript / rust-analyzer / gopls の LSP, context7, skill-creator,
  yomiyasu (日本語の推敲。[yomiyasu.md](yomiyasu.md)),
  security-guidance (Claude が書いたコードのセキュリティレビュー。下記)
- `extraKnownMarketplaces`: yomiyasu
- `env`: `BASH_DEFAULT_TIMEOUT_MS=180000` (3 分), `BASH_MAX_OUTPUT_LENGTH=30000` (context 消費抑制)
- `attribution`: commit / PR とも空 (Co-Authored-By を付けない)
- `env` の `AWS_*`: Claude の環境から AWS の認証情報を外す (下記の guard.sh の節)
- `hooks.PreToolUse`: Bash/Read/Grep/Edit/Write の前に `~/.claude/hooks/guard.sh` (下記)
- `hooks.PostToolUse`: Edit/Write 後に `~/.claude/hooks/format.sh` (下記)
- `statusLine`: `~/.claude/statusline.sh` (下記)
- `theme: custom:dotfiles` (`home/theme.nix` が生成する `~/.claude/themes/dotfiles.json`) / `tui: fullscreen` / `skipWorkflowUsageWarning: true`

## `permissions` の方針

- `defaultMode` は未設定。allow に無い Bash は承認を通る
- `allow` は **読み取り専用のサブコマンドだけ** (git status/diff/log…, gh の view/list, ls, rg, brew list, mise ls,
  nix search/eval/flake show/path-info, `nix build --dry-run`, `nixfmt --check` など)。
  `Bash(git:*)` のような広いワイルドカードや、実行系オプションを持つ `find` / `fd` / `gh api` は入れない
- `deny` は置かない。誤操作ガードは hook の `guard.sh` に書く (下記)

**仕事用 Mac では `permissions` が効かない。** 組織が配る設定 (`~/.claude/remote-settings.json`) に
`allowManagedPermissionRulesOnly: true` があり、ユーザー・プロジェクトの allow / deny / ask は丸ごと無視される
(2026-12-03 に、deny に入れていた `git branch -d` が止まらず実行されることを確認)。
そのため上の `allow` が働くのは個人用 Mac だけで、仕事用 Mac では読み取り専用のコマンドも承認か auto mode の判定を通る。
hook は同じ設定で制限されていないので、両方の Mac で止めたいものは hook に書く。

## hook: `guard.sh`

Bash / Read / Grep / Edit / Write の前に走り、次のものを止める (exit 2。理由は Claude に渡る)。

| 対象 | 例 |
|---|---|
| 取り返しのつかない操作 | `rm -r`, `sudo rm`, `git push --force` 系, `git reset --hard`, `git branch -d/-D`, `git clean -f`, `dd if=`, `mkfs`, `chmod -R 777`, `brew uninstall`, `brew cleanup --prune` |
| AWS の API | `aws` / `e1s` / `granted` / `assume` (`source assume` も含む)。Claude からは呼ばず、ユーザーが実行する |
| マシン固有の git identity | `*local.gitconfig` を対象にした Read / Grep / Edit / Write と、その名前を含む Bash コマンド |

- コマンドの先頭位置 (行頭か `;` `&` `|` `$(` の直後) だけを見る。`sudo` / `env` / `VAR=値` / `then` / `do` などの前置きと `/usr/bin/` のようなパスは読み飛ばす。
  `echo aws` や `rm file-r.txt` は通る
- AWS の API を呼ぶコマンドだけは守るべき決まりなので広く拾う。`(` `{` `` ` `` `!` と引用符の直後 (サブシェルや `sh -c 'aws ...'`) と、
  `xargs` / `nice` / `caffeinate` 越しも止める。そのぶん、文章の中の `(aws ...` や `"assume ...` のような書き方でも止まる
- 文字列の照合なので事故防止にはなるが、セキュリティ境界ではない。`sh -c '...'`、`find -exec`、変数に隠したコマンドは通る
- AWS は照合に頼らず、`settings.json` の `env` で認証情報そのものを Claude の環境から外している。
  `AWS_CONFIG_FILE` と `AWS_SHARED_CREDENTIALS_FILE` を `/dev/null` に向け、`AWS_ACCESS_KEY_ID` などを空にしてあるので、
  `aws` を別の形で呼んでも、`tofu plan` や SDK 経由でも認証できない。プロファイルが見えないので `e1s` と `assume` も同じ。
  自分のターミナルには影響しない
- 逆に、コミットメッセージやヒアドキュメントの本文でも、行頭や `;` の直後に同じ文字列があれば止まる。
  そのときはファイルを Write / Edit で書くか、言い回しを変える
- `jq` が無いと検査できないので、そのときは通さずに止める
- 1 回 15〜20ms (jq を 1 回起動し、照合は bash の `[[ =~ ]]` で行う)
- 対象を足すときは `guard.sh` に `deny "<理由>" "<正規表現>"` を 1 行足す

## hook: `format.sh`

Edit/Write したファイルに、**プロジェクトに設定がある formatter だけ**を適用する (設定が無ければ何もしない。常に exit 0)。

| 拡張子 | 条件 | formatter |
|---|---|---|
| lua | `stylua.toml` / `.stylua.toml` | stylua |
| go | `go.mod` | gofmt |
| rs | `rustfmt.toml` / `.rustfmt.toml` | rustfmt |
| py | `ruff.toml` / pyproject の `[tool.ruff]` (`[tool.black]` なら black) | ruff format |
| sh / bash | `.editorconfig` | shfmt (インデントは `.editorconfig` に従う) |
| nix | `flake.nix` に `formatter` がある | `nix fmt` (1 回 1〜2 秒) |
| js / ts / json / md / yaml など | `biome.json` / prettier の設定 | biome / prettier (node_modules 優先) |

設定ファイルは編集したファイルの位置から git root まで遡って探す。

## プラグイン: security-guidance

Claude が書いたコードを 3 段で見る。

- Edit / Write のたびに、危険なパターン (`yaml.load`, 生の `innerHTML`, 秘密情報の直書きなど) を正規表現で警告する
- ターンの終わりに、差分を LLM (既定は最新の Opus) がレビューし、重大な指摘を Claude に返す
- `git commit` のときに、関連ファイルまで読むレビューが走る

LLM のレビューは使用量と待ち時間が増える。重いときは `settings.json` の `env` で段ごとに切る
(`ENABLE_STOP_REVIEW=0` でターン終わりだけ、`ENABLE_CODE_SECURITY_REVIEW=0` で LLM のレビュー全部、
`SECURITY_GUIDANCE_DISABLE=1` でプラグイン全体)。python3 が PATH に要る (mise の python を使う)。

gopls-lsp は PATH の `gopls` を使う (`home/packages.nix`)。

## statusLine

```
Opus 5.5 │ ◐ 89% │ dotfiles │ ⎇ main │ +120 -15
```

- モデル名 (`(1M context)` などの suffix は剥がす) / context 使用率 (`<50%` 緑・`<80%` 黄・それ以上赤) /
  プロジェクト名 / git branch (detached 時は SHA) / セッション中の追加・削除行数
- プロジェクト名は `workspace.project_dir` (起動したディレクトリ) から取るので、Claude が cd しても変わらない。
  ブランチは `workspace.current_dir` (今いる場所) から取る
- git の変更状態 (dirty・ahead/behind) は starship と同じく出さない。`git status` を走らせずに済む
- 色は ANSI 16 色で書く。実際の色は Ghostty のパレット (`home/theme.nix`) が決める (starship と同じ)
- jq は 1 回だけ呼び、TSV にまとめて read する
- `context_window.used_percentage` は session 初期や `/compact` 直後に null になるので、その間は表示を省く

## 避けること

- グローバルで `permissions.defaultMode: "acceptEdits"` / `"bypassPermissions"`
- `permissions.allow` に広すぎるパターン (`Bash(git:*)` / `Bash(gh api:*)` / `Bash(find:*)`)
- グローバル `CLAUDE.md` にプロジェクト固有の規約を書く (全プロジェクトで context を消費する)
- 使わない LSP プラグインを有効にしておく (起動が遅くなる)

## 参考リンク

- [Settings](https://code.claude.com/docs/en/settings) / [Permissions](https://code.claude.com/docs/en/permissions) /
  [Hooks](https://code.claude.com/docs/en/hooks) / [Status Line](https://code.claude.com/docs/en/statusline) /
  [Memory & CLAUDE.md](https://code.claude.com/docs/en/memory)
- [開発スタイル](dev-style.md)
