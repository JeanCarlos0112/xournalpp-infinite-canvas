-- lua5.4 tests/test_export_cairo.lua — "Export PDF (Cairo)" menu item (mocked GLib spawn).
local DIR = (arg and arg[0] or ""):match("^(.*[/\\])") or "./"
local MAIN = DIR .. "../InfiniteCanvas/main.lua"
local tmp = os.tmpname(); os.remove(tmp)
local folder = tmp .. "_ic"; os.execute('mkdir -p "' .. folder .. '"')
local xopp, bg = folder .. "/Aula.xopp", folder .. "/Aula.pdf"
io.open(xopp, "w"):write("x"):close(); io.open(bg, "w"):write("x"):close()
local exe = folder .. "/xournalpp"; io.open(exe, "w"):write("x"):close()
local page = { pageWidth = 595.28, pageHeight = 841.89, pageTypeFormat = "pdf", pageTypeConfig = "",
               pdfBackgroundPageNo = 1, currentLayer = 1, layers = { [0] = {}, {} } }
local timers, dialogs, spawned, watch, title, saves, suggested = {}, {}, nil, nil, "*Aula.xopp - Xournal++", 0, nil
package.preload["LuaGObject"] = function()
  local Gtk = { PropagationPhase = { CAPTURE = 1 },
    Window = { list_toplevels = function() local w = {}; function w:is_visible() return true end; function w:get_title() return title end; function w:get_allocated_width() return 1 end; function w:get_allocated_height() return 1 end; return { w } end },
    GestureDrag = { new = function() return { set_button = function() end, set_propagation_phase = function() end } end } }
  return { GLib = { PRIORITY_DEFAULT = 0, get_language_names = function() return { "pt_BR" } end,
                    timeout_add = function(_, ms, fn) timers[#timers + 1] = { ms = ms, fn = fn } end,
                    spawn_async = function(wd, argv, envp, flags) spawned = { wd = wd, argv = argv, flags = flags }; return true, 4242 end,
                    child_watch_add = function(_, pid, fn) watch = { pid = pid, fn = fn }; return 1 end,
                    find_program_in_path = function() return exe end },
           require = function() return Gtk end }
end
local function run() local keep = {}; for _, t in ipairs(timers) do if t.ms < 1000 then if t.fn() then keep[#keep+1] = t end else keep[#keep+1] = t end end; timers = keep end
app = { getDocumentStructure = function() return { currentPage = 1, pages = { page }, xoppFilename = xopp, pdfBackgroundFilename = bg } end,
  setPageSize = function() end, getStrokes = function() return {} end, getTexts = function() return {} end, getImages = function() return {} end,
  openDialog = function(m) dialogs[#dialogs + 1] = m end, registerUi = function() end,
  activateAction = function(a) if a == "save" then saves = saves + 1 end end,
  fileDialogSave = function(cb, sug) suggested = { cb = cb, path = sug } end }
dofile(MAIN)
initUi(); run()

-- the suggestion never overwrites the background PDF
infiniteCanvas_exportCairo()
assert(suggested.cb == "infiniteCanvas_exportCairoTo" and suggested.path == folder .. "/Aula_export.pdf", suggested.path)
-- choosing the background PDF (or the .xopp) is refused
infiniteCanvas_exportCairoTo(bg); assert(dialogs[#dialogs]:find("fundo de PDF") and not spawned)
infiniteCanvas_exportCairoTo(""); assert(not spawned, "cancelado")

-- unsaved document: saves first, waits for the title to lose "*", then exports
local out = folder .. "/Aula_export.pdf"
infiniteCanvas_exportCairoTo(folder .. "/Aula_export")    -- .pdf is added
assert(saves == 1 and not spawned, "salva antes")
run(); assert(not spawned, "espera o salvamento terminar")
title = "Aula.xopp - Xournal++"; run()
assert(spawned and spawned.wd == folder, "roda na pasta do .xopp")
local a = spawned.argv
assert(a[2] == xopp and a[3] == "-p" and a[4] == out and a[5] == "--export-pdf-backend=cairo", table.concat(a, " "))
assert(watch and watch.pid == 4242)
-- finished: success message only if the file exists
watch.fn(4242, 1); assert(dialogs[#dialogs]:find("falhou"))
io.open(out, "w"):write("%PDF"):close()
watch.fn(4242, 0); assert(dialogs[#dialogs]:find("PDF exportado") and dialogs[#dialogs]:find("Aula_export.pdf", 1, true))

-- already saved: exports right away, without saving again
spawned = nil; infiniteCanvas_exportCairoTo(out); assert(saves == 1 and spawned)
-- a document never saved: asks to save first
local xs = xopp; xopp = ""; infiniteCanvas_exportCairo(); assert(dialogs[#dialogs]:find("Salve o arquivo")); xopp = xs
os.execute('rm -rf "' .. folder .. '"')
print("OK")
