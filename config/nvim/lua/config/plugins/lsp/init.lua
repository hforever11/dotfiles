return {
  {
    "folke/lazydev.nvim",
    ft = "lua",
    opts = {},
  },
  -- Mason (LSPサーバー自動管理)
  {
    "williamboman/mason.nvim",
    build = ":MasonUpdate",
    opts = {},
  },
  {
    "williamboman/mason-lspconfig.nvim",
    dependencies = { "williamboman/mason.nvim" },
    opts = {
      -- Mason に入っているだけで自動 enable させない。有効化は下の vim.lsp.enable() の明示リストのみで行う
      -- (basedpyright 導入後も pyright が残っていて二重アタッチしていた事故の再発防止)
      automatic_enable = false,
      ensure_installed = {
        "lua_ls",
        "basedpyright",
        "ruff",
        "vtsls",
        "tailwindcss",
        "jsonls",
        "yamlls",
        "terraformls",
        "bashls",
        "html",
        "cssls",
        "gopls",
        "rust_analyzer",
        -- nixd は mason-lspconfig のレジストリに存在しないため対象外 (home/packages.nix で nix 管理)
      },
    },
  },
  -- LSP
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
      "saghen/blink.cmp",
      "williamboman/mason-lspconfig.nvim",
      -- jsonls に渡すスキーマの一覧 (package.json, tsconfig.json, Claude Code の settings.json など)
      "b0o/SchemaStore.nvim",
    },
    config = function()
      local capabilities = require("blink.cmp").get_lsp_capabilities()
      -- Diagnostic設定
      vim.diagnostic.config({
        virtual_text = { prefix = "●", spacing = 2 },
        signs = {
          text = {
            [vim.diagnostic.severity.ERROR] = "󰅚 ",
            [vim.diagnostic.severity.WARN] = "󰀪 ",
            [vim.diagnostic.severity.HINT] = "󰌶 ",
            [vim.diagnostic.severity.INFO] = " ",
          },
        },
        underline = true,
        severity_sort = true,
        float = { border = "rounded" },
      })
      -- キーマップ (LspAttach時)
      -- gd, gD, gr, gI は Snacks picker で定義済み
      vim.api.nvim_create_autocmd("LspAttach", {
        callback = function(args)
          local function map(mode, lhs, rhs, desc)
            vim.keymap.set(mode, lhs, rhs, { buf = args.buf, silent = true, desc = desc })
          end
          map("n", "K", vim.lsp.buf.hover, "Hover")
          map("n", "<leader>rn", vim.lsp.buf.rename, "Rename symbol")
          map({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, "Code action")
          map("n", "gl", vim.diagnostic.open_float, "Line diagnostics")
          -- tsserver 等の診断キャッシュが古くなったときの復旧手段
          vim.keymap.set("n", "<leader>lR", "<cmd>LspRestart<cr>", { buf = args.buf, desc = "Restart LSP" })
          -- 色コードの表示は nvim-highlight-colors に任せる。Neovim 0.12 から既定で有効な
          -- LSP の色表示は背景を塗るうえ、プラグインの色見本と二重に出るので切る
          vim.lsp.document_color.enable(false, { bufnr = args.buf })
          -- Inlay Hints トグル
          local client = vim.lsp.get_client_by_id(args.data.client_id)
          if client and client:supports_method("textDocument/inlayHint") then
            vim.keymap.set("n", "<leader>uh", function()
              vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = args.buf }))
            end, { buf = args.buf, desc = "Toggle Inlay Hints" })
          end
        end,
      })
      -- 共通設定
      vim.lsp.config("*", { capabilities = capabilities })
      -- Lua
      vim.lsp.config("lua_ls", {
        settings = {
          Lua = {
            diagnostics = { globals = { "vim", "Snacks" } },
            workspace = { checkThirdParty = false },
            hint = { enable = true },
          },
        },
      })
      -- Python
      vim.lsp.config("basedpyright", {
        settings = {
          basedpyright = {
            disableOrganizeImports = true,
            analysis = {
              inlayHints = {
                variableTypes = true,
                callArgumentNames = true,
                functionReturnTypes = true,
                genericTypes = false,
              },
            },
          },
        },
      })
      vim.lsp.config("ruff", {
        on_attach = function(client)
          client.server_capabilities.hoverProvider = false
        end,
      })
      -- TypeScript / JavaScript
      local ts_inlay_hints = {
        parameterNames = { enabled = "all" },
        parameterTypes = { enabled = true },
        variableTypes = { enabled = true },
        propertyDeclarationTypes = { enabled = true },
        functionLikeReturnTypes = { enabled = true },
        enumMemberValues = { enabled = true },
      }
      vim.lsp.config("vtsls", {
        settings = {
          typescript = { inlayHints = ts_inlay_hints },
          javascript = { inlayHints = ts_inlay_hints },
        },
      })
      -- JSON: jsonls は自分ではスキーマを探さないので、SchemaStore の対応表 (ファイル名 → スキーマ) を渡す。
      -- これで $schema を書いていない package.json などでも補完と検証が効く。
      -- YAML は yamlls が自分で SchemaStore を引くので設定しない
      vim.lsp.config("jsonls", {
        settings = {
          json = {
            schemas = require("schemastore").json.schemas(),
            validate = { enable = true },
          },
        },
      })
      -- Go
      vim.lsp.config("gopls", {
        settings = {
          gopls = {
            analyses = {
              unusedparams = true,
              shadow = true,
            },
            staticcheck = true,
            gofumpt = true,
            hints = {
              assignVariableTypes = true,
              compositeLiteralFields = true,
              compositeLiteralTypes = true,
              constantValues = true,
              functionTypeParameters = true,
              parameterNames = true,
              rangeVariableTypes = true,
            },
          },
        },
      })
      -- Terraform
      vim.lsp.config("terraformls", {
        filetypes = { "tf", "terraform", "terraform-vars" },
        on_attach = function(client, bufnr)
          -- nvim-lspconfig 既定の on_attach を置き換えるので、そこでしていた codelens の有効化をここでもする
          vim.lsp.codelens.enable(true, { bufnr = bufnr })
          -- terraform-ls は日本語を含む文字列の長さを UTF-8 のバイト数で返すため、色が後ろの行にはみ出す。
          -- 色付けは treesitter で足りるので、LSP のセマンティックトークンは使わない
          client.server_capabilities.semanticTokensProvider = nil
        end,
      })
      -- Rust
      vim.lsp.config("rust_analyzer", {
        settings = {
          ["rust-analyzer"] = {
            cargo = {
              features = "all",
              buildScripts = {
                enable = true,
              },
            },
            check = {
              command = "clippy",
              allTargets = true,
            },
            procMacro = {
              enable = true,
            },
          },
        },
      })
      -- Nix (nix-darwin / home-manager のオプション名・型・doc を補完させる。
      -- フォーマットは conform.lua の nixfmt が担うため nixd 側では設定しない)
      local dotfiles_flake = vim.fn.expand("~/ghq/github.com/hforever11/dotfiles")
      vim.lsp.config("nixd", {
        settings = {
          nixd = {
            nixpkgs = {
              expr = ('import (builtins.getFlake "%s").inputs.nixpkgs { }'):format(dotfiles_flake),
            },
            options = {
              ["nix-darwin"] = {
                expr = ('(builtins.getFlake "%s").darwinConfigurations.mac.options'):format(dotfiles_flake),
              },
              ["home-manager"] = {
                expr = ('(builtins.getFlake "%s").darwinConfigurations.mac.options.home-manager.users.type.getSubOptions []'):format(
                  dotfiles_flake
                ),
              },
            },
          },
        },
      })
      -- LSP有効化
      vim.lsp.enable({
        "lua_ls",
        "basedpyright",
        "ruff",
        "vtsls",
        "tailwindcss",
        "jsonls",
        "yamlls",
        "terraformls",
        "bashls",
        "html",
        "cssls",
        "gopls",
        "rust_analyzer",
        "nixd",
      })
    end,
  },
  -- LSP進捗表示
  {
    "j-hui/fidget.nvim",
    event = "LspAttach",
    opts = {},
  },
  -- Python venv選択
  {
    "linux-cultist/venv-selector.nvim",
    dependencies = { "neovim/nvim-lspconfig" },
    cmd = { "VenvSelect", "VenvSelectCached", "VenvSelectCurrent" },
    keys = {
      { "<leader>cv", "<cmd>VenvSelect<cr>", desc = "Select Venv" },
    },
    opts = {
      -- 既定の "auto" は telescope を最優先するので、他の picker と揃えて snacks に固定する
      options = { picker = "snacks" },
    },
  },
}
