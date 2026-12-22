-- Inline preview of the uncommitted change on the cursor line.
local M = {}

-- Virtual lines are drawn without scrolling, so at the top or bottom of the window they are off screen.
-- This moves the view just enough to show them, without moving the cursor.
local function reveal(marks)
  for _, mark in ipairs(marks) do
    local row, details = mark[2], mark[4]
    if details.virt_lines then
      local topline = vim.fn.line 'w0'
      if details.virt_lines_above and row + 1 == topline then
        vim.fn.winrestview { topfill = #details.virt_lines }
      elseif not details.virt_lines_above and row + 1 >= topline then
        -- The height of a range leaves out the virtual lines below its last line.
        local used = vim.api.nvim_win_text_height(0, { start_row = topline - 1, end_row = row }).all + #details.virt_lines
        local hidden = math.min(used - vim.api.nvim_win_get_height(0), vim.fn.winline() - 1)
        if hidden > 0 then
          vim.cmd('normal! ' .. hidden .. vim.keycode '<C-e>')
        end
      end
    end
  end
end

local function marks_in(namespace)
  return vim.api.nvim_buf_get_extmarks(0, namespace, 0, -1, { details = true })
end

function M.show()
  require('gitsigns').preview_hunk_inline(function()
    vim.schedule(function()
      local namespace = vim.api.nvim_get_namespaces().gitsigns_preview_inline
      local marks = namespace and marks_in(namespace) or {}
      if #marks == 0 then
        return vim.notify 'No uncommitted change on this line (<leader>hb shows the commit)'
      end
      reveal(marks)
    end)
  end)
end

return M
