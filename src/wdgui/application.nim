# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
# UI loop (UI thread) and event dispatcher.
#
# * The UI thread reads SDL events, updates the visual state of controls and PUSHES
#   `Event`s into `eventQueue`. It never runs user code, so the interface
#   never freezes during a long process.
# * The dispatcher thread POPS events; each pop starts a dedicated thread
#   (default mode) that calls the window handler for the target, then for each
#   parent up to the window, unless `ev.stopPropagation()` was called.
import std/[atomics, typedthreads, locks, times, os]
import ../sdl3, core

type
  DispatchMode* = enum
    dmThreadPerEvent   # un thread dédié par événement extrait (par défaut).
    dmSequential       # traitement dans l’ordre, sur le thread répartiteur.

var
  dispatchMode* = dmThreadPerEvent
  maxConcurrentThreads* = 64
  quitFlag: Atomic[bool]
  dispatchThread: Thread[void]
  uiThread {.used.}: Thread[void]
  cursors: array[12, SDL_Cursor]
  currentCursor = -1
  iconLock: Lock
  iconPx: seq[uint8]                 # icône des fenêtres (RGBA), protégée par iconLock
  iconW, iconH: int
  iconVersion: Atomic[int]           # 0 : aucune icône

initLock(iconLock)

proc setApplicationIcon*(w, h: int, rgba: openArray[uint8]) =
  # Icône de toutes les fenêtres (barre de titre, barre des tâches, Dock de macOS),
  # y compris celles déjà ouvertes. rgba : w * h * 4 octets, ligne par ligne.
  if w <= 0 or h <= 0 or rgba.len < w * h * 4: return
  {.cast(gcsafe).}:
    withLock iconLock:
      iconPx = @rgba
      iconW = w
      iconH = h
    iconVersion.atomicInc()

proc applyIcon(f: Window) =
  # Fil de l'interface uniquement (appelé par realize et drawWindow).
  let v = iconVersion.load()
  if v == f.appliedIcon or f.sdlWin == nil: return
  f.appliedIcon = v
  {.cast(gcsafe).}:
    withLock iconLock:
      if iconPx.len >= iconW * iconH * 4 and iconW > 0:
        # SDL_PIXELFORMAT_ABGR8888 = octets R, G, B, A en mémoire (petit-boutiste) ;
        # SDL_SetWindowIcon copie l'image.
        let s = SDL_CreateSurfaceFrom(cint(iconW), cint(iconH), 0x16762004'u32,
                                      addr iconPx[0], cint(iconW * 4))
        if s != nil:
          discard SDL_SetWindowIcon(f.sdlWin, s)
          SDL_DestroySurface(s)

# dispatcher

var moveLock: Lock
initLock(moveLock)

proc worker(ev: Event) {.thread.}

var lastMoveRun: uint64         # dernier mouvement traité (sous moveLock)
var lastMoveEnd: float          # fin de son traitement (secondes)
const MoveFrame = 0.025         # un mouvement dépassé peut être sauté pendant ce délai

proc moveWorker(ev: Event) =
  # Mouvements de souris : traités un à un, jamais dans le désordre, sans arriéré.
  # Sans cela, chaque mouvement a son fil : les gestionnaires (un glisser qui redessine tout)
  # s'empilent, finissent dans le désordre (l'affichage revient en arrière : clignotement)
  # et prennent du retard sur la souris.
  #  - un mouvement plus ancien que le dernier traité est abandonné ;
  #  - un mouvement déjà dépassé par un plus récent est sauté si le précédent vient d'être
  #    traité (le plus récent le sera) ; sinon il est traité, pour que l'affichage suive la
  #    souris pendant un mouvement continu. Le dernier mouvement est toujours traité.
  withLock moveLock:
    if ev.moveSeq <= lastMoveRun: return
    if ev.moveSeq < latestMoveSeq.load() and epochTime() - lastMoveEnd < MoveFrame: return
    lastMoveRun = ev.moveSeq
    var e = ev
    e.moveSeq = 0
    worker(e)
    lastMoveEnd = epochTime()

