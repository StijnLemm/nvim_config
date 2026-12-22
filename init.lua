--[[

=====================================================================
==================== READ THIS BEFORE CONTINUING ====================
=====================================================================

Kickstart.nvim is *not* a distribution.

Kickstart.nvim is a template for your own configuration.
  The goal is that you can read every line of code, top-to-bottom, understand
  what your configuration is doing, and modify it to suit your needs.

  Once you've done that, you should start exploring, configuring and tinkering to
  explore Neovim!

  If you don't know anything about Lua, I recommend taking some time to read through
  a guide. One possible example:
  - https://learnxinyminutes.com/docs/lua/


  And then you can explore or search through `:help lua-guide`
  - https://neovim.io/doc/user/lua-guide.html


Kickstart Guide:

I have left several `:help X` comments throughout the init.lua
You should run that command and read that help section for more information.

In addition, I have some `NOTE:` items throughout the file.
These are for you, the reader to help understand what is happening. Feel free to delete
them once you know what you're doing, but they should serve as a guide for when you
are first encountering a few different constructs in your nvim config.

I hope you enjoy your Neovim journey,
- TJ

P.S. You can delete this when you're done too. It's your config now :)
--]]

-- Set <space> as the leader key
-- See `:help mapleader`
--  NOTE: Must happen before plugins are required (otherwise wrong leader will be used)
vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

-- The first Neovim listens here for the Neovim MCP server of Claude; a second one fails quietly.
pcall(vim.fn.serverstart, [[\\.\pipe\nvim-claude]])

-- Files that Claude changes on disk show at once; a buffer with unsaved changes is not reloaded.
vim.o.autoread = true
vim.uv.new_timer():start(1000, 1000, vim.schedule_wrap(function()
  if vim.fn.mode() ~= 'c' and vim.fn.getcmdwintype() == '' then
    vim.cmd 'silent! checktime'
  end
end))

-- [[ Install `lazy.nvim` plugin manager ]]
--    https://github.com/folke/lazy.nvim
--    `:help lazy.nvim.txt` for more info
local lazypath = vim.fn.stdpath 'data' .. '/lazy/lazy.nvim'
if not vim.uv.fs_stat(lazypath) then
  vim.fn.system {
    'git',
    'clone',
    '--filter=blob:none',
    'https://github.com/folke/lazy.nvim.git',
    '--branch=stable', -- latest stable release
    lazypath,
  }
end
vim.opt.rtp:prepend(lazypath)

