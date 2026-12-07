# Git ユーザーの自動切り替え

仕事用と個人用の Git ユーザー（name / email）を、リポジトリのディレクトリに応じて
Git の `includeIf` で自動的に切り替える。Nix は関与せず、`config/git/` の静的なファイルだけで完結する。

## 仕組み

`config/git/` はディレクトリごと `~/.config/git` に直リンクされている。
include の相対パスは `~/.config/git/` 基準で解決される。

```
config/git/
├── config                   … includeIf の入口 (下記)
├── personal.gitconfig       … 個人用 [user]。~/ghq/github.com/hforever11/ 配下で有効
├── dotfiles-repo.gitconfig  … このリポジトリだけ core.hooksPath = .githooks (pre-commit で gitleaks と nixfmt)
├── local.gitconfig          … マシン固有 (gitignore)。仕事用 identity の includeIf を書く
├── work.local.gitconfig     … 仕事用 [user] (gitignore)。local.gitconfig から include される
└── personal-signing.local.gitconfig … 個人リポジトリの署名鍵 (gitignore)。personal.gitconfig から include される
```

`config/git/config` の先頭:

```gitconfig
[includeIf "gitdir:~/ghq/github.com/hforever11/"]
	path = personal.gitconfig
[includeIf "gitdir:~/ghq/github.com/hforever11/dotfiles/"]
	path = dotfiles-repo.gitconfig
[include]
	path = local.gitconfig
```

`local.gitconfig` が無いマシンでは Git が黙って無視するので、個人用マシンでは作らなくてよい。

**SSH 鍵の切り替えはこの仕組みの対象外**。SSH 鍵は `~/.ssh/config` の
ホストエイリアス（`github.com` / `github.com-work` など、`IdentitiesOnly yes` +
`IdentityFile` で個別指定）で、リモート URL 側 (`git@github.com-work:org/repo.git`) を
使い分けて選択する。この `~/.ssh/config` はこのリポジトリの管理外（マシンごとに手動管理）。

## セットアップ

### 新しい仕事用マシンで仕事用 identity を追加する

`config/git/local.gitconfig`:

```gitconfig
[includeIf "gitdir:~/ghq/github.com/<work-org>/"]
  path = work.local.gitconfig
```

`config/git/work.local.gitconfig`:

```gitconfig
[user]
  name = <仕事用の名前>
  email = <仕事用のメールアドレス>
```

どちらも gitignore 対象で、直リンクなので rebuild は不要（保存した時点で有効）。

### 個人リポジトリのコミットに SSH 鍵で署名する

GitHub で "Verified" と表示されるよう、個人リポジトリのコミットとタグに SSH 鍵で署名する。
鍵の場所はマシンごとに違うので、設定は gitignore 対象の `config/git/personal-signing.local.gitconfig` に置く。

```gitconfig
[gpg]
	format = ssh
[user]
	signingkey = ~/.ssh/<個人用の鍵>.pub
[commit]
	gpgsign = true
[tag]
	gpgsign = true
```

- このファイルは `personal.gitconfig` から include される。`personal.gitconfig` は `~/ghq/github.com/hforever11/` の
  `includeIf` からしか読まれないので、**仕事用のリポジトリには署名も個人の鍵も及ばない**
- ファイルが無いマシンでは Git が黙って無視し、署名なしでコミットされる (コミットは失敗しない)
- `signingkey` には、`~/.ssh/config` で `Host github.com` に割り当てている個人用の鍵の公開鍵を書く。
  秘密鍵が ssh-agent に載っていなくても、隣にある秘密鍵のファイルが使われる
- `gpg.ssh.defaultKeyCommand = ssh-add -L` のような「agent の先頭の鍵を使う」設定は使わない。
  仕事用 Mac では先頭が仕事用の鍵になり、個人のコミットに仕事用の鍵で署名してしまう
- 同じ公開鍵を GitHub (個人アカウント) の Settings > SSH and GPG keys に **Signing Key** として登録する。
  認証用 (Authentication Key) とは別に登録が要る。登録するまで、コミットは "Unverified" と表示される

## 動作確認

```sh
# 個人リポジトリで確認
cd ~/ghq/github.com/hforever11/dotfiles
git config user.email   # → 個人用メールアドレス

# 仕事リポジトリで確認 (local.gitconfig を置いたマシンのみ)
cd ~/ghq/github.com/<work-org>/some-repo
git config user.email   # → 仕事用メールアドレス

# どのファイルから値が来ているか
git config --show-origin --get-regexp '^user\.'

# 署名が個人リポジトリだけで有効か (仕事リポジトリでは何も出ない)
git config --get commit.gpgsign
```
