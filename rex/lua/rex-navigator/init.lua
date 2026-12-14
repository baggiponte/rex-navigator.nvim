-- Amber entry point for main = 'rex-navigator'; companion stays in rex/navigator.lua for dofile setups.
local M = {}

function M.setup(options, ctx)
  if not ctx or not ctx.dir then
    error('rex-navigator: load through Amber, or dofile rex/navigator.lua', 0)
  end
  dofile(ctx.dir .. '/rex/navigator.lua').setup(options)
end

return M