-- [[ Configure plugins ]]
-- NOTE: Here is where you install your plugins.
--  You can configure plugins using the `config` key.
--
--  You can also configure plugins after the setup call,
--    as they will be available in your neovim runtime.
require('lazy').setup({
  -- NOTE: First, some plugins that don't require any configuration

  'kdheepak/lazygit.nvim',

  -- Detect tabstop and shiftwidth automatically
  'tpope/vim-sleuth',

  -- Debugging MDT
  'mfussenegger/nvim-dap',
  { 'rcarriga/nvim-dap-ui', dependencies = { 'nvim-neotest/nvim-nio' } },

  -- NOTE: This is where your plugins related to LSP can be installed.
  --  The configuration is done below. Search for lspconfig to find it below.
  {
    -- LSP Configuration & Plugins
    'neovim/nvim-lspconfig',
    dependencies = {
      -- Automatically install LSPs to stdpath for neovim
      'mason-org/mason.nvim',
      'mason-org/mason-lspconfig.nvim',

      -- Useful status updates for LSP
      -- NOTE: `opts = {}` is the same as calling `require('fidget').setup({})`
      { 'j-hui/fidget.nvim', opts = {} },

    },
  },

  -- Completion and types of the Neovim Lua API in the Lua files of this config
  { 'folke/lazydev.nvim', ft = 'lua', opts = {} },

  {
    -- Autocompletion
    'hrsh7th/nvim-cmp',
    dependencies = {
      -- Snippet Engine & its associated nvim-cmp source
      'L3MON4D3/LuaSnip',
      'saadparwaiz1/cmp_luasnip',

      -- Adds LSP completion capabilities
      'hrsh7th/cmp-nvim-lsp',

      -- Adds a number of user-friendly snippets
      'rafamadriz/friendly-snippets',
    },
  },

  -- Useful plugin to show you pending keybinds.
  { 'folke/which-key.nvim', opts = {} },
  {
    -- Adds git related signs to the gutter, as well as utilities for managing changes
    'lewis6991/gitsigns.nvim',
    opts = {
      -- See `:help gitsigns.txt`
      signs = {
        add = { text = '+' },
        change = { text = '~' },
        delete = { text = '_' },
        topdelete = { text = '‾' },
        changedelete = { text = '~' },
      },
      current_line_blame = true,
      current_line_blame_opts = { delay = 400 },
      current_line_blame_formatter = '   <author>, <author_time:%d-%m-%Y> - <summary>',
      on_attach = function(bufnr)
        local gs = package.loaded.gitsigns
        local function map(mode, lhs, rhs, desc)
          vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
        end

        map('n', '<leader>hi', require('inline_preview').show, 'Preview hunk inline')
        -- reset_hunk only sees unstaged hunks, so a staged hunk at the cursor is unstaged first.
        map('n', '<leader>hr', function()
          local lnum = vim.fn.line '.'
          for _, hunk in ipairs(gs.get_hunks() or {}) do
            local first = hunk.added.start
            if lnum >= first and lnum <= first + math.max(hunk.added.count, 1) - 1 then
              return gs.reset_hunk()
            end
          end
          vim.api.nvim_create_autocmd('User', {
            pattern = 'GitSignsUpdate',
            once = true,
            callback = function()
              vim.schedule(gs.reset_hunk)
            end,
          })
          gs.stage_hunk()
        end, 'Reset hunk (discard, also when staged)')
        map('v', '<leader>hr', function() gs.reset_hunk { vim.fn.line '.', vim.fn.line 'v' } end, 'Reset selection (discard)')
        map('n', '<leader>hb', require('commit_view').open_for_line, 'Blame: open the whole commit of this line')
        map('n', '<leader>tb', gs.toggle_current_line_blame, 'Toggle inline blame')

        -- don't override the built-in diff mode keymaps
        vim.keymap.set({ 'n', 'v' }, ']c', function()
          if vim.wo.diff then
            return ']c'
          end
          vim.schedule(function()
            gs.next_hunk()
          end)
          return '<Ignore>'
        end, { expr = true, buffer = bufnr, desc = 'Jump to next hunk' })
        vim.keymap.set({ 'n', 'v' }, '[c', function()
          if vim.wo.diff then
            return '[c'
          end
          vim.schedule(function()
            gs.prev_hunk()
          end)
          return '<Ignore>'
        end, { expr = true, buffer = bufnr, desc = 'Jump to previous hunk' })
      end,
    },
  },

  {
    -- VS Code Dark+ colors, with treesitter and LSP semantic token highlighting
    'Mofiqul/vscode.nvim',
    priority = 1000,
    config = function()
      require('vscode').setup { style = 'dark' }
      vim.cmd.colorscheme 'vscode'
    end,
  },

  {
    -- Set lualine as statusline
    'nvim-lualine/lualine.nvim',
    -- See `:help lualine.txt`
    opts = {
      options = {
        icons_enabled = false,
        theme = 'vscode',
        component_separators = '|',
        section_separators = '',
      },
    },
  },

  {
    -- Add indentation guides even on blank lines
    'lukas-reineke/indent-blankline.nvim',
    -- Enable `lukas-reineke/indent-blankline.nvim`
    -- See `:help ibl`
    main = 'ibl',
    opts = {},
  },

  -- SonarQube / SonarLint diagnostics for C and C++
  {
    'https://gitlab.com/schrieveslaach/sonarlint.nvim',
    ft = { 'c', 'cpp' },
  },

  -- File browser that edits the file system like a buffer
  {
    'stevearc/oil.nvim',
    -- Not lazy: opening a folder must land in Oil instead of netrw.
    lazy = false,
    dependencies = { 'nvim-mini/mini.icons' },
    keys = { { '<leader>fb', '<cmd>Oil<cr>', desc = '[F]ile [B]rowser (Oil)' } },
    opts = {},
    init = function()
      vim.api.nvim_create_autocmd('VimEnter', {
        nested = true,
        callback = function()
          if vim.fn.argc() == 0 and vim.api.nvim_buf_get_name(0) == '' and not vim.bo.modified then
            require('oil').open()
          end
        end,
      })
    end,
  },

  -- File and folder icons (needs a Nerd Font in the terminal); also stands in for nvim-web-devicons.
  {
    'nvim-mini/mini.icons',
    opts = {},
    init = function()
      package.preload['nvim-web-devicons'] = function()
        require('mini.icons').mock_nvim_web_devicons()
        return package.loaded['nvim-web-devicons']
      end
    end,
  },

  -- Highlight other occurrences of the word under the cursor (like VS Code)
  {
    'RRethy/vim-illuminate',
    config = function()
      require('illuminate').configure {
        providers = { 'lsp', 'treesitter', 'regex' },
        delay = 100,
        min_count_to_highlight = 2,
      }
    end,
  },

  -- Minimap with git, diagnostics and search markers
  {
    'Isrothy/neominimap.nvim',
    enabled = false,
    lazy = false,
    init = function()
      local api = vim.api

      local function contains_word(line, word)
        local init = 1
        while true do
          local first, last = line:find(word, init, true)
          if not first then
            return false
          end
          if not line:sub(first - 1, first - 1):match '[%w_]' and not line:sub(last + 1, last + 1):match '[%w_]' then
            return true
          end
          init = last + 1
        end
      end

      -- Lines containing the word under the cursor, like the word highlight of VS Code
      local kWordPriority = 30
      local word_handler = {
        name = 'Cursor word',
        mode = 'line',
        namespace = api.nvim_create_namespace 'neominimap_cursor_word',
        autocmds = {
          {
            event = { 'CursorHold', 'BufWinEnter', 'TabEnter' },
            opts = {
              desc = 'Update cursor word annotations',
              get_buffers = function()
                return api.nvim_get_current_buf()
              end,
            },
          },
        },
        init = function() end,
        get_annotations = function(bufnr)
          if bufnr ~= api.nvim_get_current_buf() then
            return {}
          end
          local word = vim.fn.expand '<cword>'
          if not word:match '^[%w_]+$' then
            return {}
          end
          local annotations = {}
          for lnum, line in ipairs(api.nvim_buf_get_lines(bufnr, 0, -1, false)) do
            if contains_word(line, word) then
              annotations[#annotations + 1] = {
                lnum = lnum,
                end_lnum = lnum,
                priority = kWordPriority,
                id = 1,
                highlight = 'NeominimapCursorWordLine',
              }
            end
          end
          return annotations
        end,
      }

      local function set_word_highlight()
        api.nvim_set_hl(0, 'NeominimapCursorWordLine', { bg = '#7a7a7a' })
      end
      set_word_highlight()
      api.nvim_create_autocmd('ColorScheme', { callback = set_word_highlight })

      vim.g.neominimap = {
        auto_enable = true,
        click = { enabled = true },
        search = { enabled = true, mode = 'sign' },
        handlers = { word_handler },
      }
    end,
  },

  -- "gc" to comment visual regions/lines
  { 'numToStr/Comment.nvim', opts = {} },

  -- Closes brackets and quotes; Enter between a pair opens an indented line, like VS Code.
  { 'windwp/nvim-autopairs', event = 'InsertEnter', opts = {} },

  -- Fuzzy finder for files, grep, LSP and the rest, see lua/search.lua
  {
    'folke/snacks.nvim',
    priority = 900,
    lazy = false,
    config = function()
      require('search').setup()
    end,
  },

  {
    -- Highlight, edit, and navigate code
    -- The master branch is frozen and breaks on Neovim 0.12+ (markdown injections); main is the maintained rewrite.
    'nvim-treesitter/nvim-treesitter',
    branch = 'main',
    lazy = false,
    dependencies = {
      { 'nvim-treesitter/nvim-treesitter-textobjects', branch = 'main' },
    },
    build = ':TSUpdate',
  },

  -- NOTE: Next Step on Your Neovim Journey: Add/Configure additional "plugins" for kickstart
  --       These are some example plugins that I've included in the kickstart repository.
  --       Uncomment any of the lines below to enable them.
  -- require 'kickstart.plugins.autoformat',
  -- require 'kickstart.plugins.debug',

  -- NOTE: The import below can automatically add your own plugins, configuration, etc from `lua/custom/plugins/*.lua`
  --    You can use this folder to prevent any conflicts with this init.lua if you're interested in keeping
  --    up-to-date with whatever is in the kickstart repo.
  --    Uncomment the following line and add your plugins to `lua/custom/plugins/*.lua` to get going.
  --
  --    For additional information see: https://github.com/folke/lazy.nvim#-structuring-your-plugins
  -- { import = 'custom.plugins' },
}, {})

