# ~/.config/zsh/.zshrc

# ===== Basic settings =====
umask 022
limit coredumpsize 0
bindkey -d
bindkey -e

# ===== PATH =====
typeset -U path
path=(
  # mise の shims は .zshenv が先頭に置くが、下の 2 つに押し下げられると
  # ~/.local/bin の野良インストールが mise 管理のランタイムに勝ってしまう
  "${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims"(N-/)
  /opt/homebrew/opt/libpq/bin(N-/)
  $HOME/.local/bin(N-/)
  $path
)

# ===== History =====
HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
[[ -d ${HISTFILE:h} ]] || mkdir -p -- "${HISTFILE:h}"
HISTSIZE=100000
SAVEHIST=100000
setopt SHARE_HISTORY INC_APPEND_HISTORY EXTENDED_HISTORY
setopt HIST_IGNORE_DUPS HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE
setopt HIST_REDUCE_BLANKS HIST_VERIFY HIST_FIND_NO_DUPS

# ===== init スクリプトのキャッシュ =====
# `eval "$(tool init)"` は起動ごとにサブシェルを fork する。生成結果をファイルへ焼いて
# source に置き換えると fork が消える。キャッシュ名に実体パス (nix store のハッシュ) を
# 含めるので、ツール更新時は別名になり自動で作り直される
typeset -g ZSH_INIT_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/init"

