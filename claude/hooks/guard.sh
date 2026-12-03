#!/usr/bin/env bash
# PreToolUse (Bash|Read|Grep|Edit|Write) hook: 誤操作ガード。取り返しのつかないコマンドと、Claude に触らせないものを止める。
#
# permissions.deny ではなく hook に書いているのは、組織の設定 (allowManagedPermissionRulesOnly) が
# 入ったマシンでは、ユーザーの permissions が丸ごと無視されるため (docs/claude/recommended-settings.md)。
# 止めるときは exit 2 で終わり、stderr の理由が Claude に渡る。止めないときは exit 0。
#
# コマンド文字列を正規表現で調べるだけなので、sh -c や変数に隠したコマンドは通る。
# 事故を防ぐためのもので、セキュリティの境界ではない。
set -u

block() {
  printf 'guard.sh: %s\n' "$1" >&2
  exit 2
}

# 調べられないまま通さない
command -v jq >/dev/null 2>&1 || block "jq が無いため検査できません"

# 1 行目がツール名、残りが Bash のコマンド (複数行のことがある) か Read のパス
{
  IFS= read -r tool
  target="$(cat)"
} < <(jq -r '.tool_name, (.tool_input.command // .tool_input.file_path // .tool_input.path // "")')

# Bash 以外 (Read / Grep / Edit / Write など) は、対象のパスだけを見る
if [ "$tool" != Bash ]; then
  case "$target" in
  *local.gitconfig) block "マシン固有の git identity (*local.gitconfig) には触れない。必要ならユーザーに確認する" ;;
  esac
  exit 0
fi

cmd="$target"

# 照合は bash の [[ =~ ]] で行う (hook は Bash と Read のたびに走るので、grep を何度も起動しない)。
# [[ =~ ]] の ^ は文字列の先頭にしか合わないため、行頭は改行文字で表す
nl=$'\n'
# コマンドが始まる位置: 行頭か、; & | $( の直後。
# そこに続く sudo / env / VAR=値 / then / do などの前置きと、/usr/bin/ のようなパスは読み飛ばす
start="(^|[;&|${nl}]|\\\$\\()[[:space:]]*"
prefix='((sudo|command|env|time|nohup|exec|then|do|else|timeout[[:space:]]+[0-9.]+[smhd]?)[[:space:]]+|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*'
path='(/[^[:space:]]*/)?'
# 同じコマンドの引数 (次の ; & | まで) を読み飛ばす
args="([[:space:]]+[^;&|${nl}]*)?[[:space:]]"
# git と、サブコマンドの前に置けるオプション (-C <dir> / -c <設定> / --no-pager など)
git='git([[:space:]]+(-[Cc][[:space:]]+[^[:space:]]+|--?[A-Za-z][^[:space:]]*))*[[:space:]]+'

# deny <理由> <コマンドの正規表現>
deny() {
  local re="${start}${prefix}${path}$2"
  [[ $cmd =~ $re ]] && block "$1"
  return 0
}

# ===== 取り返しのつかない操作 =====
deny "rm -r はユーザーに実行を頼む" "rm${args}(-[A-Za-z]*[rR][A-Za-z]*|--recursive)([[:space:]]|\$)"
deny "sudo rm はユーザーに実行を頼む" "sudo[[:space:]]+(-[^[:space:]]+[[:space:]]+)*rm[[:space:]]"
deny "git push --force は使わない" "${git}push${args}(-[A-Za-z]*f[A-Za-z]*|--force[^[:space:]]*)([[:space:]]|\$)"
deny "git reset --hard は使わない" "${git}reset${args}--hard"
deny "ブランチの削除はユーザーに実行を頼む" "${git}branch${args}(-[A-Za-z]*[dD][A-Za-z]*|--delete)([[:space:]]|\$)"
deny "git clean -f は使わない" "${git}clean${args}-[A-Za-z]*f"
deny "dd はユーザーに実行を頼む" "dd${args}if="
deny "mkfs はユーザーに実行を頼む" "mkfs"
deny "chmod -R 777 は使わない" "chmod[[:space:]]+-R[[:space:]]+777"
deny "brew uninstall は使わない (darwin/homebrew.nix から外して rebuild する)" "brew[[:space:]]+(uninstall|remove|rm)([[:space:]]|\$)"
deny "brew cleanup --prune は使わない" "brew[[:space:]]+cleanup${args}--prune"

# ===== Claude に触らせないもの =====
# AWS の API は Claude から呼ばない。必要なコマンドはユーザーに実行してもらう。
# aws のほか、同じく API を呼ぶ e1s (ECS の TUI) と granted (assume / assumego) も対象にする。
# 守るべき決まりなので、上の操作より広く拾う: ( { ` ! と引用符の直後 (サブシェルや sh -c '...') と、
# xargs / nice / caffeinate 越しも見る。そのぶん、文章の中の "(aws ..." のような書き方でも止まる
quotes="'\"\`"
aws_start="(^|[;&|(){!${quotes}${nl}])[[:space:]]*"
aws_prefix="((command|time|nohup|exec|then|do|else|source|\\.)[[:space:]]+|(sudo|env|xargs|nice|caffeinate|timeout)[[:space:]]+(-[^[:space:]]+[[:space:]]+([0-9.]+[smhd]?[[:space:]]+)?|[0-9.]+[smhd]?[[:space:]]+)*|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*"
aws_re="${aws_start}${aws_prefix}${path}(aws|e1s|granted|assume|assumego)([[:space:]]|\$)"
[[ $cmd =~ $aws_re ]] && block "AWS の API を呼ぶコマンド (aws / e1s / granted / assume) は Claude から実行しない。ユーザーに実行を頼む"
# マシン固有の git identity。コマンドに名前が出てきた時点で止める (cat / grep などを個別に挙げない)
case "$cmd" in
*local.gitconfig*) block "マシン固有の git identity (*local.gitconfig) には触れない。必要ならユーザーに確認する" ;;
esac

exit 0
