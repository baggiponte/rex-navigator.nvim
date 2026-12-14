-- Deprecated v0.1.0 compatibility alias for Amber configs using main = 'rex_navigator'.
local M = {}

function M.setup(options, ctx)
  if not ctx or not ctx.dir then
    error('rex-navigator: load through Amber, or dofile rex/navigator.lua', 0)
  end
  if rex and rex.log then
    rex.log(
      'warn',
      "rex-navigator: Amber main = 'rex_navigator' is deprecated and will be removed; omit main or use main = 'rex-navigator'"
    )
  end
  dofile(ctx.dir .. '/rex/navigator.lua').setup(options)
end

return M
