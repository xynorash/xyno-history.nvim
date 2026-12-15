-- A damaged private index (crash or full disk while git wrote it) must not switch local history off.
-- xyno-os: linux,macos (bash git wrapper)
local H = require("xyno_history_test.helpers")
local K = require("xyno_history_test.gitkit")
local LH = require("xyno_history")

K.init()
LH.setup()

local function snapshot()
  local done, hash = false, nil
  LH.snapshot({
    path = vim.api.nvim_buf_get_name(0),
    force = true,
    done = function(h)
      done, hash = true, h
    end,
  })
  H.wait_for(function()
    return done
  end, 30000, "snapshot")
  return hash
end

describe("a damaged private index", function()
  it("is rebuilt: the next snapshot records the change", function()
    LH.config.retention = false
    local root = H.tmpdir()
    local function git(...)
      local o = vim.system({ "git", "-C", root, ... }, { text = true }):wait(30000)
      H.eq(0, o.code, o.stderr)
      return vim.trim(o.stdout)
    end
    git("init", "-q", "-b", "main")
    git("-c", "user.name=a", "-c", "user.email=a@a", "commit", "-q", "--allow-empty", "-m", "i")
    vim.fn.writefile({ "one" }, root .. "/a.txt")
    vim.cmd.edit(vim.fn.fnameescape(root .. "/a.txt"))
    H.ok(snapshot(), "first snapshot")
    local index = vim.fn.glob(root .. "/.git/lochist-index.*", true, true)[1]
    H.ok(index, "private index")
    for _, garbage in ipairs({ "garbage", "" }) do
      local f = assert(io.open(index, "wb"))
      f:write(garbage)
      f:close()
      vim.fn.writefile({ "changed " .. #garbage }, root .. "/a.txt")
      H.ok(snapshot(), "snapshot after the index held " .. vim.inspect(garbage))
      H.eq("changed " .. #garbage, git("show", "refs/lochist/main:a.txt"))
    end
  end)
end)
