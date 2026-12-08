-- lua5.4 tests/test_selection.lua — the automatic checks never drop the user's selection.
-- Xournal++ clears the selection whenever getStrokes/getTexts("layer") is called while
-- something is selected; the mock reproduces that.
local DIR = (arg and arg[0] or ""):match("^(.*[/\\])") or "./"
local MAIN = DIR .. "../InfiniteCanvas/main.lua"
local page = { pageWidth = 595.28, pageHeight = 841.89, pageTypeFormat = "lined", pageTypeConfig = "icanvas=1",
               pdfBackgroundPageNo = 0, currentLayer = 1, layers = { [0] = {}, {} } }
local strokes, selection, timers, gesture, layerReads = {}, {}, {}, nil, 0
package.preload["LuaGObject"] = function()
  local Gtk = { PropagationPhase = { CAPTURE = 1 },
    Window = { list_toplevels = function() local w = {}; function w:is_visible() return true end; function w:get_title() return "Xournal++" end; function w:get_allocated_width() return 1 end; function w:get_allocated_height() return 1 end; return { w } end },
    GestureDrag = { new = function() gesture = { set_button = function() end, set_propagation_phase = function() end }; return gesture end } }
  return { GLib = { PRIORITY_DEFAULT = 0, get_language_names = function() return { "pt_BR" } end,
                    timeout_add = function(_, ms, fn) timers[#timers + 1] = { ms = ms, fn = fn } end },
           require = function() return Gtk end }
end
local function run(all) local keep = {}; for _, t in ipairs(timers) do if all or t.ms < 1000 then if t.fn() then keep[#keep+1] = t end else keep[#keep+1] = t end end; timers = keep end
local function read(kind, list)
  if kind == "selection" then return selection end
  layerReads = layerReads + 1
  if #selection > 0 then -- what Xournal++ does: clearSelection()
    for _, s in ipairs(selection) do strokes[#strokes + 1] = s end
    selection = {}
  end
  return list
end
app = { getDocumentStructure = function() return { currentPage = 2, pages = { {}, page }, xoppFilename = "n.xopp" } end,
  changeCurrentPageBackground = function(f, c) page.pageTypeFormat = f; page.pageTypeConfig = c or "" end,
  setPageSize = function(w, h) page.pageWidth, page.pageHeight = w, h end,
  getStrokes = function(k) return read(k, strokes) end, getTexts = function(k) return read(k, {}) end,
  getImages = function(k) return k == "selection" and {} or {} end,
  openDialog = function() end, registerUi = function() end }
dofile(MAIN); initUi(); run()

strokes[1] = { x = {100, 500}, y = {300, 320}, width = 1.5 }
-- the user draws a selection rectangle: the strokes move into the selection
selection = { table.remove(strokes, 1) }
gesture.on_drag_end(); run()            -- pen-up check (end of the selection drag)
assert(#selection == 1, "pen-up check dropped the selection")
os.time = (function(t) return function() return t() + 10 end end)(os.time) -- no recent pen-up
run(true)                               -- the 3 s safety check
assert(#selection == 1, "safety check dropped the selection")
assert(layerReads == 0, "layer was read while something was selected")

-- after deselecting, the checks work again (moving writing to the edge still grows the page)
strokes[1] = selection[1]; selection = {}
strokes[1].x = {100, 592}
gesture.on_drag_end(); run()
assert(layerReads > 0 and page.pageWidth > 595.28, page.pageWidth)
print("OK")
