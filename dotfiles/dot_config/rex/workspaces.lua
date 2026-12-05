-- Project and worktree launchers. Each project or worktree opens in its own Rex
-- session with two side-by-side shells; a project's left shell starts Claude Code.
-- Picking one that already has a session switches to it instead of opening a second one.

local HOME = os.getenv("HOME")
local REPOS_DIR = HOME .. "/repos"
local WORKTREES_DIRNAME = ".worktrees"
-- Copied into each new worktree because it is git-ignored and would be missing.
local LOCAL_INSTRUCTIONS_FILE = "CLAUDE.local.md"
local SHELL_FLAVOR = "com.superlogical.terminal.shell"
local LEFT_PANE_SHARE = 0.6

local function trim(text)
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function file_exists(path)
  local handle = io.open(path, "r")
  if handle then
    handle:close()
    return true
  end
  return false
end

local function basename(path)
  return path:match("([^/]+)/*$") or path
end

-- Run argv in `cwd` and return its trimmed stdout, or nil and an error naming the command.
local function run(argv, cwd)
  local result, err = rex.exec(argv, { cwd = cwd })
  if not result then
    return nil, string.format("could not start %q: %s", table.concat(argv, " "), tostring(err))
  end
  if not result.ok then
    return nil, string.format(
      "%q exited with code %s: %s",
      table.concat(argv, " "),
      tostring(result.code),
      trim(result.stderr or "")
    )
  end
  return trim(result.stdout or "")
end

local function fail(message)
  rex.log("error", message)
  error(message, 0)
end

local function list_projects()
  local output, err = run({
    "find", REPOS_DIR, "-mindepth", "1", "-maxdepth", "1", "-type", "d", "-not", "-name", ".*",
  })
  if not output then
    fail(err)
  end
  local projects = {}
  for path in output:gmatch("[^\n]+") do
    table.insert(projects, { name = basename(path), path = path })
  end
  table.sort(projects, function(a, b)
    return a.name:lower() < b.name:lower()
  end)
  return projects
end

local function session_ids_by_label()
  local result, err = rex.call("session.list")
  if not result then
    fail("could not list sessions: " .. tostring(err))
  end
  local ids = {}
  for _, session in ipairs(result.sessions or {}) do
    ids[session.label] = session.session_id
  end
  return ids
end

local function terminal_block(cwd, initial_input)
  return rex.layout.block({
    flavor = SHELL_FLAVOR,
    options = { cwd = cwd, initial_input = initial_input },
  })
end

-- Switch the app to the session labeled `label`, creating it in `cwd` when none exists.
-- `left_pane_command`, when given, runs in the left shell of a new session.
local function open_workspace_session(label, cwd, left_pane_command)
  local session_id = session_ids_by_label()[label]
  if not session_id then
    local created, err = rex.call("session.create", {
      label = label,
      initial_windows = {
        {
          window_label = label,
          layout = rex.layout.horizontal(
            LEFT_PANE_SHARE,
            terminal_block(cwd, left_pane_command and left_pane_command .. "\n"),
            terminal_block(cwd, nil)
          ),
        },
      },
    })
    if not created then
      fail(string.format("could not create session %q in %s: %s", label, cwd, tostring(err)))
    end
    session_id = created.session_id
  end
  rex.client.queue("session.select", { session_id = session_id })
end

local function pick_project(title)
  local session_ids = session_ids_by_label()
  local items = {}
  local projects_by_path = {}
  for _, project in ipairs(list_projects()) do
    projects_by_path[project.path] = project
    table.insert(items, {
      id = project.path,
      title = project.name,
      icon = "folder",
      detail = session_ids[project.name] and "open" or nil,
    })
  end
  local chosen = rex.ui.pick({ title = title, items = items })
  return chosen and projects_by_path[chosen]
end

-- Return the working directory of the pane's foreground program, or nil when unknown.
-- The terminal's pwd method depends on shell integration; process works for any program.
local function pane_directory(ctx)
  if not ctx.block_id then
    return nil
  end
  local result = rex.call("block.method", {
    session_id = ctx.session_id,
    block_id = ctx.block_id,
    method = "process",
  })
  local cwd = result and result.foreground and result.foreground.cwd
  if type(cwd) ~= "string" or cwd == "" then
    return nil
  end
  return cwd
end

-- Return the main worktree's root for the repository holding `directory`, or nil.
local function repository_root(directory)
  local common_dir = run({ "git", "rev-parse", "--path-format=absolute", "--git-common-dir" }, directory)
  if not common_dir then
    return nil
  end
  return (common_dir:gsub("/%.git/?$", ""))
end

