# CLI パッケージ一覧 (nixpkgs)。
# launchd や activation を伴うツールだけは専用モジュール側 (colima.nix / mise.nix)
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # ===== Core tools =====
    git
    gh
    neovim
    herdr
    starship
    sheldon
    fzf
    ripgrep
    fd
    bat
    eza
    zoxide
    lazygit
    ghq
    jq
    yq-go # brew "yq" と同じ mikefarah 版
    tree
    tree-sitter
    delta
    direnv
    pokemon-colorscripts

    # ===== Development =====
    protobuf
    grpcurl
    mkcert
    nixfmt
    ast-grep
    # nvim (lsp/conform) が参照
    nixd
    lua-language-server
    stylua
    ruff
    # markdown / yaml の整形。CJK を 2 桁幅で計算するためテーブルが端末上で揃う
    # (nodePackages は 2026-03-03 に nixpkgs から削除済み。トップレベルを使う)
    prettier
    # シェルスクリプトの検査と整形。shfmt は nvim (conform) も参照する
    shellcheck
    shfmt
    # Go。gopls は Claude Code の gopls-lsp プラグインが PATH から探す (nvim は Mason の gopls を使う)。
    # gofumpt と gotools (goimports) は nvim (conform) が参照する
    gopls
    gofumpt
    gotools
    # コミット前の秘密情報の検査 (.githooks/pre-commit)
    gitleaks
    # コマンドの実行時間を繰り返し測って比べる (zsh の起動や statusline の描画など)
    hyperfine
    # GitHub Actions のワークフローの検査。actionlint は構文と式、zizmor はセキュリティ上の書き方を見る
    actionlint
    zizmor
    # JSON を折りたたみながら読む (jq で絞る前に全体の構造を見る)
    jless
    # ディスクを使っているディレクトリを大きい順に出す
    dust

    # ===== Containers =====
    # ランタイムは colima (colima.nix)。docker は buildx / compose プラグインと zsh 補完を同梱する
    docker
    docker-credential-helpers # credsStore = osxkeychain
    lazydocker
    # hadolint は nixpkgs 2026-12-01 時点で依存 (spdx / language-docker) がビルドできないので一時的に外している。
    # nixpkgs で直ったら戻す
    # hadolint # Dockerfile の検査

    # ===== Kubernetes / Infrastructure =====
    # tofu は mise 管理 (config/mise/config.toml)
    # AWS CLI。Session Manager のプラグインは cask (darwin/homebrew.nix)
    awscli2
    # AWS のプロファイルを選んで一時認証情報を取る (assume)。シェルへの組み込みは .zshrc
    granted
    # ECS のクラスター・サービス・タスク・ログを k9s のようにたどる TUI
    e1s
    # OpenTofu / Terraform の検査 (tflint) と、IaC やコンテナイメージの設定ミス・脆弱性の検査 (trivy)
    tflint
    trivy
    k9s
    fluxcd
    talosctl
    argocd
    kind
    kustomize
    cosign
    cloudflared
    dnsmasq
    kubectl
    kubernetes-helm
  ];
}
