local function action(method)
  return function() require("dap")[method]() end
end

local lua_target = [[
  vim.opt.rtp:prepend(vim.env.NVIM_DEBUG_OSV)
  local osv = require("osv")
  local server = osv.launch({ host = "127.0.0.1", port = tonumber(vim.env.NVIM_DEBUG_PORT), blocking = true })
  if not server then vim.cmd.cquit(1) end
  local ok, err = xpcall(dofile, debug.traceback, vim.env.NVIM_DEBUG_FILE)
  osv.stop()
  if not ok then
    io.stderr:write(err .. "\n")
    vim.cmd.cquit(1)
  end
  vim.cmd.qa({ bang = true })
]]

local function setup_lua(dap)
  dap.adapters.nlua = function(callback, config)
    local adapter = { type = "server", host = "127.0.0.1", port = config.port or 8086 }
    if config.run_file then
      local path = vim.api.nvim_buf_get_name(0)
      if vim.bo.modified or vim.fn.filereadable(path) ~= 1 then
        vim.notify("Save the Lua file before debugging it.", vim.log.levels.WARN)
        return
      end
      local socket = assert(vim.uv.new_tcp())
      assert(socket:bind(adapter.host, 0))
      adapter.port = socket:getsockname().port
      socket:close()

      local osv_path = vim.fn.stdpath("data") .. "/lazy-pinned/one-small-step-for-vimkind"
      local job = vim.fn.jobstart({
        vim.v.progpath, "--headless", "-u", "NONE", "-i", "NONE", "-n", "-c", "lua " .. lua_target,
      }, {
        env = { NVIM_DEBUG_OSV = osv_path, NVIM_DEBUG_PORT = tostring(adapter.port), NVIM_DEBUG_FILE = path },
        stderr_buffered = true,
        on_stderr = function(_, lines)
          local message = vim.trim(table.concat(lines, "\n"))
          if message ~= "" then vim.notify(message, vim.log.levels.WARN) end
        end,
      })
      if job <= 0 then
        vim.notify("Could not start the Neovim Lua debug target.", vim.log.levels.ERROR)
        return
      end
      config.lua_job = job
      adapter.options = { max_retries = 40 }
    end
    callback(adapter)
  end

  dap.listeners.after.disconnect["neovim-lua-target"] = function(session)
    if session.config.lua_job then vim.fn.jobstop(session.config.lua_job) end
  end
  dap.configurations.lua = {
    { type = "nlua", request = "attach", name = "Neovim Lua: run saved file", run_file = true },
    { type = "nlua", request = "attach", name = "Neovim Lua: attach (8086)", port = 8086 },
  }
end

local function setup_javascript(dap)
  local config = vim.fn.stdpath("config")
  local tools = vim.fn.stdpath("data") .. "/pinned-tools"
  local releases = vim.json.decode(table.concat(vim.fn.readfile(config .. "/tools/releases.json"), "\n"))
  local node = tools .. "/" .. releases.node.directory .. "/node.exe"
  local server = tools .. "/" .. releases.js_debug.directory .. "/js-debug/src/dapDebugServer.js"
  local js_adapter = {
    type = "server",
    host = "127.0.0.1",
    port = "${port}",
    executable = { command = node, args = { server, "${port}", "127.0.0.1" } },
  }
  for _, adapter in ipairs({ "pwa-node", "pwa-chrome", "pwa-msedge" }) do
    dap.adapters[adapter] = js_adapter
  end

  local function browser_url()
    local url = vim.fn.input("Dev server URL: ", "http://localhost:5173")
    return url ~= "" and url or dap.ABORT
  end

  for _, ft in ipairs({ "javascript", "javascriptreact", "typescript", "typescriptreact" }) do
    dap.configurations[ft] = {
      {
        type = "pwa-node", request = "attach", name = "Node: attach (9229)",
        address = "127.0.0.1", port = 9229, cwd = "${workspaceFolder}", sourceMaps = true,
      },
      {
        type = "pwa-chrome", request = "launch", name = "Chrome: launch dev site",
        url = browser_url, webRoot = "${workspaceFolder}", sourceMaps = true,
      },
      {
        type = "pwa-msedge", request = "launch", name = "Edge: launch dev site",
        url = browser_url, webRoot = "${workspaceFolder}", sourceMaps = true,
      },
    }
  end
  table.insert(dap.configurations.javascript, 1, {
    type = "pwa-node", request = "launch", name = "Node: debug current JavaScript file",
    program = "${file}", cwd = "${workspaceFolder}", runtimeExecutable = node, console = "internalConsole",
  })
end

return {
  {
    "mfussenegger/nvim-dap",
    dependencies = { "jbyuki/one-small-step-for-vimkind" },
    keys = {
      { "<leader>db", action("toggle_breakpoint"), desc = "Toggle Breakpoint" },
      { "<leader>dc", action("continue"), desc = "Debug Run / Continue" },
      { "<leader>dO", action("step_over"), desc = "Step Over" },
      { "<leader>di", action("step_into"), desc = "Step Into" },
      { "<leader>do", action("step_out"), desc = "Step Out" },
      { "<leader>dt", action("terminate"), desc = "Terminate Debug Session" },
      { "<leader>dr", function() require("dap").repl.toggle() end, desc = "Debug Console" },
      { "<leader>dw", function() require("dap.ui.widgets").hover() end, desc = "Inspect Value Under Cursor" },
    },
    config = function()
      local dap = require("dap")
      vim.fn.sign_define("DapBreakpoint", { text = "B", texthl = "DiagnosticError" })
      vim.fn.sign_define("DapStopped", { text = ">", texthl = "DiagnosticInfo", linehl = "Visual" })
      setup_lua(dap)
      setup_javascript(dap)
    end,
  },
}