proc worker(ev: Event) {.thread.} =
  {.cast(gcsafe).}:
    if ev.kind == evMouseMove and ev.moveSeq != 0:
      moveWorker(ev)
      return
    var e = ev
    var chain: seq[ControlId]
    var cb: DispatchProc = nil
    guarded:
      chain = propagationChain(e.id)
      let f = control(e.window)
      if f != nil and f of Window: cb = Window(f).dispatch
    if cb.isNil: return
    for cid in chain:
      e.current = cid
      try:
        cb(e)
      except CatchableError as ex:
        stderr.writeLine("wdgui: Exception dans le gestionnaire d'événements: ", ex.msg)
      if e.propagationStopped: break
    # fermeture : le gestionnaire (surfermeture) a fini, la fenêtre peut être détruite
    if e.kind == evWindowClose:
      guarded:
        let f = control(e.window)
        if f != nil and f of Window: Window(f).closeWaiting = false
      wakeUI()

var quitHooks: seq[proc () {.nimcall, gcsafe.}]
var dispatchDone: Atomic[bool]
const QuitGrace = 3.0   ## secondes laissées aux gestionnaires en cours à la fermeture

proc onApplicationQuit*(p: proc () {.nimcall, gcsafe.}) =
  ## Procédure appelée quand la dernière fenêtre se ferme, avant d'attendre les
  ## gestionnaires encore actifs (sert à interrompre un long calcul, l'IA par exemple).
  quitHooks.add p

proc reapWithin(activeThreads: var seq[ptr Thread[Event]], seconds: float) =
  # Fermeture : attend les gestionnaires au plus `seconds`, puis abandonne ceux qui
  # tournent encore (le processus se termine juste après).
  let t1 = epochTime() + seconds
  while true:
    var i = 0
    while i < activeThreads.len:
      if not running(activeThreads[i][]):
        joinThread(activeThreads[i][])
        deallocShared(activeThreads[i])
        activeThreads.del(i)
      else:
        inc i
    if activeThreads.len == 0 or epochTime() >= t1: break
    sleep(10)

proc reap(activeThreads: var seq[ptr Thread[Event]], waitAll: bool) =
  var i = 0
  while i < activeThreads.len:
    if waitAll or not running(activeThreads[i][]):
      joinThread(activeThreads[i][])
      deallocShared(activeThreads[i])
      activeThreads.del(i)
    else:
      inc i

proc dispatchLoop() {.thread.} =
  {.cast(gcsafe).}:
    var activeThreads: seq[ptr Thread[Event]]
    while true:
      let ev = eventQueue.recv()              # pop (blocking).
      if int(ev.id) < 0: break                # stop sentinel.
      reap(activeThreads, false)
      if dispatchMode == dmSequential:
        worker(ev)
        continue
      while activeThreads.len >= max(1, maxConcurrentThreads):
        joinThread(activeThreads[0][])
        deallocShared(activeThreads[0])
        activeThreads.delete(0)
      let th = cast[ptr Thread[Event]](allocShared0(sizeof(Thread[Event])))
      createThread(th[], worker, ev)     # fil de discussion dédié à cet événement.
      activeThreads.add th
    reapWithin(activeThreads, QuitGrace)
  dispatchDone.store(true)

var spawned {.threadvar.}: seq[ptr Thread[Event]]

proc spawnNow(e: Event) {.nimcall, gcsafe.} =
  # Exécute immédiatement un événement dans un nouveau thread (fenêtres avec `alwaysThreaded`, par ex. les boîtes de dialogue) :
  # elles continuent de fonctionner même lorsque le répartiteur (dispatcher) est bloqué par un gestionnaire en attente de leur intervention.
  guarded:
    reap(spawned, false)
    let th = cast[ptr Thread[Event]](allocShared0(sizeof(Thread[Event])))
    createThread(th[], worker, e)
    spawned.add th

proc pendingEvents*(): int =
  # Nombre d’événements ajoutés mais pas encore retirés.
  {.cast(gcsafe).}:
    result = eventQueue.peek()

# Utilitaires d’interface utilisateur (UI)

proc topModal(): Window =
  for i in countdown(allWindows.high, 0):
    let w = allWindows[i]
    if w.isModal and w.opened and not w.closeRequested: return w

proc blocked(f: Window, bringToFront = false): bool =
  # Vrai lorsqu’une fenêtre modale autre que `f` est ouverte (celle-ci récupère alors le focus).
  let m = topModal()
  result = m != nil and m != f
  if result and bringToFront and m.sdlWin != nil: discard SDL_RaiseWindow(m.sdlWin)

proc windowFromSdl(id: uint32): Window =
  for f in allWindows:
    if f.sdlWin != nil and f.sdlId == id: return f

# Fichiers ouverts par le système avant l'ouverture de la première fenêtre (macOS : fichier
# déposé sur l'icône de l'application, ou ouvert depuis le Finder, au lancement).
var pendingDrops: seq[string]

