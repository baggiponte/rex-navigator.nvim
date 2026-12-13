-- Run from the repository root: nvim --headless -u NONE -l tests/run.lua
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.cmd.runtime('plugin/rex-navigator.lua')

local saved = {
  system = vim.system,
  notify = vim.notify,
  session = vim.env.REX_SESSION,
  block = vim.env.REX_BLOCK,
  rex = rawget(_G, 'rex'),
  bin = vim.env.REX_BIN_DIR,
}
local calls, notices, failures = {}, {}, 0
-- requests: lines written to the persistent helper's stdin.
-- respond(line) decides the helper's reply; nil means no reply.
local requests, respond = {}, nil

local function equal(actual, expected)
  assert(vim.deep_equal(actual, expected), vim.inspect(actual) .. ' ~= ' .. vim.inspect(expected))
end

local function test(name, run)
  vim.cmd.only()
  vim.env.REX_SESSION = nil
  vim.env.REX_BLOCK = 'block:test'
  vim.env.REX_BIN_DIR = '/Applications/Rex Server'
  calls, notices, requests = {}, {}, {}
  respond = function()
    return 'ok'
  end
  vim.system = function(argv, opts, on_exit)
    calls[#calls + 1] = { argv = argv, opts = opts, on_exit = on_exit }
    if opts and opts.stdin then
      local process = { killed = false }
      function process.write(_, data)
        requests[#requests + 1] = data
        local reply = respond(data)
        if reply then
          opts.stdout(nil, reply .. '\n')
        end
      end
      function process.kill(self)
        self.killed = true
        on_exit({ code = 143 })
      end
      calls[#calls].process = process
      return process
    end
    return {
      wait = function(_, timeout)
        equal(timeout, 3000)
        return { code = 0, stderr = '' }
      end,
    }
  end
  vim.notify = function(message)
    notices[#notices + 1] = message
  end
  for _, mode in ipairs({ 'n', 't' }) do
    for _, key in ipairs({ 'h', 'j', 'k', 'l' }) do
      pcall(vim.keymap.del, mode, '<C-' .. key .. '>')
    end
  end
  package.loaded['rex-navigator'] = nil
  local ok, err = xpcall(function()
    run(require('rex-navigator'))
  end, debug.traceback)
  _G.rex = saved.rex
  if ok then
    print('PASS ' .. name)
  else
    failures = failures + 1
    print('FAIL ' .. name .. '\n' .. err)
  end
end

test('Neovim windows take precedence in all four directions', function(plugin)
  plugin.setup()
  local right = vim.api.nvim_get_current_win()
  vim.cmd.vsplit()
  local left = vim.api.nvim_get_current_win()
  equal(plugin.navigate('l'), true)
  equal(vim.api.nvim_get_current_win(), right)
  equal(plugin.navigate('h'), true)
  equal(vim.api.nvim_get_current_win(), left)
  vim.cmd.only()
  local bottom = vim.api.nvim_get_current_win()
  vim.cmd.split()
  local top = vim.api.nvim_get_current_win()
  plugin.navigate('j')
  equal(vim.api.nvim_get_current_win(), bottom)
  plugin.navigate('k')
  equal(vim.api.nvim_get_current_win(), top)
  equal(#calls, 0)
end)

local function helper_argv(executable, script)
  return {
    executable,
    '--autostart=false',
    '--timeout',
    '2s',
    'do',
    '-b',
    vim.env.REX_BLOCK,
    '-e',
    script,
    'serve=true',
  }
end

local function handoff_argv(executable, direction, wrap, script)
  return {
    executable,
    '--autostart=false',
    '--timeout',
    '2s',
    'do',
    '-b',
    vim.env.REX_BLOCK,
    '-e',
    script,
    'direction=' .. direction,
    'wrap=' .. tostring(wrap),
  }
end

local function handoff_script(argv)
  for i, arg in ipairs(argv) do
    if arg == '-e' then
      local script = argv[i + 1]
      assert(type(script) == 'string' and script ~= '', 'expected Lua script after -e')
      return script
    end
  end
  error('missing -e in Rex argv')
end

test('all four edges use only the source block without shell quoting', function(plugin)
  plugin.setup()
  -- Even values that look like Lua remain separate argv entries.
  vim.env.REX_BLOCK = [[block:'; error('injected')]]
  local sent = {}
  for key, direction in pairs({ h = 'left', j = 'down', k = 'up', l = 'right' }) do
    equal(plugin.navigate(key), true)
    sent[#sent + 1] = direction .. ' true\n'
  end
  equal(#calls, 1)
  local script = handoff_script(calls[1].argv)
  assert(type(script) == 'string' and script ~= '')
  equal(calls[1].argv, helper_argv('/Applications/Rex Server/rex', script))
  equal(requests, sent)
  assert(not script:find(vim.env.REX_BLOCK, 1, true))
end)

test('handoff ignores a legacy session ID', function(plugin)
  vim.env.REX_SESSION = 'session:stale'
  equal(plugin.navigate('l'), true)
  local argv = calls[1].argv
  local script = handoff_script(argv)
  equal(argv, helper_argv('/Applications/Rex Server/rex', script))
  assert(not vim.list_contains(argv, vim.env.REX_SESSION))
  assert(not script:find(vim.env.REX_SESSION, 1, true))
end)

test('commands and Plug mappings are available with only REX_BLOCK', function(plugin)
  plugin.setup()
  equal(vim.fn.maparg('<C-h>', 'n'), '<Plug>(RexNavigateLeft)')
  vim.cmd.RexNavigateRight()
  equal(requests[1], 'right true\n')
  assert(vim.fn.maparg('<Plug>(RexNavigateUp)', 'n') ~= '')
end)

test('commands work before setup() and setup() validates options', function(plugin)
  vim.cmd.RexNavigateLeft()
  equal(requests[1], 'left true\n')
  local ok, err = pcall(plugin.setup, { wrap = 'no' })
  assert(not ok and err:find('"wrap" must be a boolean', 1, true), err)
  ok, err = pcall(plugin.setup, 'x')
  assert(not ok and err:find('expects a table, got string', 1, true), err)
  ok, err = pcall(plugin.setup, { mapings = false })
  assert(not ok and err:find('unknown option "mapings"', 1, true), err)
end)

test('custom executable, no wrapping, and opt-out mappings', function(plugin)
  plugin.setup({ mappings = false, wrap = false, rex_cmd = '/custom/rex' })
  equal(vim.fn.maparg('<C-h>', 'n'), '')
  equal(vim.fn.maparg('<C-h>', 't'), '')
  plugin.navigate('k')
  equal(calls[1].argv, helper_argv('/custom/rex', handoff_script(calls[1].argv)))
  equal(requests[1], 'up false\n')
end)

test('persistent helper is reused, restarted after exit, and closed on exit', function(plugin)
  plugin.setup()
  equal(plugin.navigate('l'), true)
  equal(plugin.navigate('h'), true)
  equal(#calls, 1)
  calls[1].on_exit({ code = 0 })
  equal(plugin.navigate('j'), true)
  equal(#calls, 2)
  equal(requests, { 'right true\n', 'left true\n', 'down true\n' })
  vim.api.nvim_exec_autocmds('VimLeavePre', {})
  equal(calls[2].process.killed, true)
end)

test('helper errors warn without falling back to a second handoff', function(plugin)
  plugin.setup()
  respond = function()
    return 'err focus disconnected'
  end
  equal(plugin.navigate('l'), false)
  equal(#calls, 1)
  equal(notices, { 'rex-navigator: focus disconnected' })
end)

test('helper that dies before answering falls back to a one-shot handoff', function(plugin)
  plugin.setup()
  respond = function()
    calls[1].on_exit({ code = 1 })
  end
  equal(plugin.navigate('l'), true)
  equal(#calls, 2)
  equal(calls[2].argv, handoff_argv('/Applications/Rex Server/rex', 'right', true, handoff_script(calls[1].argv)))
  equal(calls[2].opts, { text = true })
end)

test('helper timeouts warn, stop the helper, and do not retry', function(plugin)
  plugin.setup()
  respond = function() end
  local wait = vim.wait
  vim.wait = function(timeout, condition)
    equal(timeout, 2000)
    return condition()
  end
  local ok, err = pcall(plugin.navigate, 'l')
  vim.wait = wait
  assert(ok, err)
  equal(err, false)
  equal(#calls, 1)
  equal(calls[1].process.killed, true)
  assert(notices[1]:find('did not answer', 1, true))
end)

test('helper that cannot start falls back to a one-shot handoff', function(plugin)
  plugin.setup()
  local system = vim.system
  vim.system = function(argv, opts, on_exit)
    if opts and opts.stdin then
      error('spawn failed')
    end
    return system(argv, opts, on_exit)
  end
  equal(plugin.navigate('l'), true)
  equal(#calls, 1)
  assert(vim.list_contains(calls[1].argv, 'direction=right'))
end)

test('terminal mappings can be disabled independently', function(plugin)
  plugin.setup({ terminal = false })
  assert(vim.fn.maparg('<C-h>', 'n') ~= '')
  equal(vim.fn.maparg('<C-h>', 't'), '')
end)

test('fzf retains terminal selection keys', function(plugin)
  plugin.setup()
  vim.bo.filetype = 'fzf'
  local mapping = vim.fn.maparg('<C-j>', 't', false, true)
  equal(mapping.callback(), '<C-j>')
  vim.bo.filetype = ''
end)

test('terminal_passthrough accepts custom filetypes', function(plugin)
  plugin.setup({ terminal_passthrough = { 'lazygit' } })
  local mapping = vim.fn.maparg('<C-k>', 't', false, true)
  vim.bo.filetype = 'lazygit'
  equal(mapping.callback(), '<C-k>')
  vim.bo.filetype = 'fzf'
  equal(mapping.callback(), '<C-\\><C-n><Cmd>RexNavigateUp<CR>')
  vim.bo.filetype = ''
end)

test('terminal_passthrough accepts a predicate', function(plugin)
  local seen
  plugin.setup({
    terminal_passthrough = function(buf)
      seen = buf
      return vim.b[buf].keep_keys == true
    end,
  })
  local mapping = vim.fn.maparg('<C-l>', 't', false, true)
  equal(mapping.callback(), '<C-\\><C-n><Cmd>RexNavigateRight<CR>')
  equal(seen, vim.api.nvim_get_current_buf())
  vim.b.keep_keys = true
  equal(mapping.callback(), '<C-l>')
  vim.b.keep_keys = nil
end)

test('terminal_passthrough is validated', function(plugin)
  local ok, err = pcall(plugin.setup, { terminal_passthrough = 'fzf' })
  assert(not ok and err:find('"terminal_passthrough" must be a table or function, got string', 1, true), err)
  ok, err = pcall(plugin.setup, { terminal_passthrough = { 'fzf', 1 } })
  assert(not ok and err:find('must list filetype strings, got number at index 2', 1, true), err)
  ok, err = pcall(plugin.setup, { terminal_passthrough = { ft = 'fzf' } })
  assert(not ok and err:find('must be a list of filetypes', 1, true), err)
end)

test('ordinary terminal mappings leave terminal mode and run navigation', function(plugin)
  plugin.setup()
  vim.bo.filetype = ''
  for key, direction in pairs({ h = 'Left', j = 'Down', k = 'Up', l = 'Right' }) do
    local mapping = vim.fn.maparg('<C-' .. key .. '>', 't', false, true)
    equal(mapping.callback(), '<C-\\><C-n><Cmd>RexNavigate' .. direction .. '<CR>')
  end
end)

test('without a source block, mappings are untouched and only Neovim windows are navigated', function(plugin)
  local existing = '<Cmd>echo "existing"<CR>'
  vim.keymap.set({ 'n', 't' }, '<C-h>', existing)
  for _, session in ipairs({ false, 'session:legacy' }) do
    vim.env.REX_SESSION = session or nil
    for _, block in ipairs({ false, '' }) do
      vim.env.REX_BLOCK = block or nil
      plugin.setup()
      equal(vim.fn.maparg('<C-h>', 'n'), existing)
      equal(vim.fn.maparg('<C-h>', 't'), existing)
      equal(plugin.navigate('h'), false)
    end
  end
  local right = vim.api.nvim_get_current_win()
  vim.cmd.vsplit()
  vim.cmd.RexNavigateRight()
  equal(vim.api.nvim_get_current_win(), right)
  equal(#calls, 0)
  equal(#notices, 0)
end)

test('PATH fallback works without REX_BIN_DIR', function(plugin)
  vim.env.REX_BIN_DIR = nil
  plugin.setup()
  plugin.navigate('h')
  equal(calls[1].argv[1], 'rex')
end)

test('CLI failures and missing executables are reported, not thrown', function(plugin)
  plugin.setup()
  vim.system = function()
    return {
      wait = function()
        return { code = 1, stderr = 'disconnected' }
      end,
    }
  end
  equal(plugin.navigate('h'), false)
  assert(notices[1]:find('disconnected', 1, true))
  vim.system = function()
    error('executable not found')
  end
  equal(plugin.navigate('h'), false)
  assert(notices[2]:find('executable not found', 1, true))
end)

test('checkhealth reports setup, Rex context, CLI, and mappings', function(plugin)
  local saved_health = vim.health
  local reports = {}
  local function record(level)
    return function(message)
      reports[#reports + 1] = level .. ' ' .. message
    end
  end
  vim.health = {
    start = record('start'),
    ok = record('ok'),
    warn = record('warn'),
    error = record('error'),
    info = record('info'),
  }
  local ok, err = pcall(function()
    package.loaded['rex-navigator.health'] = nil
    local health = require('rex-navigator.health')
    health.check()
    assert(
      vim.tbl_contains(reports, 'warn setup() was not called; Ctrl-h/j/k/l are not mapped'),
      vim.inspect(reports)
    )

    reports = {}
    plugin.setup({ rex_cmd = vim.v.progpath })
    health.check()
    assert(vim.tbl_contains(reports, 'ok setup() was called'), vim.inspect(reports))
    assert(vim.tbl_contains(reports, 'ok REX_BLOCK is set'), vim.inspect(reports))
    assert(vim.tbl_contains(reports, 'ok <C-l> -> <Plug>(RexNavigateRight)'), vim.inspect(reports))
    assert(vim.tbl_contains(reports, 'ok Rex CLI: ' .. vim.fn.exepath(vim.v.progpath)), vim.inspect(reports))

    reports = {}
    plugin.setup({ rex_cmd = '/missing/rex' })
    health.check()
    assert(vim.tbl_contains(reports, 'error Rex CLI not found: /missing/rex'), vim.inspect(reports))

    vim.env.REX_SESSION = 'session:legacy'
    for _, block in ipairs({ false, '' }) do
      reports = {}
      vim.env.REX_BLOCK = block or nil
      health.check()
      assert(
        vim.tbl_contains(reports, 'warn No Rex source pane (REX_BLOCK is unset or empty)'),
        vim.inspect(reports)
      )
      assert(not vim.tbl_contains(reports, 'error Rex CLI not found: /missing/rex'), vim.inspect(reports))
    end
  end)
  vim.health = saved_health
  assert(ok, err)
end)

dofile('tests/handoff.lua')(test, equal, function()
  return handoff_script(calls[1].argv)
end)
dofile('tests/companion.lua')(test, equal)

vim.system, vim.notify = saved.system, saved.notify
vim.env.REX_SESSION, vim.env.REX_BLOCK = saved.session, saved.block
vim.env.REX_BIN_DIR = saved.bin
if failures > 0 then
  vim.cmd.cquit()
end
print('All tests passed')
vim.cmd.qa()