-- [[ Setting options ]]
-- See `:help vim.o`
-- NOTE: You can change these options as you wish!

-- Set highlight on search
vim.o.hlsearch = false

-- Make line numbers default
vim.wo.number = true

-- Enable mouse mode
vim.o.mouse = 'a'

-- Sync clipboard between OS and Neovim.
--  Remove this option if you want your OS clipboard to remain independent.
--  See `:help 'clipboard'`
vim.o.clipboard = 'unnamedplus'

-- A tab is shown 4 columns wide; vim-sleuth still picks tabs or spaces per file
vim.o.tabstop = 4
vim.o.shiftwidth = 4
vim.o.softtabstop = 4

-- Enable break indent
vim.o.breakindent = true

-- Save undo history
vim.o.undofile = true

-- Case-insensitive searching UNLESS \C or capital in search
vim.o.ignorecase = true
vim.o.smartcase = true

-- Keep signcolumn on by default
vim.wo.signcolumn = 'yes'

-- Decrease update time
vim.o.updatetime = 250
vim.o.timeoutlen = 300

-- Set completeopt to have a better completion experience
vim.o.completeopt = 'menuone,noselect'

-- NOTE: You should make sure your terminal supports this
vim.o.termguicolors = true

-- [[ Basic Keymaps ]]