proc mainWindow(): Window =
  # Fenêtre qui reçoit les fichiers ouverts par le système : la première ouverte.
  for f in allWindows:
    if f.sdlWin != nil and f.opened and not f.closeRequested: return f

proc flushDrops(f: Window) =
  if pendingDrops.len == 0: return
  let l = pendingDrops
  pendingDrops.setLen 0
  for p in l: emit(f, evDrop, index = 0, text = p)

proc buttonFrom(b: uint8): MouseButton =
  case b
  of 1: mbLeft
  of 2: mbMiddle
  of 3: mbRight
  else: mbNone

proc updateCursor(c: Control, x, y: float) =
  var id = SDL_SYSTEM_CURSOR_DEFAULT
  if c != nil and c.isActive: id = c.mouseCursor(x, y)
  if id < 0 or id > cursors.high: id = 0
  if id != currentCursor:
    if cursors[id] == nil: cursors[id] = SDL_CreateSystemCursor(id.cint)
    if cursors[id] != nil: discard SDL_SetCursor(cursors[id])
    currentCursor = id

proc updateHover(f: Window, c: Control, x, y: float) =
  if c == f.hoveredControl: return
  let a = f.hoveredControl
  if a != nil:
    a.hovered = false
    emit(a, evMouseLeave, x = x, y = y)
  f.hoveredControl = c
  f.hoverSince = SDL_GetTicks()
  f.tooltipShown = false
  if c != nil:
    c.hovered = true
    emit(c, evMouseEnter, x = x, y = y)
  f.dirty = true

proc findButton(c: Control, isCancel: bool): Control =
  if not c.visible or not c.isActive: return nil
  if (isCancel and c.isCancelButton) or (not isCancel and c.isDefaultButton): return c
  if c of Container:
    let k = Container(c)
    for i, e in k.children:
      if k.childShown(i):
        let r = findButton(e, isCancel)
        if r != nil: return r

proc realize(f: Window) =
  let flags = if f.resizable: SDL_WINDOW_RESIZABLE else: 0'u64
  f.sdlWin = SDL_CreateWindow(f.title.cstring, f.width.cint, f.height.cint, flags)
  if f.sdlWin == nil:
    stderr.writeLine("wdgui: impossible de créer la fenêtre: ", $SDL_GetError())
    f.closed = true
    return
  f.sdlRen = SDL_CreateRenderer(f.sdlWin, nil)
  discard SDL_SetRenderVSync(f.sdlRen, 1)
  discard SDL_SetRenderDrawBlendMode(f.sdlRen, SDL_BLENDMODE_BLEND)
  f.sdlId = SDL_GetWindowID(f.sdlWin)
  let owner = f.modalFor
  if f.placed and owner == nil:
    discard SDL_SetWindowPosition(f.sdlWin, f.placeX.cint, f.placeY.cint)
  if owner != nil and owner.sdlWin != nil:
    # child window of its owner, centered horizontally, in the upper third
    discard SDL_SetWindowParent(f.sdlWin, owner.sdlWin)
    if f.isModal: discard SDL_SetWindowModal(f.sdlWin, true)
    var ox, oy, ow, oh: cint
    discard SDL_GetWindowPosition(owner.sdlWin, addr ox, addr oy)
    discard SDL_GetWindowSize(owner.sdlWin, addr ow, addr oh)
    discard SDL_SetWindowPosition(f.sdlWin, cint(int(ox) + (int(ow) - f.width) div 2),
                                  cint(int(oy) + max(0, (int(oh) - f.height) div 3)))
  if f.isModal:
    discard SDL_RaiseWindow(f.sdlWin)
    activeWindow = f
  f.drawing = newDrawing(f.sdlRen)
  f.appliedTitle = f.title
  f.applyIcon()
  f.opened = true
  f.dirty = true
  emit(f, evWindowOpen)
  if f.modalFor == nil: flushDrops(f)

proc applyStateRequest(f: Window) =
  # Agrandir, réduire, restaurer, plein écran (sur le fil de l'interface).
  f.stateRequested = false
  let w = f.sdlWin
  if w == nil: return
  let full = (SDL_GetWindowFlags(w) and SDL_WINDOW_FULLSCREEN) != 0
  if f.stateRequest != wsFullscreen and full: discard SDL_SetWindowFullscreen(w, false)
  case f.stateRequest
  of wsNormal:
    discard SDL_RestoreWindow(w)
    discard SDL_RaiseWindow(w)           # « restaurer » ramène aussi la fenêtre au premier plan
  of wsMaximized: discard SDL_MaximizeWindow(w)
  of wsMinimized: discard SDL_MinimizeWindow(w)
  of wsFullscreen: discard SDL_SetWindowFullscreen(w, true)
  f.dirty = true

