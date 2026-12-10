vim.g.mapleader = " "
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.statuscolumn = "%{v:lnum} %{v:relnum} "
vim.opt.expandtab = true
vim.opt.tabstop = 4
vim.opt.shiftwidth = 4
vim.opt.termguicolors = true
vim.opt.clipboard = "unnamedplus"
vim.opt.exrc = true

vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>", {
  desc = "Clear search highlights",
  silent = true,
})

local function run_npm_in_pane(command)
  if not vim.env.WEZTERM_PANE or vim.fn.executable("wezterm") == 0 then
    vim.notify("Run Neovim inside WezTerm to open an npm pane", vim.log.levels.ERROR)
    return
  end

  local shell = vim.fn.exepath("pwsh")
  if shell == "" then
    shell = vim.fn.exepath("powershell")
  end
  -- Keep the shell open so command output and errors remain available.
  vim.system({
    "wezterm", "cli", "split-pane", "--pane-id", vim.env.WEZTERM_PANE,
    "--bottom", "--percent", "40", "--cwd", vim.fn.getcwd(), "--",
    shell, "-NoLogo", "-NoProfile", "-NoExit", "-Command",
    "& npm.cmd " .. command .. "; Write-Host ('npm exited with code {0}' -f $LASTEXITCODE)",
  }, { text = true }, function(result)
    if result.code ~= 0 then
      vim.schedule(function()
        vim.notify("Could not open npm pane: " .. (result.stderr or ""), vim.log.levels.ERROR)
      end)
    end
  end)
end

vim.keymap.set("n", "<F1>", function()
  run_npm_in_pane("run check")
end, { desc = "Run npm check in a WezTerm pane" })

vim.keymap.set("n", "<F2>", function()
  run_npm_in_pane("start")
end, { desc = "Start npm app in a WezTerm pane" })

vim.keymap.set({ "n", "i" }, "<M-F5>", function()
  local filename = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype ~= "" or filename:lower():sub(-3) ~= ".py" then
    vim.notify("Alt-F5 runs the current Python (.py) file", vim.log.levels.WARN)
    return
  end
  if not vim.env.WEZTERM_PANE or vim.fn.executable("wezterm") == 0 then
    vim.notify("Run Neovim inside WezTerm to open a Python pane", vim.log.levels.ERROR)
    return
  end
  local saved, err = pcall(vim.cmd.update)
  if not saved then
    vim.notify("Could not save Python file: " .. tostring(err), vim.log.levels.ERROR)
    return
  end
  vim.system({
    "wezterm", "cli", "split-pane", "--pane-id", vim.env.WEZTERM_PANE,
    "--bottom", "--percent", "35", "--cwd", vim.fn.fnamemodify(filename, ":h"), "--",
    "python", vim.env.USERPROFILE .. "/.config/wezterm/run-project.py",
    "--interactive", "--file", filename,
  }, { text = true }, function(result)
    if result.code ~= 0 then
      vim.schedule(function()
        vim.notify("Could not open Python pane: " .. (result.stderr or ""), vim.log.levels.ERROR)
      end)
    end
  end)
end, { desc = "Save and run current Python file in a WezTerm pane" })

vim.keymap.set("n", "<leader>e", "<cmd>Explore<CR>", {
  desc = "Browse files",
  silent = true,
})

vim.keymap.set("n", "<leader>wc", "<cmd>close<CR>", {
  desc = "Close active window",
  silent = true,
})

vim.keymap.set("n", "<leader>fn", function()
  vim.ui.input({ prompt = "New file: ", completion = "file" }, function(path)
    if not path or path == "" then
      return
    end
    local parent = vim.fn.fnamemodify(path, ":h")
    if parent ~= "." then
      vim.fn.mkdir(parent, "p")
    end
    vim.cmd.edit(vim.fn.fnameescape(path))
  end)
end, {
  desc = "Create new file",
})

vim.diagnostic.config({
  virtual_text = false,
  signs = true,
  underline = true,
  update_in_insert = false,
  severity_sort = true,
})