-- Keymaps for better default experience
-- See `:help vim.keymap.set()`
vim.keymap.set({ 'n', 'v' }, '<Space>', '<Nop>', { silent = true })

-- Remap for dealing with word wrap
vim.keymap.set('n', 'k', "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true })
vim.keymap.set('n', 'j', "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true })

-- Diagnostic keymaps
vim.keymap.set('n', '[d', function() vim.diagnostic.jump { count = -1, float = true } end, { desc = 'Go to previous diagnostic message' })
vim.keymap.set('n', ']d', function() vim.diagnostic.jump { count = 1, float = true } end, { desc = 'Go to next diagnostic message' })
vim.keymap.set('n', '<leader>e', vim.diagnostic.open_float, { desc = 'Open floating diagnostic message' })
vim.keymap.set('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Open diagnostics list' })
vim.keymap.set('n', '<leader>lg', function() vim.cmd 'LazyGit' end,{ desc = 'Open lazygit window' })

-- Rex owns Ctrl+W, so nvim windows use Ctrl+h/j/k/l. At the edge of nvim the focus moves to the next Rex pane.
local function focus_window(wincmd_key, rex_direction)
  local before = vim.api.nvim_get_current_win()
  vim.cmd('wincmd ' .. wincmd_key)
  if vim.api.nvim_get_current_win() == before then
    vim.fn.jobstart({ 'rex', 'focus', rex_direction }, { detach = true })
  end
end
for key, direction in pairs { h = 'left', j = 'down', k = 'up', l = 'right' } do
  vim.keymap.set('n', '<C-' .. key .. '>', function()
    focus_window(key, direction)
  end, { desc = 'Focus ' .. direction .. ' (nvim window, then Rex pane)' })
end

-- Autosave like VS Code "afterDelay": one second after the last change. Special buffers (help, pickers) are skipped.
local kAutosaveDelayMs = 1000
local autosave_timers = {}
vim.api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI', 'InsertLeave' }, {
  group = vim.api.nvim_create_augroup('Autosave', { clear = true }),
  callback = function(args)
    local buf = args.buf
    if vim.bo[buf].buftype ~= '' or not vim.bo[buf].modifiable or vim.bo[buf].readonly or vim.api.nvim_buf_get_name(buf) == '' then
      return
    end
    local timer = autosave_timers[buf] or vim.uv.new_timer()
    autosave_timers[buf] = timer
    timer:stop()
    timer:start(
      kAutosaveDelayMs,
      0,
      vim.schedule_wrap(function()
        if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].modified then
          vim.api.nvim_buf_call(buf, function()
            vim.cmd 'silent! update'
          end)
        end
      end)
    )
  end,
})