proc readState(f: Window) =
  if f.sdlWin != nil: f.winState = currentWindowState(f)

proc destroyWindow(f: Window) =
  if f.sdlWin != nil:
    # ressources des contrôles (polices, textures, documents) avant le moteur de rendu.
    f.flushDisposals()
    disposeTree(f.root)
    if f.popup != nil: f.popup.dispose()
    if f.sdlTextInputActive: discard SDL_StopTextInput(f.sdlWin)
    if f.drawing != nil: f.drawing.dispose()
    SDL_DestroyRenderer(f.sdlRen)
    SDL_DestroyWindow(f.sdlWin)
    # fenêtre rattachée (boîte, palette) : le clavier revient à sa fenêtre parente.
    let owner = f.modalFor
    if owner != nil and owner.sdlWin != nil and owner.opened and not owner.closeRequested:
      discard SDL_RaiseWindow(owner.sdlWin)
  f.sdlWin = nil
  f.sdlRen = nil
  f.drawing = nil
  f.opened = false
  f.closed = true

proc barPress(f: Window, c: Control, x, y: float): bool =
  # Clic sur un ascenseur dessiné par drawScrollBar : page précédente / suivante sur le rail,
  # saisie du curseur pour un défilement rapide.
  var o = c
  while o != nil:
    for vertical in [true, false]:
      let tr = if vertical: o.vScroll else: o.hScroll
      if tr.area.w > 0 and tr.area.containsPoint(x, y) and o.isActive:
        if not tr.active: return true
        let th = tr.thumbRect(vertical)
        let p = if vertical: y else: x
        let a = if vertical: th.y else: th.x
        let l = if vertical: th.h else: th.w
        if p < a: o.scrollTrackTo(vertical, max(0.0, tr.pos - tr.span))
        elif p > a + l: o.scrollTrackTo(vertical, min(tr.total - tr.span, tr.pos + tr.span))
        else:
          f.barDrag = o
          f.barVertical = vertical
          f.barGrab = p - a
        o.markDirty()
        return true
    o = o.parent
  false

proc barMove(f: Window, x, y: float) =
  let o = f.barDrag
  let v = f.barVertical
  let tr = if v: o.vScroll else: o.hScroll
  let th = tr.thumbRect(v)
  let room = (if v: tr.area.h - th.h else: tr.area.w - th.w)
  let p = (if v: y - tr.area.y else: x - tr.area.x) - f.barGrab
  if room > 0 and tr.total > tr.span:
    o.scrollTrackTo(v, clamp(p / room, 0.0, 1.0) * (tr.total - tr.span))

proc drawTooltip(f: Window, d: Drawing, t: Theme) =
  let c = f.hoveredControl
  let w = d.textWidth(c.tooltip) + 16
  let h = d.textHeight + 10
  var x = f.mouseX + 12
  var y = f.mouseY + 20
  if x + w > float(f.width): x = float(f.width) - w - 2
  if y + h > float(f.height): y = f.mouseY - h - 6
  let r = rect(x, y, w, h)
  d.shadow(r, 4, t.shadow)
  d.fillRoundRect(r, 4, t.border)
  d.fillRoundRect(r.shrink(1), 3, if t.dark: t.surface else: t.fieldBg)
  d.textIn(r, c.tooltip, t.text, alCenter)

