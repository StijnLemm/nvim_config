-- The whole commit that changed the cursor line: message, file list and diffs in a tab of its own, closed with q.
-- The diffs are gitsigns buffers, so this works again from inside them to dig further back.
local M = {}

local function close_view()
  if vim.t.commit_view then
    vim.cmd 'tabclose'
    return true
  end
  return false
end

-- Gitsigns maps q in the file list and the commit message to closing only that window.
local function map_close(window)
  local buffer = vim.api.nvim_win_get_buf(window)
  local filetype = vim.bo[buffer].filetype
  if filetype == 'gitsigns-diff' or filetype == 'gitcommit' then
    vim.keymap.set('n', 'q', close_view, { buffer = buffer, desc = 'Close commit view' })
  end
end

-- The commit message is the first row of the file list; selecting it shows author, date and description.
local function show_message()
  for _, window in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.bo[vim.api.nvim_win_get_buf(window)].filetype == 'gitsigns-diff' then
      vim.api.nvim_set_current_win(window)
      vim.api.nvim_win_set_cursor(window, { 1, 0 })
      return vim.fn.maparg('<CR>', 'n', false, true).callback()
    end
  end
end

local function open(sha)
  require('gitsigns').diff(sha, nil, { commit = true }, function(err)
    vim.schedule(function()
      if err then
        return vim.notify(err, vim.log.levels.WARN)
      end
      vim.t.commit_view = true
      vim.tbl_map(map_close, vim.api.nvim_tabpage_list_wins(0))
      show_message()
    end)
  end)
end

vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('CommitView', { clear = true }),
  pattern = { 'gitsigns-diff', 'gitcommit' },
  callback = function(args)
    vim.schedule(function()
      local window = vim.fn.bufwinid(args.buf)
      if window ~= -1 and vim.t.commit_view then
        map_close(window)
      end
    end)
  end,
})

function M.open_for_line()
  local buffer = vim.api.nvim_get_current_buf()
  local line = vim.api.nvim_win_get_cursor(0)[1]
  local cache = require('gitsigns.cache').cache[buffer]
  if not cache then
    return vim.notify 'This file is not tracked by git'
  end
  require('gitsigns.async').run(function()
    local blame = cache:get_blame(line)
    require('gitsigns.async').schedule()
    local sha = blame and blame.commit.sha
    if not sha or sha:match '^0+$' then
      return vim.notify 'This line is not committed yet'
    end
    open(sha)
  end):raise_on_error()
end

-- q keeps recording macros everywhere outside a commit view.
vim.keymap.set('n', 'q', function()
  return vim.t.commit_view and '<Cmd>tabclose<CR>' or 'q'
end, { expr = true, desc = 'Close commit view, else record macro' })

return M