-- [[ Highlight on yank ]]
-- See `:help vim.hl.hl_op()`
local highlight_group = vim.api.nvim_create_augroup('YankHighlight', { clear = true })
vim.api.nvim_create_autocmd('TextYankPost', {
  callback = function()
    vim.hl.hl_op()
  end,
  group = highlight_group,
  pattern = '*',
})

-- [[ Configure Treesitter ]]
-- nvim-treesitter (main branch) only installs parsers; highlighting is started per buffer by Neovim itself.
require('nvim-treesitter').install {
  'c', 'cpp', 'go', 'lua', 'python', 'rust', 'tsx', 'javascript', 'typescript', 'vimdoc', 'vim', 'bash', 'markdown', 'markdown_inline',
}
vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('TreesitterStart', { clear = true }),
  callback = function(args)
    pcall(vim.treesitter.start, args.buf)
  end,
})

-- Text objects, moves and swaps (same keys as before).
require('nvim-treesitter-textobjects').setup {
  select = { lookahead = true },
  move = { set_jumps = true },
}
local select_object = function(query)
  return function()
    require('nvim-treesitter-textobjects.select').select_textobject(query, 'textobjects')
  end
end
for keys, query in pairs {
  aa = '@parameter.outer',
  ia = '@parameter.inner',
  af = '@function.outer',
  ['if'] = '@function.inner',
  ac = '@class.outer',
  ic = '@class.inner',
} do
  vim.keymap.set({ 'x', 'o' }, keys, select_object(query), { desc = 'Select ' .. query })
end
local move_to = function(direction, query)
  return function()
    require('nvim-treesitter-textobjects.move')[direction](query, 'textobjects')
  end
end
for keys, target in pairs {
  [']m'] = { 'goto_next_start', '@function.outer' },
  [']]'] = { 'goto_next_start', '@class.outer' },
  [']M'] = { 'goto_next_end', '@function.outer' },
  [']['] = { 'goto_next_end', '@class.outer' },
  ['[m'] = { 'goto_previous_start', '@function.outer' },
  ['[['] = { 'goto_previous_start', '@class.outer' },
  ['[M'] = { 'goto_previous_end', '@function.outer' },
  ['[]'] = { 'goto_previous_end', '@class.outer' },
} do
  vim.keymap.set({ 'n', 'x', 'o' }, keys, move_to(target[1], target[2]), { desc = 'Go to ' .. target[2] })