proc drawWindow(f: Window) =
  f.flushDisposals()
  f.animating = false
  let d = f.drawing
  let t = f.theme
  d.configure(t)
  if f.appliedTitle != f.title:
    discard SDL_SetWindowTitle(f.sdlWin, f.title.cstring)
    f.appliedTitle = f.title
  f.applyIcon()
  var w, h: cint
  discard SDL_GetWindowSize(f.sdlWin, addr w, addr h)
  f.width = int(w)
  f.height = int(h)
  # zone sûre : en plein écran ou fenêtre agrandie sur un MacBook à encoche, le haut de
  # l'écran est réservé (SDL_GetWindowSafeArea) ; ailleurs, toute la fenêtre est utilisée.
  var top = 0.0
  let fl = SDL_GetWindowFlags(f.sdlWin)
  if (fl and (SDL_WINDOW_FULLSCREEN or SDL_WINDOW_MAXIMIZED)) != 0:
    var sa: SDL_Rect
    if SDL_GetWindowSafeArea(f.sdlWin, addr sa) and sa.y > 0 and sa.y < h div 4: top = float(sa.y)
  f.safeTop = top
  layoutControl(f.root, rect(0, top, float(w), float(h) - top), d, t)
  d.clearWith(t.windowBg)
  drawTree(f.root, d, t)
  if f.popup != nil or (f.tooltipShown and f.hoveredControl != nil and f.hoveredControl.tooltip.len > 0):
    let saved = d.suspendClip()
    if f.popup != nil: f.popup.draw(d, t)
    elif f.tooltipShown and f.hoveredControl != nil and f.hoveredControl.tooltip.len > 0: drawTooltip(f, d, t)
    d.restoreClip(saved)
  discard SDL_RenderPresent(f.sdlRen)
  f.dirty = f.animating      # a control asked for another frame (animation)