# init-cache <コマンド名> [依存ファイル...] -- <生成コマンド...>
# 依存ファイルがキャッシュより新しければ再生成する
function init-cache() {
  local cmd=$1; shift
  local bin=${commands[$cmd]}
  [[ -n $bin ]] || return 0

  local -a deps
  while (( $# )) && [[ $1 != -- ]]; do
    deps+=("$1"); shift
  done
  shift

  local cache="$ZSH_INIT_CACHE/${cmd}-${bin:A:h:h:t}.zsh" dep
  local stale=0
  [[ -s $cache ]] || stale=1
  for dep in $deps; do
    [[ $dep -nt $cache ]] && stale=1
  done

  # herdr のセッション復元では多数のシェルが同時にここへ来る。他のシェルが書きかけの
  # キャッシュや消した直後のキャッシュを source しないよう、消すのは旧バージョン名だけにし、
  # 現行名は一時ファイルからの mv (アトミックな置き換え) でしか触らない
  if (( stale )); then
    mkdir -p -- "$ZSH_INIT_CACHE"
    local -a old=("$ZSH_INIT_CACHE/${cmd}-"*.zsh(N))
    rm -f -- ${old:#$cache}
    "$@" > "$cache.$$"
    mv -f -- "$cache.$$" "$cache"
  fi
  source "$cache"
}

# ===== Plugin Manager =====
init-cache sheldon "${XDG_CONFIG_HOME:-$HOME/.config}/sheldon/plugins.toml" -- sheldon source
# fzf-tab は既定で FZF_DEFAULT_OPTS を空にして fzf を呼ぶため、--border を効かせるには明示する
# (--height / --layout は fzf-tab が自前で渡すので、効くのは --border だけ)
zstyle ':fzf-tab:*' use-fzf-default-opts yes

# ===== Completions =====
# nix の kubectl は補完ファイルを同梱しないので生成してキャッシュ
{
  local comp_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions"
  [[ -d $comp_cache ]] || mkdir -p -- "$comp_cache"
  fpath=("$comp_cache" $fpath)
  if command -v kubectl >/dev/null && [[ ! -f $comp_cache/_kubectl ]]; then
    kubectl completion zsh > "$comp_cache/_kubectl"
  fi
}

# フル compinit は 570ms かかる (compdump 219ms + compdef 882 回 134ms) ため初回のみ。
# 以降は -C でキャッシュを信頼し、再生成は rebuild に相乗りさせる。
# よって新しい補完関数は自動では拾われない → ツールを入れたら compdump-refresh を呼ぶ
autoload -Uz compinit
{
  local zcompdump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
  [[ -d ${zcompdump:h} ]] || mkdir -p -- "${zcompdump:h}"
  if [[ -s $zcompdump ]]; then
    compinit -C -d "$zcompdump"
  else
    compinit -d "$zcompdump"
  fi
}

# ===== Tools =====
# mise は activate (55ms + precmd フック 10ms) ではなく shims 方式を使う。
# shims の PATH 追加は .zshenv が済ませているので、ここで要るのは env だけ。
# env の PATH 行は絶対パスを固定してしまうので捨てる。
# プロジェクト単位の mise.toml を持たない運用のため、この env は静的に焼いてよい
function _mise-env() { mise env -s zsh | grep -v '^export PATH=' }

init-cache direnv   -- direnv hook zsh
init-cache mise     "${XDG_CONFIG_HOME:-$HOME/.config}/mise/config.toml" \
                    "${XDG_DATA_HOME:-$HOME/.local/share}/mise/installs" -- _mise-env
init-cache fzf      -- fzf --zsh
init-cache starship -- starship init zsh --print-full-init
init-cache zoxide   -- zoxide init zsh

# ===== Functions =====

# ghq リポジトリを fzf で選択 (Ctrl+g / Ctrl+t 共用)
function _ghq-select() {
  ghq list | fzf --preview "eza --icons -T -L 2 $(ghq root)/{}"
}

# Ctrl+g: ghq + fzf でリポジトリに cd
function ghq-fzf() {
  local repo=$(_ghq-select)
  if [ -n "$repo" ]; then
    cd "$(ghq root)/$repo"
  fi
  zle accept-line
}
zle -N ghq-fzf
bindkey '^g' ghq-fzf

# Ctrl+t: ghq + fzf で herdr workspace を作成/フォーカス
function herdr-ghq() {
  local repo=$(_ghq-select)
  [ -z "$repo" ] && { zle accept-line; return; }

  local dir="$(ghq root)/$repo"
  local label="${repo#*/}" # ホスト名を落として owner/repo に

  # workspace API はソケット経由のため、サーバー未起動なら起動して待つ
  if ! herdr status server 2>/dev/null | grep -q 'status: running'; then
    (herdr server >/dev/null 2>&1 &)
    local _i
    for _i in {1..20}; do
      herdr status server 2>/dev/null | grep -q 'status: running' && break
      sleep 0.1
    done
  fi

  local ws_id=$(herdr workspace list 2>/dev/null |
    jq -r --arg l "$label" '.result.workspaces[] | select(.label == $l) | .workspace_id' |
    head -1)

  if [ -n "$ws_id" ]; then
    herdr workspace focus "$ws_id" >/dev/null 2>&1
  else
    herdr workspace create --cwd "$dir" --label "$label" --focus >/dev/null 2>&1
  fi

  # herdr の外から呼ばれたらそのままアタッチ
  [ -z "$HERDR_PANE_ID" ] && BUFFER="herdr"
  zle accept-line
}
zle -N herdr-ghq
bindkey '^t' herdr-ghq

# Ctrl+o: fzf 標準のファイル挿入ウィジェット（^t は ghq に割り当て済みのため退避）
bindkey '^o' fzf-file-widget

# herdr の中では C-h/j/k/l をペイン移動 (config/herdr/config.toml の herdr-navigate) が
# 先に取るので、C-l の代わりのクリアスクリーンを置く
[[ -n $HERDR_PANE_ID ]] && bindkey '^x^l' clear-screen

# 中身検索 (ripgrep) → 選択行を nvim で開く。入力のたびに rg を再実行する live grep
function rg-fzf() {
  local rg_cmd="rg --column --line-number --no-heading --color=always --smart-case"
  local query=${1:-} result
  result=$(
    FZF_DEFAULT_COMMAND="${rg_cmd} -- ${(q)query}" \
    fzf --ansi --disabled --query "$query" \
        --bind "change:reload:${rg_cmd} -- {q} || true" \
        --delimiter : \
        --preview 'bat --color=always --highlight-line {2} {1}' \
        --preview-window 'right,60%,+{2}+3/3'
  )
  [[ -z $result ]] && return
  local file=${result%%:*}
  local line=${${result#*:}%%:*}
  nvim "$file" +"$line"
}

# git ブランチを fzf で選んで switch（単発の切替は lazygit を開くより速い）
function gco-fzf() {
  local branch
  branch=$(git branch --all | grep -v HEAD | fzf | sed 's/^[* ]*//;s#remotes/[^/]*/##')
  [[ -n $branch ]] && git switch "$branch"
}

# 実行中プロセスを fzf で選んで kill（Tab で複数選択、SIGTERM を送信）
function fkill() {
  local pids
  pids=$(ps -ef | sed 1d | fzf --multi --header='Tab=複数選択 / SIGTERM' | awk '{print $2}')
  [[ -n $pids ]] && echo "$pids" | xargs kill
}

# gh の PR 一覧から選んで checkout
function pr-fzf() {
  local pr
  pr=$(gh pr list | fzf | awk '{print $1}')
  [[ -n $pr ]] && gh pr checkout "$pr"
}

# granted: AWS のプロファイルを選び、このシェルに一時認証情報を入れる (assume <プロファイル>)。
# 環境変数を書き換えるので、PATH にある assume スクリプトを子プロセスで実行せず source で読む
function assume() {
  local script=${commands[assume]}
  [[ -n $script ]] || { echo "assume: granted が入っていません" >&2; return 127; }
  export GRANTED_ALIAS_CONFIGURED=true
  source "$script" "$@"
  local ret=$?
  unset GRANTED_ALIAS_CONFIGURED
  return $ret
}

# ===== Alias =====
alias vim='nvim'
alias c='clear'
alias cat='bat'
alias diff='delta'
alias gds='git diff --delta-features="+side-by-side"'

# ===== Maintenance =====

# 補完 dump と init キャッシュを作り直す。起動時は compinit -C なので新しい補完関数を
# 拾わない。ツールを入れ替えたらこれを呼ぶ (rebuild からも自動で呼ばれる)
function compdump-refresh() {
  local zcompdump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
  rm -f -- "$zcompdump" "$ZSH_INIT_CACHE"/*.zsh(N) \
           "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions/_kubectl"
  compinit -d "$zcompdump"
}

function rebuild() {
  # 切り替え前の世代。/run/current-system はリンクなので、実体のパスを控えておく
  local before=/run/current-system
  before=${before:A}
  sudo darwin-rebuild switch --flake ~/ghq/github.com/hforever11/dotfiles#mac || return
  # 増えた・消えた・バージョンが変わったパッケージを出す (変化が無ければ何も出ない)
  nix store diff-closures "$before" /run/current-system
  compdump-refresh
}