end
vim.keymap.set('n', '<leader>a', function()
  require('nvim-treesitter-textobjects.swap').swap_next '@parameter.inner'
end, { desc = 'Swap parameter with next' })
vim.keymap.set('n', '<leader>A', function()
  require('nvim-treesitter-textobjects.swap').swap_previous '@parameter.inner'
end, { desc = 'Swap parameter with previous' })

-- [[ Configure LSP ]]
--  This function gets run when an LSP connects to a particular buffer.
local on_attach = function(_, bufnr)
  -- NOTE: Remember that lua is a real programming language, and as such it is possible
  -- to define small helper and utility functions so you don't have to repeat yourself
  -- many times.
  --
  -- In this case, we create a function that lets us more easily define mappings specific
  -- for LSP related items. It sets the mode, buffer and description for us each time.
  local nmap = function(keys, func, desc)
    if desc then
      desc = 'LSP: ' .. desc
    end

    vim.keymap.set('n', keys, func, { buffer = bufnr, desc = desc })
  end

  nmap('<leader>rn', vim.lsp.buf.rename, '[R]e[n]ame')
  nmap('<leader>ca', vim.lsp.buf.code_action, '[C]ode [A]ction')

  nmap('gd', function() Snacks.picker.lsp_definitions() end, '[G]oto [D]efinition')
  nmap('gr', function() Snacks.picker.lsp_references() end, '[G]oto [R]eferences')
  nmap('gI', function() Snacks.picker.lsp_implementations() end, '[G]oto [I]mplementation')
  nmap('<leader>D', function() Snacks.picker.lsp_type_definitions() end, 'Type [D]efinition')
  nmap('<leader>ds', function() Snacks.picker.lsp_symbols() end, '[D]ocument [S]ymbols')
  nmap('<leader>ws', function() Snacks.picker.lsp_workspace_symbols() end, '[W]orkspace [S]ymbols')

  -- See `:help K` for why this keymap
  nmap('K', vim.lsp.buf.hover, 'Hover Documentation')
  nmap('<C-s>', vim.lsp.buf.signature_help, 'Signature Documentation')

  -- Lesser used LSP functionality
  nmap('gD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')
  nmap('<leader>wa', vim.lsp.buf.add_workspace_folder, '[W]orkspace [A]dd Folder')
  nmap('<leader>wr', vim.lsp.buf.remove_workspace_folder, '[W]orkspace [R]emove Folder')
  nmap('<leader>wl', function()
    print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
  end, '[W]orkspace [L]ist Folders')

  -- Create a command `:Format` local to the LSP buffer
  vim.api.nvim_buf_create_user_command(bufnr, 'Format', function(_)
    vim.lsp.buf.format()
  end, { desc = 'Format current buffer with LSP' })
end

-- document existing key chains
require('which-key').add {
  { '<leader>c', group = '[C]ode' },
  { '<leader>d', group = '[D]ocument' },
  { '<leader>h', group = 'Git [h]unks and blame' },
  { '<leader>t', group = '[T]oggle' },
  { '<leader>r', group = '[R]ename' },
  { '<leader>s', group = '[S]earch' },
  { '<leader>w', group = '[W]orkspace' },
}

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('LspKeymaps', { clear = true }),
  callback = function(event)
    on_attach(nil, event.buf)

    local client = vim.lsp.get_client_by_id(event.data.client_id)
    if client and client.name == 'clangd' then
      vim.keymap.set('n', '<leader>ch', function()
        local params = vim.lsp.util.make_text_document_params(event.buf)
        client:request('textDocument/switchSourceHeader', params, function(err, result)
          if err or not result then
            vim.notify('No matching header/source found', vim.log.levels.WARN)
            return
          end
          vim.cmd.edit(vim.uri_to_fname(result))
        end, event.buf)
      end, { buffer = event.buf, desc = 'Switch [C]++ [H]eader / source' })
    end
  end,
})

