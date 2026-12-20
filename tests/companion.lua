return function(test, equal)
  local function focused_view(block)
    return {
      active_window_id = 'window:active',
      windows = { { window_id = 'window:active', focused_block_id = block } },
    }
  end

  local function key_event(ctx, key)
    return {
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
    }
  end

  local function fixture(options, load)
    local f = {
      ctx = { session_id = 'session:test', block_id = 'block:test' },
      process = { foreground = { name = 'nvim', pid = 100 } },
      result = { ok = true, code = 0, stdout = '', stderr = '', timed_out = false },
      actions = {},
      bindings = {},
      logs = {},
      sent = {},
      focused = {},
      process_calls = {},
      mode_calls = {},
      -- Raw mode, as with Neovim under a wrapper: the ps scan still runs.
      input_mode = { canonical = false, echo = false, signals = false },
      view_calls = {},
      exec_calls = 0,
      views = { ['session:test'] = focused_view('block:test') },
    }
    _G.rex = {
      action = function(action)
        equal(action.repeats, true)
        f.actions[action.name] = action.run
      end,
      bind = function(key, action)
        f.bindings[key] = action
      end,
      log = function(level, message)
        f.logs[#f.logs + 1] = { level = level, message = message }
      end,
      block = {
        call = function(creator, method, args)
          equal(creator, 'com.superlogical.terminal')
          if method == 'input_mode' then
            f.mode_calls[#f.mode_calls + 1] = args
            return f.input_mode, f.input_mode_error
          end
          equal(method, 'process')
          f.process_calls[#f.process_calls + 1] = args
          return f.process, f.process_error
        end,
      },
      exec = function(argv, opts)
        equal(argv, { 'ps', '-A', '-o', 'pid=', '-o', 'pgid=', '-o', 'state=', '-o', 'comm=' })
        equal(opts, { timeout = 0.5 })
        f.exec_calls = f.exec_calls + 1
        if f.on_exec then
          f.on_exec()
        end
        return f.result, f.exec_error
      end,
      session = {
        view = function(args)
          f.view_calls[#f.view_calls + 1] = args
          return f.views[args.session_id], f.view_error
        end,
        focus_direction = function(args)
          f.focused[#f.focused + 1] = args
          return { revision = 1 }, f.focus_error
        end,
      },
      call = function(method, args)
        equal(method, 'block.event')
        f.sent[#f.sent + 1] = args
        return {}, f.call_error
      end,
    }
    if load then
      load(options)
    else
      dofile('rex/navigator.lua').setup(options)
    end
    f.run = function(direction, ctx)
      return f.actions['rex_navigate_' .. (direction or 'right')](ctx or f.ctx)
    end
    return f
  end

  local function shell(f)
    f.process = { foreground = { name = 'sh', pid = 100 } }
    -- The reported PID need not equal its process group ID.
    f.result.stdout = '100 90 S /bin/sh\n110 90 S+ /usr/local/bin/nvim\n'
  end

  test('companion direct Neovim and ancestors use fast path with explicit context', function()
    local f = fixture()
    for key, direction in pairs({ h = 'left', j = 'down', k = 'up', l = 'right' }) do
      equal(f.bindings['ctrl+' .. key], 'rex_navigate_' .. direction)
      f.process = { foreground = { name = 'nvim', pid = 100 } }
      f.run(direction)
      equal(f.sent[#f.sent], key_event(f.ctx, key))
      f.process = { foreground = { name = 'child' }, ancestors = { { name = 'sh' }, { name = 'nvim' } } }
      f.run(direction)
      equal(f.sent[#f.sent], key_event(f.ctx, key))
    end
    equal(f.exec_calls, 0)
    equal(#f.process_calls, 8)
    equal(#f.view_calls, 8)
    for _, args in ipairs(f.process_calls) do
      equal(args, { session_id = f.ctx.session_id, block_id = f.ctx.block_id })
    end
    for _, args in ipairs(f.view_calls) do
      equal(args, { session_id = f.ctx.session_id })
    end
  end)

  test('companion detects shell-wrapped Neovim in the foreground group', function()
    local f = fixture()
    shell(f)
    f.run()
    equal(f.sent[1], key_event(f.ctx, 'l'))
    f.result.stdout = '100 90 S /bin/sh\n110 90 R /opt/bin/nvim\n'
    f.run('up')
    equal(f.sent[2], key_event(f.ctx, 'k'))
    equal(f.exec_calls, 2)
  end)

  test('companion forwards keys to passthrough programs', function()
    local f = fixture({ passthrough = { 'sesh' } })
    f.process = { foreground = { name = 'sesh', pid = 100 } }
    f.run('down')
    equal(f.sent[1], key_event(f.ctx, 'j'))
    f.process = { foreground = { name = 'lazygit', pid = 100 } }
    f.input_mode = { signals = true }
    f.run('down')
    equal(f.focused[1], { session_id = 'session:test', direction = 'down', wrap = true })
    -- Without the option, sesh moves focus again.
    f = fixture()
    f.process = { foreground = { name = 'sesh', pid = 100 } }
    f.input_mode = { signals = true }
    f.run('down')
    equal(#f.sent, 0)
    equal(#f.focused, 1)
  end)

  test('companion skips ps when the foreground keeps terminal signals on', function()
    local f = fixture()
    shell(f)
    f.input_mode = { canonical = false, echo = false, signals = true }
    f.run()
    equal(f.exec_calls, 0)
    equal(f.focused[1], { session_id = 'session:test', direction = 'right', wrap = true })
    equal(f.mode_calls, { { session_id = f.ctx.session_id, block_id = f.ctx.block_id } })
    f.input_mode = { canonical = true, echo = true, signals = true }
    f.run()
    equal(f.exec_calls, 0)
    equal(#f.focused, 2)
  end)

  test('companion still scans with ps when the input mode is raw or unknown', function()
    local f = fixture()
    shell(f)
    for _, mode in ipairs({ false, {}, { signals = false } }) do
      f.input_mode = mode or nil
      f.run()
    end
    f.input_mode = { signals = true }
    f.input_mode_error = 'input_mode unavailable'
    f.run()
    equal(f.exec_calls, 4)
    equal(#f.sent, 4)
    equal(#f.focused, 0)
  end)

  test('companion excludes background, stopped, dead, and zombie editors', function()
    local f = fixture()
    shell(f)
    for _, editor in ipairs({
      '110 110 S /bin/nvim',
      '110 90 T /bin/nvim',
      '110 90 t /bin/nvim',
      '110 90 X /bin/nvim',
      '110 90 x /bin/nvim',
      '110 90 Z+ /bin/nvim',
      '110 90 z /bin/nvim',
      '110 90 S /bin/nvim-other',
    }) do
      f.result.stdout = '100 90 S /bin/sh\n' .. editor .. '\nmalformed line\n'
      f.run()
      equal(f.focused[#f.focused], { session_id = 'session:test', direction = 'right', wrap = true })
    end
  end)

  test('companion falls back safely when ps is unavailable, fails, or times out', function()
    local f = fixture({ wrap = false })
    shell(f)
    local editor_output = f.result.stdout
    for _, result in ipairs({
      false,
      { ok = false, code = 1, stdout = editor_output, timed_out = false },
      { ok = false, code = -1, stdout = editor_output, timed_out = true },
      { ok = true, code = 0, stdout = editor_output, timed_out = true },
    }) do
      f.result = result or nil
      f.exec_error = not result and 'ps not found' or nil
      f.run('left')
      equal(f.focused[#f.focused], { session_id = 'session:test', direction = 'left', wrap = false })
    end
    equal(f.exec_calls, 4)
  end)

  test('companion handles missing process data without running ps', function()
    local f = fixture()
    for _, process in ipairs({ false, {}, { foreground = { name = 'sh' } } }) do
      f.process = process or nil
      f.run()
      equal(f.focused[#f.focused], { session_id = 'session:test', direction = 'right', wrap = true })
    end
    f.process = { foreground = { name = 'nvim' } }
    f.process_error = 'process unavailable'
    f.run()
    equal(f.focused[4], { session_id = 'session:test', direction = 'right', wrap = true })
    equal(f.exec_calls, 0)
  end)

  test('companion drops absent context before process inspection', function()
    local f = fixture()
    f.actions.rex_navigate_right(nil)
    for _, ctx in ipairs({
      {},
      { session_id = 'session:test' },
      { block_id = 'block:test' },
      { session_id = '', block_id = 'block:test' },
      { session_id = 'session:test', block_id = '' },
    }) do
      f.run('right', ctx)
    end
    equal(#f.process_calls, 0)
    equal(#f.view_calls, 0)
    equal(#f.sent, 0)
  end)

  test('companion fails closed for missing/error views and inactive source tabs', function()
    local f = fixture()
    for _, view in ipairs({
      false,
      {},
      { active_window_id = 'missing', windows = {} },
      focused_view('block:neighbor'),
      {
        active_window_id = 'window:other',
        windows = {
          { window_id = 'window:active', focused_block_id = 'block:test' },
          { window_id = 'window:other', focused_block_id = 'block:neighbor' },
        },
      },
    }) do
      f.views[f.ctx.session_id] = view or nil
      f.run()
    end
    f.views[f.ctx.session_id] = focused_view(f.ctx.block_id)
    f.view_error = 'view unavailable'
    f.run()
    equal(#f.sent, 0)
    f.view_error = nil
    f.run()
    equal(#f.sent, 1)
  end)

  test('companion rechecks focus after ps before either action', function()
    for _, editor in ipairs({ true, false }) do
      local f = fixture()
      shell(f)
      if not editor then
        f.result.stdout = '100 90 S /bin/sh\n'
      end
      f.on_exec = function()
        coroutine.yield('ps running')
      end
      local pending = coroutine.create(f.run)
      local ok, state = coroutine.resume(pending)
      equal({ ok, state }, { true, 'ps running' })
      equal(#f.view_calls, 0)
      f.views[f.ctx.session_id] = focused_view('block:neighbor')
      equal(coroutine.resume(pending), true)
      equal(coroutine.status(pending), 'dead')
      equal(#f.sent, 0)
      equal(#f.view_calls, 1)
      -- Dropping stale work also releases the guard.
      f.on_exec = nil
      f.views[f.ctx.session_id] = focused_view(f.ctx.block_id)
      f.run()
      equal(editor and #f.sent or #f.focused, 1)
    end
  end)

  test('companion drops overlapping navigation for the same source across directions', function()
    local f = fixture()
    shell(f)
    f.on_exec = function()
      coroutine.yield('ps running')
    end
    local pending = coroutine.create(f.run)
    equal(coroutine.resume(pending), true)
    f.run('right')
    f.run('left')
    equal(#f.process_calls, 1)
    equal(f.exec_calls, 1)
    equal(#f.sent, 0)
    equal(coroutine.resume(pending), true)
    equal(coroutine.status(pending), 'dead')
    equal(#f.sent, 1)
    f.on_exec = nil
    f.run()
    equal(#f.sent, 2)
  end)

  test(
    'companion releases its guard after process, exec, view, block.event, or focus_direction exceptions',
    function()
      for _, target in ipairs({ 'process', 'exec', 'view', 'block.event', 'focus_direction' }) do
        local f = fixture()
        local owner, method
        if target == 'process' then
          owner, method = rex.block, 'call'
        elseif target == 'exec' then
          shell(f)
          owner, method = rex, 'exec'
        elseif target == 'view' then
          owner, method = rex.session, 'view'
        elseif target == 'focus_direction' then
          f.process = { foreground = { name = 'sh', pid = 100 } }
          f.result.stdout = '100 90 S /bin/sh\n'
          owner, method = rex.session, 'focus_direction'
        else
          owner, method = rex, 'call'
        end
        local original = owner[method]
        owner[method] = function()
          error(target .. ' exception')
        end
        local ok, err = pcall(f.run)
        equal(ok, false)
        assert(tostring(err):find(target .. ' exception', 1, true))
        equal(target == 'focus_direction' and #f.focused or #f.sent, 0)
        owner[method] = original
        f.run()
        equal(target == 'focus_direction' and #f.focused or #f.sent, 1)
      end
    end
  )

  test('companion targets the source block and reports server-side errors', function()
    local f = fixture()
    local other = { session_id = 'session:other', block_id = 'block:other' }
    f.views['session:other'] = focused_view('block:other')
    f.run('left', other)
    equal(f.sent[1], key_event(other, 'h'))
    f.call_error = 'session_not_found'
    local ok, err = pcall(f.run)
    equal({ ok, err }, { false, 'session_not_found' })
    shell(f)
    f.result.stdout = '100 90 S /bin/sh\n'
    f.focus_error = 'focus failed'
    ok, err = pcall(f.run, 'down', other)
    equal({ ok, err }, { false, 'focus failed' })
    equal(f.focused[1], { session_id = 'session:other', direction = 'down', wrap = true })
    f.focus_error, f.call_error = nil, nil
    f.run()
    equal(#f.focused, 2)
  end)

  test('companion permits independent blocks and sessions while one source waits', function()
    local f = fixture()
    shell(f)
    f.on_exec = function()
      coroutine.yield('ps running')
    end
    local pending = coroutine.create(f.run)
    equal(coroutine.resume(pending), true)
    f.process = { foreground = { name = 'nvim' } }
    f.views['session:test'] = focused_view('block:other')
    f.run('up', { session_id = 'session:test', block_id = 'block:other' })
    f.views['session:other'] = focused_view('block:test')
    f.run('down', { session_id = 'session:other', block_id = 'block:test' })
    equal(#f.sent, 2)
    equal(f.process_calls[2], { session_id = 'session:test', block_id = 'block:other' })
    equal(f.process_calls[3], { session_id = 'session:other', block_id = 'block:test' })
    f.views['session:test'] = focused_view('block:test')
    equal(coroutine.resume(pending), true)
    equal(coroutine.status(pending), 'dead')
    equal(#f.sent, 3)
    equal(f.exec_calls, 1)
  end)

  local amber_entry_points = {
    'rex/lua/rex-navigator/init.lua',
    'rex/lua/rex-navigator/nvim.lua',
    'rex/lua/rex_navigator.lua',
  }

  test('companion loads through all Amber entry points with plugin opts', function()
    for _, path in ipairs(amber_entry_points) do
      local f = fixture({ wrap = false }, function(options)
        local entry = dofile(path)
        entry.setup(options, { name = 'baggiponte/rex-navigator.nvim', dir = vim.fn.getcwd() })
      end)
      if path == 'rex/lua/rex_navigator.lua' then
        equal(#f.logs, 1)
        equal(f.logs[1].level, 'warn')
        assert(f.logs[1].message:find('deprecated', 1, true))
        assert(f.logs[1].message:find('rex_navigator', 1, true))
      else
        equal(#f.logs, 0)
      end
      equal(f.bindings['ctrl+l'], 'rex_navigate_right')
      f.process = { foreground = { name = 'sh' } }
      f.run('left')
      equal(f.focused[#f.focused], { session_id = 'session:test', direction = 'left', wrap = false })
    end
  end)

  test('Amber entry points refuse to load without a plugin context', function()
    for _, path in ipairs(amber_entry_points) do
      local entry = dofile(path)
      for _, ctx in ipairs({ false, {}, { name = 'baggiponte/rex-navigator.nvim' } }) do
        local ok, err = pcall(entry.setup, {}, ctx or nil)
        equal(ok, false)
        equal(err, 'rex-navigator: load through Amber, or dofile rex/navigator.lua')
      end
    end
  end)
end
