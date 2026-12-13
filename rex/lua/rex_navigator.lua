-- Entry point for Amber (https://github.com/rawnly/amber), which requires
-- modules from rex/lua. The companion stays in rex/navigator.lua so existing
-- dofile setups keep working.
local M = {}

function M.setup(options, ctx)
  if not ctx or not ctx.dir then
    error('rex-navigator: load rex_navigator through Amber, or dofile rex/navigator.lua', 0)
  end
  dofile(ctx.dir .. '/rex/navigator.lua').setup(options)
end

return M