require('mason').setup()

-- Enable the following language servers
--  Feel free to add/remove any LSPs that you want here. They will automatically be installed.
--
--  Add any additional override configuration in the following tables. They will be passed to
--  the `settings` field of the server config. You must look up that documentation yourself.
--
--  If you want to override the default filetypes that your language server will attach to you can
--  define the property 'filetypes' to the map in question.
local servers = {
  -- clangd = {},
  -- gopls = {},
  -- pyright = {},
  -- rust_analyzer = {},
  -- tsserver = {},
  -- html = { filetypes = { 'html', 'twig', 'hbs'} },

  lua_ls = {
    Lua = {
      workspace = { checkThirdParty = false },
      telemetry = { enable = false },
    },
  },
}

-- clangd finds build/compile_commands.json by itself. The MSVC STL of VS 2026 needs clangd 20 or newer.
local clangd_exe = vim.uv.os_homedir() .. '/tools/clangd-23.1.0/clangd_23.1.0/bin/clangd.exe'
vim.lsp.config('clangd', {
  cmd = {
    vim.uv.fs_stat(clangd_exe) and clangd_exe or 'clangd',
    '--header-insertion=never',
    '--background-index',
    '--clang-tidy',
    '--completion-style=detailed',
  },
})
vim.lsp.enable 'clangd'

-- nvim-cmp supports additional completion capabilities, so broadcast that to servers
vim.lsp.config('*', { capabilities = require('cmp_nvim_lsp').default_capabilities() })
for server_name, settings in pairs(servers) do
  vim.lsp.config(server_name, { settings = settings, filetypes = settings.filetypes })
end

-- Installs the servers above; mason-lspconfig enables every installed server.
require('mason-lspconfig').setup {
  ensure_installed = vim.tbl_keys(servers),
}

-- SonarQube: standalone rules always; connected mode (server rules, same as VS Code) when SONAR_TOKEN is set.
local sonar_mason = vim.fn.stdpath 'data' .. '/mason/packages/sonarlint-language-server/extension/analyzers/'
-- Connected mode needs lua/local_settings.lua (not in git): { sonar = { server_url, connection_id, projects, compile_commands } }
local has_local_settings, local_settings = pcall(require, 'local_settings')
local sonar = has_local_settings and local_settings.sonar or {}
local sonar_connected = sonar.server_url ~= nil and (vim.env.SONAR_TOKEN or '') ~= ''
local sonar_settings = {
  pathToCompileCommands = sonar.compile_commands,
}
if sonar_connected then
  sonar_settings.connectedMode = {
    connections = {
      sonarqube = { { connectionId = sonar.connection_id, serverUrl = sonar.server_url } },
    },
  }
end
require('sonarlint').setup {
  server = {
    cmd = {
      'sonarlint-language-server',
      '-stdio',
      '-analyzers',
      sonar_mason .. 'sonarcfamily.jar',
    },
    settings = { sonarlint = sonar_settings },
    before_init = function(params, config)
      if not sonar_connected then
        return
      end
      local root = (params.rootPath or ''):gsub('\\', '/'):lower()
      config.settings.sonarlint.connectedMode.project = {
        connectionId = sonar.connection_id,
        projectKey = sonar.projects[root],
      }
    end,
  },
  filetypes = { 'c', 'cpp' },
}

-- Indenting comes from the filetype defaults of Neovim; new lines never continue comments.
vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('NewLines', { clear = true }),
  callback = function(args)
    vim.opt_local.formatoptions:remove { 'c', 'r', 'o' }
    -- Matches the Microsoft style of VS Code and clang-format: flat namespaces, `case` under `switch`, one indent after `(`.
    if args.match == 'c' or args.match == 'cpp' then
      vim.opt_local.cinoptions = 'N-s,g0,:0,l1,j1,(s,U1,Ws,m1,E-s'
    end
  end,
})