# SDL event translation
proc handleEvent(e: var SDL_Event) =
  let typ = cast[ptr SDL_CommonEvent](addr e).typ
  let mods = SDL_GetModState()
  case typ
  of SDL_EVENT_DROP_FILE:
    # index : 1 déposé sur une fenêtre, 0 ouvert par le système (icône, Finder, Dock)
    let de = cast[ptr SDL_DropEvent](addr e)
    if de.data == nil: return
    let path = $de.data
    var f = if de.windowID != 0: windowFromSdl(de.windowID) else: nil
    let surFenetre = f != nil
    if f == nil: f = mainWindow()
    if f == nil: pendingDrops.add path
    else: emit(f, evDrop, index = (if surFenetre: 1 else: 0), text = path)
  of SDL_EVENT_QUIT:
    # Cmd+Q, fin de session : comme la case de fermeture, le gestionnaire de fermeture de
    # chaque fenêtre est appelé (enregistrement) avant sa destruction.
    for f in allWindows:
      if f.opened and not f.manualClose and not f.closeRequested:
        f.closeWaiting = true
        f.closeWaitSince = SDL_GetTicks()
        emit(f, evWindowClose)
        f.closeRequested = true
  of SDL_EVENT_WINDOW_SHOWN .. SDL_EVENT_WINDOW_CLOSE_REQUESTED:
    let we = cast[ptr SDL_WindowEvent](addr e)
    let f = windowFromSdl(we.windowID)
    if f == nil: return
    f.dirty = true
    case typ
    of SDL_EVENT_WINDOW_CLOSE_REQUESTED:
      if blocked(f, true): return
      if not f.manualClose:
        # la destruction attend la fin du gestionnaire de fermeture : il travaille encore sur
        # les contrôles de la fenêtre (enregistrement, réglages) ; sinon il s'exécutait sur une
        # fenêtre détruite, voire après SDL_Quit (plantage à la sortie, macOS)
        f.closeWaiting = true
        f.closeWaitSince = SDL_GetTicks()
      emit(f, evWindowClose)
      if not f.manualClose: f.closeRequested = true
    of SDL_EVENT_WINDOW_RESIZED:
      readState(f)
      emit(f, evWindowResize, x = float(we.data1), y = float(we.data2))
    of SDL_EVENT_WINDOW_MINIMIZED, SDL_EVENT_WINDOW_MAXIMIZED, SDL_EVENT_WINDOW_RESTORED,
       SDL_EVENT_WINDOW_SHOWN:
      let before = f.winState
      readState(f)
      if f.winState != before: emit(f, evWindowResize, x = float(f.width), y = float(f.height), text = $f.winState)
    of SDL_EVENT_WINDOW_FOCUS_GAINED:
      if blocked(f, true): return
      activeWindow = f
      emit(f, evWindowActivate)
    of SDL_EVENT_WINDOW_FOCUS_LOST:
      closePopup(f)
      emit(f, evWindowDeactivate)
    of SDL_EVENT_WINDOW_MOUSE_LEAVE: updateHover(f, nil, f.mouseX, f.mouseY)
    else: discard
  of SDL_EVENT_MOUSE_MOTION:
    let me = cast[ptr SDL_MouseMotionEvent](addr e)
    let f = windowFromSdl(me.windowID)
    if f == nil or blocked(f): return
    let x = float(me.x)
    let y = float(me.y)
    f.mouseX = x
    f.mouseY = y
    if f.barDrag != nil:
      barMove(f, x, y)
      f.dirty = true
      return
    let inPopup = f.popup != nil and f.popup.rect.containsPoint(x, y)
    let under = if inPopup: nil else: controlAt(f.root, x, y)
    let target = if f.capturedControl != nil: f.capturedControl
                elif inPopup: f.popup
                else: under
    if not inPopup: updateHover(f, under, x, y)
    if f.tooltipShown:
      f.tooltipShown = false
      f.hoverSince = SDL_GetTicks()
    updateCursor(target, x, y)
    if target != nil and (target == f.popup or target.isActive):
      target.onMouse(MouseEvent(action: maMove, x: x, y: y, mods: mods))
    if f.mouseMoveEvents and target != nil and target != f.popup:
      emit(target, evMouseMove, x = x, y = y, mods = mods)
    f.dirty = true
  of SDL_EVENT_MOUSE_BUTTON_DOWN:
    let be = cast[ptr SDL_MouseButtonEvent](addr e)
    let f = windowFromSdl(be.windowID)
    if f == nil or blocked(f, true): return
    activeWindow = f
    let x = float(be.x)
    let y = float(be.y)
    let b = buttonFrom(be.button)
    f.dirty = true
    f.tooltipShown = false
    if f.popup != nil:
      if f.popup.rect.containsPoint(x, y):
        f.popup.onMouse(MouseEvent(action: maPress, x: x, y: y, button: b, clicks: int(be.clicks), mods: mods))
        return
      closePopup(f)
      return
    let c = controlAt(f.root, x, y)
    if c == nil or not c.isActive: return
    if b == mbLeft and barPress(f, c, x, y): return
    var fc = c
    while fc != nil and not fc.focusable: fc = fc.parent
    if b == mbLeft and fc != nil:
      # le contrôle cliqué est sous le pointeur, donc déjà visible : les panneaux ne défilent
      # pas pour le montrer en entier (sinon le contenu glisse sous la souris)
      f.focusByMouse = true
      setFocusInternal(f, fc)
      f.focusByMouse = false
    f.capturedControl = c
    f.pressedOn[b] = c
    if b == mbLeft: c.pressed = true
    let hi = c.hitInfo(x, y)
    c.onMouse(MouseEvent(action: maPress, x: x, y: y, button: b, clicks: int(be.clicks), mods: mods))
    emit(c, evButtonDown, x = x, y = y, button = b, mods = mods, index = hi.index, column = hi.column)
  of SDL_EVENT_MOUSE_BUTTON_UP:
    let be = cast[ptr SDL_MouseButtonEvent](addr e)
    let f = windowFromSdl(be.windowID)
    if f == nil or blocked(f): return
    let x = float(be.x)
    let y = float(be.y)
    let b = buttonFrom(be.button)
    f.dirty = true
    if f.barDrag != nil:
      f.barDrag = nil
      return
    if f.capturedControl == nil and f.popup != nil:
      if f.popup.rect.containsPoint(x, y):
        f.popup.onMouse(MouseEvent(action: maRelease, x: x, y: y, button: b, clicks: int(be.clicks), mods: mods))
      return
    let c = if f.capturedControl != nil: f.capturedControl else: controlAt(f.root, x, y)
    f.capturedControl = nil
    if c == nil: return
    c.pressed = false
    let under = controlAt(f.root, x, y)
    let hi = c.hitInfo(x, y)
    c.onMouse(MouseEvent(action: maRelease, x: x, y: y, button: b, clicks: int(be.clicks), mods: mods))
    emit(c, evButtonUp, x = x, y = y, button = b, mods = mods, index = hi.index, column = hi.column)
    if under == c and f.pressedOn[b] == c and c.isActive:
      let isDouble = be.clicks >= 2
      let kind = case b
                   of mbLeft: (if isDouble: evDoubleClick else: evClick)
                   of mbRight: (if isDouble: evRightDoubleClick else: evRightClick)
                   of mbMiddle: (if isDouble: evMiddleDoubleClick else: evMiddleClick)
                   of mbNone: evNone
      if kind != evNone:
        emit(c, kind, x = x, y = y, button = b, mods = mods, index = hi.index, column = hi.column)
    f.pressedOn[b] = nil
  of SDL_EVENT_MOUSE_WHEEL:
    let we = cast[ptr SDL_MouseWheelEvent](addr e)
    let f = windowFromSdl(we.windowID)
    if f == nil or blocked(f): return
    # Sens du système : avec le défilement « naturel » de macOS, SDL donne déjà des valeurs
    # inversées (direction = SDL_MOUSEWHEEL_FLIPPED) ; les ré-inverser imposait le sens de
    # Linux et Windows à tous les systèmes.
    let dx = float(we.x)
    let dy = float(we.y)
    f.dirty = true
    if f.popup != nil and f.popup.rect.containsPoint(f.mouseX, f.mouseY):
      discard f.popup.onWheel(dx, dy)
      return
    let c = controlAt(f.root, f.mouseX, f.mouseY)
    var p = c
    while p != nil and not (p.isActive and p.onWheel(dx, dy)): p = p.parent
    if c != nil: emit(c, evWheel, x = f.mouseX, y = f.mouseY, dx = dx, dy = dy, mods = mods)
  of SDL_EVENT_KEY_DOWN, SDL_EVENT_KEY_UP:
    let ke = cast[ptr SDL_KeyboardEvent](addr e)
    let f = windowFromSdl(ke.windowID)
    if f == nil or blocked(f): return
    f.dirty = true
    let target: Control = if f.focusedControl != nil: f.focusedControl else: f
    if typ == SDL_EVENT_KEY_UP:
      target.onKeyUp(KeyEvent(key: ke.key, mods: ke.modifiers))
      emit(target, evKeyUp, key = ke.key, mods = ke.modifiers)
      return
    let ek = KeyEvent(key: ke.key, mods: ke.modifiers, isRepeat: ke.repeat)
    if f.popup != nil:
      if ke.key == SDLK_ESCAPE:
        closePopup(f)
        return
      if f.popup.onKey(ek): return
    var consumed = false
    if ke.key == SDLK_TAB and (ke.modifiers and KMOD_CTRL) == 0 and
       not (f.focusedControl != nil and f.focusedControl.isActive and f.focusedControl.acceptsTab):
      focusNext(f, if (ke.modifiers and KMOD_SHIFT) != 0: -1 else: 1)
      consumed = true
    elif f.focusedControl != nil and f.focusedControl.isActive:
      consumed = f.focusedControl.onKey(ek)
    if not consumed and (ke.key == SDLK_RETURN or ke.key == SDLK_KP_ENTER):
      let b = findButton(f.root, false)
      if b != nil: emit(b, evClick, button = mbLeft)
    elif not consumed and ke.key == SDLK_ESCAPE:
      let b = findButton(f.root, true)
      if b != nil: emit(b, evClick, button = mbLeft)
    emit(target, evKeyDown, key = ke.key, mods = ke.modifiers, isRepeat = ke.repeat)
  of SDL_EVENT_TEXT_INPUT:
    let te = cast[ptr SDL_TextInputEvent](addr e)
    let f = windowFromSdl(te.windowID)
    if f == nil or te.text == nil or blocked(f): return
    let s = $te.text
    let c = f.focusedControl
    if c != nil and c.isActive and c.acceptsText:
      c.onText(s)
      emit(c, evTextInput, text = s)
    f.dirty = true
  else: discard   # wakeEvent et autres : un seul passage dans la boucle (redessin).

