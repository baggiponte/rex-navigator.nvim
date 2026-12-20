-- Process names that receive Ctrl-h/j/k/l instead of moving Rex focus.
local handlers = { nvim = true }

local function handles_navigation(p)
  return p and handlers[p.name] == true
end

local function editor_in_foreground_group(foreground)
  if not foreground or not foreground.pid then
    return false
  end

  -- Explicit columns work on macOS and Linux; no shell or command-line args.
  local result = rex.exec({ 'ps', '-A', '-o', 'pid=', '-o', 'pgid=', '-o', 'state=', '-o', 'comm=' }, {
    timeout = 0.5,
  })
  if not result or not result.ok or result.timed_out then
    return false
  end

  local groups, editors = {}, {}
  for line in result.stdout:gmatch('[^\r\n]+') do
    local pid, group, state, command = line:match('^%s*(%d+)%s+(%d+)%s+(%S+)%s+(.+)$')
    if pid then
      group = tonumber(group)
      groups[tonumber(pid)] = group
      local name = command:gsub('%s+$', ''):match('([^/]+)$')
      if not state:match('^[TXZtxz]') and handles_navigation({ name = name }) then
        editors[group] = true
      end
    end
  end
  return editors[groups[foreground.pid]] == true
end

-- Neovim uses raw mode (ISIG cleared); cooked/shell prompts keep signals on,
-- so they cannot be a wrapped Neovim and skip the ps scan.
local function raw_input(ctx)
  local mode, err = rex.block.call('com.superlogical.terminal', 'input_mode', {
    session_id = ctx.session_id,
    block_id = ctx.block_id,
  })
  return not mode or err ~= nil or mode.signals ~= true
end

local function editor_running(ctx)
  local process, err = rex.block.call('com.superlogical.terminal', 'process', {
    session_id = ctx.session_id,
    block_id = ctx.block_id,
  })
  if not process or err then
    return false
  end

  if handles_navigation(process.foreground) then
    return true
  end
  -- The nvim fast path covers embedded :terminal buffers. Ancestors cover
  -- a child running on the same PTY as Neovim.
  for _, ancestor in ipairs(process.ancestors or {}) do
    if handles_navigation(ancestor) then
      return true
    end
  end
  return raw_input(ctx) and editor_in_foreground_group(process.foreground)
end

local function source_focused(ctx)
  local view, err = rex.session.view({ session_id = ctx.session_id })
  if not view or err or not view.active_window_id then
    return false
  end
  for _, window in ipairs(view.windows or {}) do
    if window.window_id == view.active_window_id then
      return window.focused_block_id == ctx.block_id
    end
  end
  return false
end

-- Runs on the server against ctx.block_id and bypasses Rex bindings (no recursion).
local function send_key(ctx, key)
  local result, err = rex.call('block.event', {
    session_id = ctx.session_id,
    block_id = ctx.block_id,
    event = {
      type = 'key',
      payload = {
        key = 'key_' .. key,
        mods = 'ctrl',
        consumed_mods = '',
        text = '',
        unshifted_codepoint = key:byte(),
        composing = false,
        action = 'press',
      },
    },
  })
  if not result or err then
    error(err or 'block.event returned no result', 0)
  end
end

-- Acts on the currently focused block (no block_id arg); caller checks source_focused first.
local function focus(ctx, direction, wrap)
  local result, err = rex.session.focus_direction({
    session_id = ctx.session_id,
    direction = direction,
    wrap = wrap,
  })
  if not result or err then
    error(err or 'session.focus_direction returned no result', 0)
  end
end

-- Per-pane guard: rex.exec yields, so drop overlapping keys for the same pane.
local in_flight = {}

local function navigate(ctx, key, direction, wrap)
  if not ctx or not ctx.session_id or ctx.session_id == '' or not ctx.block_id or ctx.block_id == '' then
    return
  end
  local blocks = in_flight[ctx.session_id] or {}
  if blocks[ctx.block_id] then
    return
  end
  in_flight[ctx.session_id] = blocks
  blocks[ctx.block_id] = true

  local ok, err = pcall(function()
    local editor = editor_running(ctx)
    if not source_focused(ctx) then
      return
    end
    if editor then
      send_key(ctx, key)
    else
      focus(ctx, direction, wrap)
    end
  end)
  blocks[ctx.block_id] = nil
  if next(blocks) == nil then
    in_flight[ctx.session_id] = nil
  end
  if not ok then
    error(err, 0)
  end
end

local M = {}

function M.setup(options)
  options = options or {}
  handlers = { nvim = true }
  for _, name in ipairs(options.passthrough or {}) do
    handlers[name] = true
  end
  for key, direction in pairs({ h = 'left', j = 'down', k = 'up', l = 'right' }) do
    local navigation_key, navigation_direction = key, direction
    local action = 'rex_navigate_' .. direction
    rex.action({
      name = action,
      title = 'Navigate ' .. direction .. ' through Neovim and Rex',
      category = 'Navigation',
      repeats = true,
      run = function(ctx)
        navigate(ctx, navigation_key, navigation_direction, options.wrap ~= false)
      end,
    })
    rex.bind('ctrl+' .. key, action)
  end
end

return M