-- [[ Configure nvim-cmp ]]
-- See `:help cmp`
local cmp = require 'cmp'
local luasnip = require 'luasnip'
require('luasnip.loaders.from_vscode').lazy_load()
luasnip.config.setup {}

cmp.setup {
  snippet = {
    expand = function(args)
      luasnip.lsp_expand(args.body)
    end,
  },
  completion = {
    completeopt = 'menu,menuone,noinsert'
  },
  mapping = cmp.mapping.preset.insert {
    ['<C-n>'] = cmp.mapping.select_next_item(),
    ['<C-p>'] = cmp.mapping.select_prev_item(),
    ['<C-d>'] = cmp.mapping.scroll_docs(-4),
    ['<C-f>'] = cmp.mapping.scroll_docs(4),
    ['<C-Space>'] = cmp.mapping.complete {},
    ['<CR>'] = cmp.mapping.confirm {
      behavior = cmp.ConfirmBehavior.Replace,
      select = true,
    },
    ['<Tab>'] = cmp.mapping(function(fallback)
      if cmp.visible() then
        cmp.select_next_item()
      elseif luasnip.expand_or_locally_jumpable() then
        luasnip.expand_or_jump()
      else
        fallback()
      end
    end, { 'i', 's' }),
    ['<S-Tab>'] = cmp.mapping(function(fallback)
      if cmp.visible() then
        cmp.select_prev_item()
      elseif luasnip.locally_jumpable(-1) then
        luasnip.jump(-1)
      else
        fallback()
      end
    end, { 'i', 's' }),
  },
  sources = {
    { name = 'nvim_lsp' },
    { name = 'luasnip' },
  },
}

-- MDT debugger config
local dap = require('dap')
dap.adapters.cppdbg = {
  id = 'cppdbg',
  type = 'executable',
  command = vim.uv.os_homedir() .. '\\.vscode\\extensions\\ms-vscode.cpptools-1.29.3-win32-x64\\debugAdapters\\bin\\OpenDebugAD7.exe',
  options = {
    detached = false
  }
}

dap.configurations.cpp = {
  {
    name = "Launch bct",
    type = "cppdbg",
    request = "launch",
    program = function()
      return vim.fn.getcwd() .. '\\build\\3-Code\\1-BCT-Applicatie\\bct\\Debug\\bct.exe'
    end,
    cwd = '${workspaceFolder}',
    stopAtEntry = true,
  },
}

vim.keymap.set('n', '<F5>', function() require('dap').continue() end)
vim.keymap.set('n', '<F10>', function() require('dap').step_over() end)
vim.keymap.set('n', '<F11>', function() require('dap').step_into() end)
vim.keymap.set('n', '<F12>', function() require('dap').step_out() end)
vim.keymap.set('n', '<Leader>b', function() require('dap').toggle_breakpoint() end)
vim.keymap.set('n', '<Leader>B', function() require('dap').set_breakpoint() end)
vim.keymap.set('n', '<Leader>lp', function() require('dap').set_breakpoint(nil, nil, vim.fn.input('Log point message: ')) end)
vim.keymap.set('n', '<Leader>dr', function() require('dap').repl.open() end)
vim.keymap.set('n', '<Leader>dl', function() require('dap').run_last() end)
vim.keymap.set({'n', 'v'}, '<Leader>dh', function()
    require('dap.ui.widgets').hover()
end)
vim.keymap.set({'n', 'v'}, '<Leader>dp', function()
    require('dap.ui.widgets').preview()
end)
vim.keymap.set('n', '<Leader>df', function()
    local widgets = require('dap.ui.widgets')
    widgets.centered_float(widgets.frames)
end)
vim.keymap.set('n', '<Leader>ds', function()
    local widgets = require('dap.ui.widgets')
    widgets.centered_float(widgets.scopes)
end)

-- The line beneath this is called `modeline`. See `:help modeline`
-- vim: ts=2 sts=2 sw=2 et