proc tick() =
  serviceClipboard()
  let nowTicks = SDL_GetTicks()
  for f in allWindows:
    if not f.opened: continue
    let s = f.hoveredControl
    if s != nil and s.tooltip.len > 0 and not f.tooltipShown and f.popup == nil and
       nowTicks - f.hoverSince > 600:
      f.tooltipShown = true
      f.dirty = true
    let c = f.focusedControl
    let wantsText = c != nil and c.isActive and c.acceptsText
    if wantsText != f.sdlTextInputActive:
      if wantsText: discard SDL_StartTextInput(f.sdlWin)
      else: discard SDL_StopTextInput(f.sdlWin)
      f.sdlTextInputActive = wantsText
    if wantsText:
      # position du curseur de saisie (fenêtre de composition des méthodes de saisie)
      let a = c.textInputArea
      if a.w > 0 and a.h > 0:
        var r = SDL_Rect(x: cint(a.x), y: cint(a.y), w: cint(a.w), h: cint(a.h))
        discard SDL_SetTextInputArea(f.sdlWin, addr r, 0)
    if wantsText:
      let blink = (nowTicks div 530) mod 2 == 0
      if blink != f.caretVisible:
        f.caretVisible = blink
        f.dirty = true

# UI loop

proc uiLoop() {.thread.} =
  {.cast(gcsafe).}:
    # Windows : SDL_RaiseWindow passe vraiment la fenêtre au premier plan (sans cela, après
    # une boîte de dialogue du système, Windows se contente de faire clignoter la barre des tâches)
    discard SDL_SetHint("SDL_FORCE_RAISEWINDOW", "1")
    if not SDL_Init(SDL_INIT_VIDEO):
      stderr.writeLine("wdgui: SDL_Init échec: ", $SDL_GetError())
      quitFlag.store(true)
      return
    when defined(sdlttf):
      if not TTF_Init(): stderr.writeLine("wdgui: TTF_Init échec, utilisation d'une police bitmap")
    guarded:
      wakeEvent = SDL_RegisterEvents(1)
      directSpawn = spawnNow
      uiThreadId = getThreadId()
      sdlReady = true
    var hadWindow = false
    while not quitFlag.load:
      var finished = false
      guarded:
        var openCount = 0
        for f in allWindows:
          if f.closeRequested and not f.closed:
            # attente du gestionnaire de fermeture (10 s au plus)
            if f.closeWaiting and SDL_GetTicks() - f.closeWaitSince < 10_000'u64:
              if f.opened: inc openCount
              continue
            f.closeWaiting = false
            destroyWindow(f)
          elif not f.closed and f.sdlWin == nil: realize(f)
          if f.opened and f.stateRequested: applyStateRequest(f)
          if f.opened and f.raiseCount > 0 and SDL_GetTicks() >= f.raiseAt:
            # premier plan : répété (0, 150, 300 ms) car la fermeture d'une boîte de dialogue
            # du système ou le relâchement du clic peuvent rendre la main à l'autre fenêtre
            discard SDL_RaiseWindow(f.sdlWin)
            dec f.raiseCount
            f.raiseAt = SDL_GetTicks() + 150
          if f.opened: inc openCount
        if openCount > 0: hadWindow = true
        elif hadWindow: finished = true
      if finished: break
      var e: SDL_Event
      if SDL_WaitEventTimeout(addr e, 16):
        guarded: handleEvent(e)
        while SDL_PollEvent(addr e):
          guarded: handleEvent(e)
      guarded:
        tick()
        for f in allWindows:
          if f.opened and f.dirty: drawWindow(f)
    guarded:
      for f in allWindows:
        if not f.closed: destroyWindow(f)
      sdlReady = false
      directSpawn = nil
      uiThreadId = 0
    reap(spawned, true)
    for c in cursors:
      if c != nil: SDL_DestroyCursor(c)
    SDL_Quit()