vim.keymap.set("n", "<leader>d", function()
  vim.diagnostic.open_float(nil, { scope = "line" })
end, {
  desc = "Show line diagnostics",
})
-- lazy.nvim bootstrap
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
  vim.fn.system({
    "git", "clone", "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable", lazypath
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  { "folke/tokyonight.nvim", lazy = false, priority = 1000, config = function()
      vim.cmd.colorscheme("tokyonight")
    end
  },

  { "williamboman/mason.nvim", opts = { PATH = "prepend" } },
  { "nvim-telescope/telescope.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
      local builtin = require("telescope.builtin")
      vim.keymap.set("n", "<leader>ff", builtin.find_files, { desc = "Find files" })
      vim.keymap.set("n", "<leader>fg", builtin.live_grep, { desc = "Search project text" })
      vim.keymap.set("n", "<leader>fb", builtin.buffers, { desc = "Find open buffers" })
    end,
  },
  { "williamboman/mason-lspconfig.nvim",
    opts = { ensure_installed = { "pyright", "powershell_es", "ols", "ts_ls" } },
  },
{ "neovim/nvim-lspconfig",
  dependencies = { "hrsh7th/cmp-nvim-lsp" },
  config = function()
    -- Advertise nvim-cmp's capabilities to every LSP server (snippets, etc.)
    local capabilities = require("cmp_nvim_lsp").default_capabilities()
    vim.lsp.config("*", { capabilities = capabilities })

    -- New LSP config API (no deprecation warning)
    vim.lsp.config("pyright", {})
    vim.lsp.config("powershell_es", {})
    vim.lsp.config("ts_ls", {})
    vim.lsp.config("ols", {
      cmd = { "ols" },
      filetypes = { "odin" },
      root_markers = { "ols.json", "odin.project", ".git" },
    })

    -- Enable the servers
    vim.lsp.enable({ "pyright", "powershell_es", "ols", "ts_ls" })

    vim.api.nvim_create_autocmd("LspAttach", {
      callback = function(args)
        local map = function(mode, lhs, rhs)
          vim.keymap.set(mode, lhs, rhs, { buffer = args.buf, silent = true })
        end
        map("n", "gd", vim.lsp.buf.definition)
        map("n", "gD", vim.lsp.buf.declaration)
        map("n", "gr", vim.lsp.buf.references)
        map("n", "gi", vim.lsp.buf.implementation)
        map("n", "K", vim.lsp.buf.hover)
        map("n", "<leader>rn", vim.lsp.buf.rename)
        map({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action)
        map("n", "<leader>f", function()
          vim.lsp.buf.format({ async = true })
        end)
      end,
    })

    -- OLS supplies Odin formatting. Format changed Odin buffers on save.
    vim.api.nvim_create_autocmd("BufWritePre", {
      pattern = "*.odin",
      callback = function(args)
        vim.lsp.buf.format({ bufnr = args.buf, timeout_ms = 2000 })
      end,
    })
  end
},

{ "windwp/nvim-autopairs", event = "InsertEnter", config = true },

{ "ray-x/lsp_signature.nvim",
  event = "InsertEnter",
  opts = {
    toggle_key = "<C-k>",
  },
},

  { "hrsh7th/nvim-cmp",
    dependencies = { "hrsh7th/cmp-nvim-lsp" },
    config = function()
      local cmp = require("cmp")
      cmp.setup({
        mapping = {
          ["<CR>"] = cmp.mapping.confirm({ select = true }),
          ["<C-n>"] = cmp.mapping.complete(),
          ["<C-e>"] = cmp.mapping.abort(),
          ["<Tab>"] = cmp.mapping(function(fallback)
            if cmp.visible() then
              cmp.select_next_item()
            else
              fallback()
            end
          end, { "i", "s" }),
          ["<S-Tab>"] = cmp.mapping(function(fallback)
            if cmp.visible() then
              cmp.select_prev_item()
            else
              fallback()
            end
          end, { "i", "s" }),
        },
        sources = { { name = "nvim_lsp" } },
      })
    end
  },
{ "nvim-treesitter/nvim-treesitter",
  branch = "master",
  lazy = false,
  build = ":TSUpdate",
  config = function()
    require("nvim-treesitter.configs").setup({
      -- Keep parser updates in the runtime directory Neovim searches first.
      parser_install_dir = vim.fn.stdpath("data") .. "/site",
      ensure_installed = { "python", "lua", "markdown", "markdown_inline", "odin", "typescript", "javascript", "tsx", "json" },
      highlight = { enable = true },
    })
  end,
},

{ "MeanderingProgrammer/render-markdown.nvim",
  dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" },
  ft = { "markdown" },
  opts = {},
},
})
