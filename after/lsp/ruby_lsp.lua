-- NOTE: Config riêng cho Ruby LSP, được merge đè lên config mặc định của nvim-lspconfig

-- NOTE: Code lens của Ruby LSP (và Rails add-on) gửi command phía client (VS Code). Neovim không
-- tự hiểu nên ta tự xử lý các command đó ở đây

-- NOTE: Chạy shell command trong toggleterm tại root project (lệnh Rails như `bin/rails test` là đường dẫn tương đối)
local function run_in_term(shell_cmd, ctx)
  if type(shell_cmd) ~= "string" or shell_cmd == "" then
    vim.notify("Ruby LSP: không tìm thấy lệnh để chạy", vim.log.levels.WARN)
    return
  end

  local client = vim.lsp.get_client_by_id(ctx.client_id)
  local root = client and client.root_dir or vim.fn.getcwd()
  require("toggleterm").exec("cd " .. vim.fn.shellescape(root) .. " && " .. shell_cmd)
end

-- NOTE: arguments = { path, name, command, location } -> chạy command
local function run_test_in_term(command, ctx)
  run_in_term(command.arguments and command.arguments[3], ctx)
end

-- NOTE: Rails add-on: "Jump to view", "GET /users" (nhảy tới routes.rb). arguments = { { uri, ... } },
-- uri có thể kèm `#L<line>`. Nhiều file (vd: show.html.erb, show.json.jbuilder) thì cho chọn
local function open_file(command)
  local uris = command.arguments and command.arguments[1] or {}
  if type(uris) == "string" then uris = { uris } end

  local function open(uri)
    local file_uri, line = uri:match("^(.-)#L(%d+)$")
    vim.cmd.edit(vim.fn.fnameescape(vim.uri_to_fname(file_uri or uri)))
    if line then
      vim.api.nvim_win_set_cursor(0, { tonumber(line), 0 })
      vim.cmd("normal! zz")
    end
  end

  if #uris == 1 then
    open(uris[1])
  elseif #uris > 1 then
    vim.ui.select(uris, {
      prompt = "Open file",
      format_item = function(uri) return vim.fn.fnamemodify(vim.uri_to_fname(uri:gsub("#L%d+$", "")), ":~:.") end,
    }, function(choice)
      if choice then open(choice) end
    end)
  end
end

---@type vim.lsp.Config
return {
  init_options = {
    formatter = "auto", -- NOTE: Tự dùng rubocop / syntax_tree nếu có trong Gemfile của project
    featuresConfiguration = {
      inlayHint = {
        implicitHashValue = true, -- NOTE: Hiện `{ name: name }` khi viết `{ name: }`
        implicitRescue = true,    -- NOTE: Hiện `StandardError` khi viết `rescue` trống
      },
    },
  },
  commands = {
    ["rubyLsp.runTest"] = run_test_in_term,
    ["rubyLsp.runTestInTerminal"] = run_test_in_term,
    -- NOTE: Rails add-on: "▶ Run" trên file migration -> arguments = { "bin/rails db:migrate VERSION=..." }
    ["rubyLsp.runTask"] = function(command, ctx) run_in_term(command.arguments and command.arguments[1], ctx) end,
    ["rubyLsp.openFile"] = open_file,
    ["rubyLsp.debugTest"] = function()
      vim.notify("Ruby LSP: Debug test chưa được hỗ trợ trong config này", vim.log.levels.INFO)
    end,
  },
  on_attach = function(client)
    -- NOTE: Tự chèn `end` khi Enter sau `def`, `do`, `if`..., tự đóng `|` trong block
    vim.lsp.on_type_formatting.enable(true, { client_id = client.id })
    -- NOTE: Hiện "▶ Run" phía trên mỗi test (minitest / test-unit, rspec cần thêm gem ruby-lsp-rspec)
    vim.lsp.codelens.enable(true, { client_id = client.id })
  end,
}