proc stopDispatcher() =
  # Les gestionnaires encore actifs sont prévenus (onApplicationQuit) puis attendus
  # quelques secondes au plus : une fenêtre fermée pendant un long calcul ne fige plus
  # l'application.
  for h in quitHooks:
    try: h() except CatchableError: discard
  eventQueue.send(Event(kind: evNone, id: ControlId(-1)))
  let t1 = epochTime() + QuitGrace + 1.0
  while not dispatchDone.load() and epochTime() < t1: sleep(10)
  if dispatchDone.load(): joinThread(dispatchThread)

proc runApplication*() =
  # Lance l'interface : la boucle de l'interface utilisateur s'exécute dans le thread appelant (obligatoire sous macOS :
  # appelez-la depuis le thread principal) ; le répartiteur (dispatcher) s'exécute dans son propre thread.
  # La fonction rend la main lorsque toutes les fenêtres sont fermées ou après un appel à `quitApplication()`.
  quitFlag.store(false)
  dispatchDone.store(false)
  createThread(dispatchThread, dispatchLoop)
  uiLoop()
  stopDispatcher()

proc runApplicationInBackground*() =
  # Variante non bloquante : la boucle de l'interface utilisateur s'exécute sur un thread dédié (Windows / Linux).
  # Sur macOS, Cocoa exige le thread principal ; cette procédure se comporte donc
  # comme `runApplication` (mode bloquant).
  when defined(macosx):
    runApplication()
  else:
    quitFlag.store(false)
    dispatchDone.store(false)
    createThread(dispatchThread, dispatchLoop)
    createThread(uiThread, uiLoop)

proc waitApplicationEnd*() =
  # Attendre la fin d'une application démarrée en arrière plan (`runApplicationInBackground`).
  when not defined(macosx):
    joinThread(uiThread)
    stopDispatcher()

proc quitApplication*() =
  # Fermer toutes les fenêtre et termine la boucle UI (appelable par n'importe quel fil).
  guarded:
    for f in allWindows: f.closeRequested = true
  quitFlag.store(true)
  wakeUI()