local function list_worktrees(root)
  local output, err = run({ "git", "worktree", "list", "--porcelain" }, root)
  if not output then
    fail(err)
  end
  local worktrees = {}
  local current
  for line in (output .. "\n"):gmatch("([^\n]*)\n") do
    local path = line:match("^worktree (.+)$")
    if path then
      current = { path = path }
      table.insert(worktrees, current)
    elseif current then
      local branch = line:match("^branch refs/heads/(.+)$")
      if branch then
        current.branch = branch
      end
    end
  end
  return worktrees
end

local function ensure_worktrees_ignored(root)
  local result = rex.exec({ "git", "check-ignore", "-q", WORKTREES_DIRNAME }, { cwd = root })
  if result and result.ok then
    return
  end
  local gitignore_path = root .. "/.gitignore"
  local gitignore, err = io.open(gitignore_path, "a")
  if not gitignore then
    fail(string.format("could not add %s to %s: %s", WORKTREES_DIRNAME, gitignore_path, tostring(err)))
  end
  gitignore:write("\n" .. WORKTREES_DIRNAME .. "/\n")
  gitignore:close()
end

local function copy_file(source_path, destination_path)
  local source = io.open(source_path, "rb")
  if not source then
    return
  end
  local contents = source:read("*a")
  source:close()
  local destination, err = io.open(destination_path, "wb")
  if not destination then
    fail(string.format("could not copy %s to %s: %s", source_path, destination_path, tostring(err)))
  end
  destination:write(contents)
  destination:close()
end

local function create_worktree(root, branch)
  local _, invalid = run({ "git", "check-ref-format", "--branch", branch })
  if invalid then
    fail(string.format("%q is not a valid branch name: %s", branch, invalid))
  end
  ensure_worktrees_ignored(root)
  local path = root .. "/" .. WORKTREES_DIRNAME .. "/" .. branch
  local branch_exists = rex.exec(
    { "git", "show-ref", "--verify", "--quiet", "refs/heads/" .. branch },
    { cwd = root }
  )
  local argv
  if branch_exists and branch_exists.ok then
    argv = { "git", "worktree", "add", path, branch }
  else
    argv = { "git", "worktree", "add", "-b", branch, path }
  end
  local _, err = run(argv, root)
  if err then
    fail(err)
  end
  local instructions_copy = path .. "/" .. LOCAL_INSTRUCTIONS_FILE
  if not file_exists(instructions_copy) then
    copy_file(root .. "/" .. LOCAL_INSTRUCTIONS_FILE, instructions_copy)
  end
  return path
end

rex.action({
  name = "project_open",
  title = "Open Project…",
  description = "Open a project from ~/repos in its own session, or switch to its session.",
  category = "Workspaces",
  keywords = "project repo repository open switch session launcher",
  run = function()
    local project = pick_project("Open project")
    if project then
      open_workspace_session(project.name, project.path, "claude")
    end
  end,
})

rex.action({
  name = "worktree_open",
  title = "Open Worktree…",
  description = "Open a git worktree of the current project in its own session, or create one for a new branch.",
  category = "Workspaces",
  keywords = "worktree branch git open switch session new",
  run = function(ctx)
    local directory = pane_directory(ctx)
    local root = directory and repository_root(directory)
    if not root then
      local project = pick_project("Open worktree of project")
      if not project then
        return
      end
      root = repository_root(project.path)
      if not root then
        fail(string.format("%s is not a git repository", project.path))
      end
    end
    local project_name = basename(root)

    local session_ids = session_ids_by_label()
    local worktrees_by_path = {}
    local items = {}
    for _, worktree in ipairs(list_worktrees(root)) do
      local is_main = worktree.path == root
      worktree.label = is_main and project_name
        or project_name .. ":" .. (worktree.branch or basename(worktree.path))
      worktrees_by_path[worktree.path] = worktree
      table.insert(items, {
        id = worktree.path,
        title = worktree.branch or "(detached HEAD)",
        subtitle = is_main and "main worktree" or worktree.path:sub(#root + 2),
        icon = "branch",
        detail = session_ids[worktree.label] and "open" or nil,
      })
    end

    local chosen = rex.ui.pick({
      title = project_name .. " worktrees",
      placeholder = "Filter, or type a new branch name",
      items = items,
      allow_other = true,
    })
    if not chosen then
      return
    end

    if type(chosen) == "table" then
      local branch = trim(chosen.text or "")
      if branch == "" then
        return
      end
      local path = create_worktree(root, branch)
      local setup_command = file_exists(path .. "/uv.lock") and "uv sync" or nil
      open_workspace_session(project_name .. ":" .. branch, path, setup_command)
      return
    end

    local worktree = worktrees_by_path[chosen]
    open_workspace_session(worktree.label, worktree.path)
  end,
})
