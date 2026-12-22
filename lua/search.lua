-- All fuzzy finding (snacks.picker). Files are ranked on how well the text matches, then on how recently they were used.
local M = {}

local kLowPriorityPaths = { '32-third-party/', 'build/', 'windows-' }
local kLowPriorityPenalty = 0.5

local recency = {}

local function path_key(path)
  return vim.fs.normalize(path):lower()
end

-- Higher is more recent. Buffers of this session go above the files remembered from earlier sessions (shada).
local function refresh_recency()
  local paths = {}
  local buffers = vim.fn.getbufinfo { buflisted = 1 }
  table.sort(buffers, function(a, b)
    return a.lastused > b.lastused
  end)
  for _, buffer in ipairs(buffers) do
    if buffer.name ~= '' then
      paths[#paths + 1] = buffer.name
    end
  end
  vim.list_extend(paths, vim.v.oldfiles)

  recency = {}
  for index, path in ipairs(paths) do
    local key = path_key(path)
    recency[key] = recency[key] or (#paths - index + 1)
  end
end

-- Runs for every match on every keystroke, so it only compares strings prepared by `prepare_file`.
local function term_quality(term, item)
  local word = term.word
  if term.is_path then
    if vim.endswith(item.lower, word) then
      return 5
    end
    return item.lower:find(word, 1, true) and 3 or 0
  end
  if word == item.name or word == item.stem then
    return 5
  end
  local at = item.name:find(word, 1, true)
  if at then
    return at == 1 and 4 or 3
  end
  if item.dirs:find(term.dir, 1, true) then
    return 3
  end
  if item.dirs:find(term.dir_start, 1, true) then
    return 2
  end
  return item.lower:find(word, 1, true) and 1 or 0
end

local parsed_pattern, parsed_terms = nil, {}

local function terms_of(pattern)
  if pattern ~= parsed_pattern then
    parsed_pattern, parsed_terms = pattern, {}
    for word in pattern:lower():gmatch '%S+' do
      word = word:gsub("^['^]", ''):gsub("[$']$", '')
      if word ~= '' and word ~= '|' and not vim.startswith(word, '!') then
        parsed_terms[#parsed_terms + 1] = {
          word = word,
          is_path = word:find('/', 1, true) ~= nil,
          dir = '/' .. word .. '/',
          dir_start = '/' .. word,
        }
      end
    end
  end
  return parsed_terms
end

local function prepare_file(item)
  item.file = item.file:gsub('\\', '/')
  item.text = item.file
  item.lower = item.file:lower()
  item.name = item.lower:match '[^/]*$'
  item.stem = item.name:match '^(.+)%.[^.]*$' or item.name
  item.dirs = '/' .. item.lower:sub(1, -#item.name - 1)
  item.penalty = 0
  for _, part in ipairs(kLowPriorityPaths) do
    if item.lower:find(part, 1, true) then
      item.penalty = kLowPriorityPenalty
      break
    end
  end
  item.recent_rank = recency[(item.cwd .. '/' .. item.file):lower()] or 0
end

local function rank_file(matcher, item)
  local quality = -item.penalty
  local terms = terms_of(matcher.pattern)
  for i = 1, #terms do
    quality = quality + term_quality(terms[i], item)
  end
  item.quality = quality
end

-- Accepts Windows paths in the search box.
local function forward_slashes(_, filter)
  filter.pattern = filter.pattern:gsub('\\', '/')
end

local function files_source()
  return {
    hidden = true,
    matcher = { sort_empty = true, on_match = rank_file },
    sort = { fields = { 'quality:desc', 'recent_rank:desc', 'score:desc', '#text', 'idx' } },
    filter = { transform = forward_slashes },
    transform = prepare_file,
  }
end

local function set_recent(item)
  if item.recent_rank == nil then
    local path = Snacks.picker.util.path(item)
    item.recent_rank = path and recency[path_key(path)] or 0
  end
end

local function grep_source()
  return {
    hidden = true,
    matcher = {
      sort_empty = true,
      on_match = function(_, item)
        set_recent(item)
      end,
    },
    sort = { fields = { 'recent_rank:desc', 'score:desc', 'idx' } },
  }
end

local function pick(source, opts)
  return function()
    refresh_recency()
    Snacks.picker[source](opts and opts() or nil)
  end
end

local function git_root()
  return { cwd = vim.fs.root(0, '.git') or vim.fn.getcwd() }
end

function M.setup()
  -- <C-u> and <C-d> keep their insert mode meaning in the search box.
  local input_keys = { ['<c-u>'] = false, ['<c-d>'] = false }

  require('snacks').setup {
    picker = {
      sources = { files = files_source(), grep = grep_source(), grep_word = grep_source() },
      icons = { files = { enabled = false } },
      win = { input = { keys = input_keys } },
    },
  }

  local function map(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { desc = desc })
  end
  map('n', '<leader>sf', pick 'files', '[S]earch [F]iles (recent first)')
  map('n', '<leader>sF', pick('files', function()
    return { ignored = true }
  end), '[S]earch [F]iles (also ignored)')
  map('n', '<leader><space>', pick 'buffers', '[ ] Find existing buffers')
  map('n', '<leader>?', pick 'recent', '[?] Find recently opened files')
  map('n', '<leader>/', pick 'lines', '[/] Fuzzily search in current buffer')
  map('n', '<leader>sg', pick 'grep', '[S]earch by [G]rep')
  map('n', '<leader>sa', pick 'grep', '[S]earch by grep with [A]rgs: text -- -g *.cpp')
  map('n', '<leader>sG', pick('grep', git_root), '[S]earch by [G]rep on Git Root')
  map({ 'n', 'x' }, '<leader>sw', pick 'grep_word', '[S]earch current [W]ord')
  map('n', '<leader>sh', pick 'help', '[S]earch [H]elp')
  map('n', '<leader>sd', pick 'diagnostics', '[S]earch [D]iagnostics')
  map('n', '<leader>sr', function()
    Snacks.picker.resume()
  end, '[S]earch [R]esume')
end

return M
