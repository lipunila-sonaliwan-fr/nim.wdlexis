# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - paquet serie : ports série (USB-série CH340/CP210x/FTDI, ACM, COM)
#
# Donne accès aux ports série du système pour piloter un appareil depuis
# Lexis+ : graveur laser ou CNC (GRBL), Arduino, imprimante 3D, modem...
#
#   pour chaque p dans serie.ports()
#       afficher(p.chemin, p.description)
#   fin
#   s = serie.ouvrir("/dev/ttyUSB0", 115200)     && "COM3" sous Windows
#   s:ecrire("?")
#   r = s:lire(256, 200)                         && au plus 256 octets, 200 ms
#   s:fermer()
#
# Lecture non bloquante par défaut (délai 0) : idéal dans une minuterie de
# l'interface. Avec un délai, l'attente libère l'interpréteur (L.blocking).
#
# Linux : l'utilisateur doit appartenir au groupe « dialout » (ou « uucp »).
# Windows : chemins COM1..COM256 (le préfixe \\.\ est ajouté automatiquement).

import std/[os, strutils, algorithm, times]
import ../lexis/api

when defined(windows):
  import std/winlean
else:
  import std/[posix, termios]

type
  SerialPort = ref object of LUser
    path: string
    baud: int
    when defined(windows):
      h: Handle
    else:
      fd: cint
    isOpen: bool
    bytesIn, bytesOut: int64

when defined(windows):
  type
    DCB {.bycopy.} = object
      DCBlength, BaudRate, flags: int32
      wReserved, XonLim, XoffLim: uint16
      ByteSize, Parity, StopBits: uint8
      XonChar, XoffChar, ErrorChar, EofChar, EvtChar: char
      wReserved1: uint16
    COMMTIMEOUTS {.bycopy.} = object
      ReadIntervalTimeout, ReadTotalTimeoutMultiplier, ReadTotalTimeoutConstant: int32
      WriteTotalTimeoutMultiplier, WriteTotalTimeoutConstant: int32
    COMSTAT {.bycopy.} = object
      flags, cbInQue, cbOutQue: int32

  proc GetCommState(h: Handle, d: ptr DCB): WINBOOL {.stdcall, dynlib: "kernel32", importc.}
  proc SetCommState(h: Handle, d: ptr DCB): WINBOOL {.stdcall, dynlib: "kernel32", importc.}
  proc SetCommTimeouts(h: Handle, t: ptr COMMTIMEOUTS): WINBOOL {.stdcall, dynlib: "kernel32", importc.}
  proc PurgeComm(h: Handle, f: int32): WINBOOL {.stdcall, dynlib: "kernel32", importc.}
  proc EscapeCommFunction(h: Handle, f: int32): WINBOOL {.stdcall, dynlib: "kernel32", importc.}
  proc ClearCommError(h: Handle, e: ptr int32, s: ptr COMSTAT): WINBOOL {.stdcall, dynlib: "kernel32", importc.}
  proc QueryDosDeviceW(name: WideCString, target: WideCString, max: int32): int32 {.stdcall, dynlib: "kernel32", importc.}
  const
    SETRTS = 3'i32
    CLRRTS = 4'i32
    SETDTR = 5'i32
    CLRDTR = 6'i32
    PURGE_TXCLEAR = 0x0004'i32
    PURGE_RXCLEAR = 0x0008'i32
else:
  var
    TIOCMBIS {.importc, header: "<sys/ioctl.h>".}: culong
    TIOCMBIC {.importc, header: "<sys/ioctl.h>".}: culong
    TIOCM_DTR {.importc, header: "<sys/ioctl.h>".}: cint
    TIOCM_RTS {.importc, header: "<sys/ioctl.h>".}: cint
    FIONREAD {.importc, header: "<sys/ioctl.h>".}: culong
  proc c_ioctl(fd: cint, req: culong): cint {.importc: "ioctl", header: "<sys/ioctl.h>", varargs.}

  proc baudConst(b: int): Speed =
    case b
    of 300: B300
    of 1200: B1200
    of 2400: B2400
    of 4800: B4800
    of 9600: B9600
    of 19200: B19200
    of 38400: B38400
    of 57600: B57600
    of 115200: B115200
    of 230400: B230400
    else: Speed(0)

proc closePort(p: SerialPort) =
  if not p.isOpen: return
  p.isOpen = false
  when defined(windows):
    discard closeHandle(p.h)
  else:
    discard posix.close(p.fd)

proc checkPort(L: Interp, a: seq[Value], fname: string): SerialPort =
  result = L.checkUser[:SerialPort](a, 1, fname, "port série")
  if not result.isOpen: rtError("serie : " & fname & " : le port " & result.path & " est fermé")

proc readSys(path: string): string =
  try: readFile(path).strip except CatchableError: ""

proc listPorts(): seq[(string, string, string, string)] =
  ## (chemin, description, vendeur:produit, fabricant)
  when defined(windows):
    var buf = newWideCString("", 512)
    for i in 1 .. 256:
      let name = "COM" & $i
      if QueryDosDeviceW(newWideCString(name), buf, 512) > 0:
        let tgt = $buf
        var d = "port série"
        let low = tgt.toLowerAscii
        if "usbser" in low: d = "USB (ACM)"
        elif "ch34" in low or "ch341" in low: d = "USB-série CH340"
        elif "silab" in low or "cp210" in low: d = "USB-série CP210x"
        elif "vcp" in low or "ftdi" in low: d = "USB-série FTDI"
        result.add (name, d & " (" & tgt & ")", "", "")
  elif defined(macosx):
    for f in walkPattern("/dev/cu.*"):
      let n = f.extractFilename
      if "Bluetooth" in n or "debug" in n.toLowerAscii: continue
      var d = "port série"
      if "usbserial" in n or "wchusbserial" in n: d = "USB-série"
      elif "usbmodem" in n: d = "USB (ACM)"
      result.add (f, d, "", "")
  else:
    var names: seq[string]
    for pat in ["/dev/ttyUSB*", "/dev/ttyACM*", "/dev/ttyAMA*", "/dev/rfcomm*"]:
      for f in walkPattern(pat): names.add f
    for f in walkPattern("/dev/ttyS*"):
      # les ttyS sans matériel réel ont un pilote « serial8250 » sans port
      let n = f.extractFilename
      let drv = "/sys/class/tty/" & n & "/device/driver"
      if symlinkExists(drv) and readSys("/sys/class/tty/" & n & "/device/resources").len > 0:
        names.add f
    names.sort
    for f in names:
      let n = f.extractFilename
      var desc = "port série"
      var id, fab = ""
      let dev = "/sys/class/tty/" & n & "/device"
      if dirExists(dev):
        var drv = ""
        try: drv = expandSymlink(dev & "/driver").extractFilename except CatchableError: discard
        # remonte jusqu'au périphérique USB (idVendor)
        var d = dev
        try: d = expandFilename(dev) except CatchableError: discard
        for _ in 0 .. 4:
          if fileExists(d / "idVendor"):
            id = readSys(d / "idVendor") & ":" & readSys(d / "idProduct")
            fab = readSys(d / "manufacturer")
            let prod = readSys(d / "product")
            if prod.len > 0: desc = prod
            break
          d = d.parentDir
        case drv
        of "ch341-uart", "ch341": desc = "USB-série CH340" & (if desc != "port série": " (" & desc & ")" else: "")
        of "cp210x": desc = "USB-série CP210x" & (if desc != "port série": " (" & desc & ")" else: "")
        of "ftdi_sio": desc = "USB-série FTDI" & (if desc != "port série": " (" & desc & ")" else: "")
        of "cdc_acm": desc = "USB (ACM)" & (if desc != "port série": " " & desc else: "")
        else: discard
      result.add (f, desc, id, fab)

proc openSerie(L: Interp): Value =
  let pm = newLib()

  pm.fn "ecrire", proc (L: Interp, a: seq[Value]): seq[Value] =
    let p = L.checkPort(a, "ecrire")
    let s = L.checkStr(a, 2, "ecrire")
    if s.len == 0: return @[intV(0)]
    var done = 0
    when defined(windows):
      var w: int32
      L.blocking:
        if writeFile(p.h, unsafeAddr s[0], int32(s.len), addr w, nil) == 0:
          w = -1
      if w < 0: rtError("serie : écriture sur " & p.path & " : " & osErrorMsg(osLastError()))
      done = int(w)
    else:
      let deadline = epochTime() + 5.0
      var err = ""
      L.blocking:
        while done < s.len:
          let n = posix.write(p.fd, unsafeAddr s[done], s.len - done)
          if n > 0: done += n
          elif n < 0 and errno != EAGAIN and errno != EINTR:
            err = osErrorMsg(osLastError()); break
          else:
            if epochTime() > deadline: err = "délai dépassé"; break
            var wf: TFdSet
            FD_ZERO(wf); FD_SET(p.fd, wf)
            var tv = Timeval(tv_sec: posix.Time(0), tv_usec: Suseconds(50000))
            discard select(p.fd + 1, nil, addr wf, nil, addr tv)
      if err.len > 0: rtError("serie : écriture sur " & p.path & " : " & err)
    p.bytesOut += done
    @[intV(done)]

  pm.fn "lire", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## lire([max=4096], [délai_ms=0]) : octets disponibles ("" si rien)
    let p = L.checkPort(a, "lire")
    let mx = max(1, int(L.optInt(a, 2, "lire", 4096)))
    let tmo = max(0, int(L.optInt(a, 3, "lire", 0)))
    var buf = newString(mx)
    var got = 0
    when defined(windows):
      var t = COMMTIMEOUTS(ReadIntervalTimeout: -1, ReadTotalTimeoutMultiplier: (if tmo > 0: -1 else: 0),
                           ReadTotalTimeoutConstant: int32(tmo))
      discard SetCommTimeouts(p.h, addr t)
      var r: int32
      var ok: WINBOOL
      L.blocking:
        ok = readFile(p.h, addr buf[0], int32(mx), addr r, nil)
      if ok == 0: rtError("serie : lecture sur " & p.path & " : " & osErrorMsg(osLastError()))
      got = int(r)
    else:
      var err = ""
      proc once(p: SerialPort, buf: var string, mx: int, got: var int, err: var string, tmoMs: int) =
        var rf: TFdSet
        FD_ZERO(rf); FD_SET(p.fd, rf)
        var tv = Timeval(tv_sec: posix.Time(tmoMs div 1000), tv_usec: Suseconds((tmoMs mod 1000) * 1000))
        let r = select(p.fd + 1, addr rf, nil, nil, addr tv)
        if r > 0:
          let n = posix.read(p.fd, addr buf[0], mx)
          if n > 0: got = n
          elif n == 0: err = "port déconnecté"
          elif errno != EAGAIN and errno != EINTR: err = osErrorMsg(osLastError())
        elif r < 0 and errno != EINTR: err = osErrorMsg(osLastError())
      if tmo == 0: once(p, buf, mx, got, err, 0)
      else:
        L.blocking: once(p, buf, mx, got, err, tmo)
      if err.len > 0: rtError("serie : lecture sur " & p.path & " : " & err)
    buf.setLen(got)
    p.bytesIn += got
    @[strV(buf)]

  pm.fn "disponible", proc (L: Interp, a: seq[Value]): seq[Value] =
    let p = L.checkPort(a, "disponible")
    when defined(windows):
      var e: int32
      var st: COMSTAT
      discard ClearCommError(p.h, addr e, addr st)
      @[intV(int(st.cbInQue))]
    else:
      var n: cint = 0
      discard c_ioctl(p.fd, FIONREAD, addr n)
      @[intV(int(n))]

  proc setLine(p: SerialPort, dtr: bool, on: bool) =
    when defined(windows):
      discard EscapeCommFunction(p.h, if dtr: (if on: SETDTR else: CLRDTR) else: (if on: SETRTS else: CLRRTS))
    else:
      var bits: cint = if dtr: TIOCM_DTR else: TIOCM_RTS
      discard c_ioctl(p.fd, if on: TIOCMBIS else: TIOCMBIC, addr bits)

  pm.fn "dtr", proc (L: Interp, a: seq[Value]): seq[Value] =
    let p = L.checkPort(a, "dtr")
    setLine(p, true, optBool(a, 2, true))
    @[boolV(true)]
  pm.fn "rts", proc (L: Interp, a: seq[Value]): seq[Value] =
    let p = L.checkPort(a, "rts")
    setLine(p, false, optBool(a, 2, true))
    @[boolV(true)]

  pm.fn "vider", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## Abandonne les octets en attente (entrée et sortie).
    let p = L.checkPort(a, "vider")
    when defined(windows):
      discard PurgeComm(p.h, PURGE_RXCLEAR or PURGE_TXCLEAR)
    else:
      discard tcflush(p.fd, TCIOFLUSH)
    @[boolV(true)]

  pm.fn "ouvert", proc (L: Interp, a: seq[Value]): seq[Value] =
    let p = L.checkUser[:SerialPort](a, 1, "ouvert", "port série")
    @[boolV(p.isOpen)]

  pm.fn "chemin", proc (L: Interp, a: seq[Value]): seq[Value] =
    let p = L.checkUser[:SerialPort](a, 1, "chemin", "port série")
    @[strV(p.path)]

  pm.fn "statistiques", proc (L: Interp, a: seq[Value]): seq[Value] =
    let p = L.checkUser[:SerialPort](a, 1, "statistiques", "port série")
    let r = newLTable()
    r.set("chemin", strV(p.path))
    r.set("debit", intV(p.baud))
    r.set("octetslus", intV(p.bytesIn))
    r.set("octetsecrits", intV(p.bytesOut))
    r.set("ouvert", boolV(p.isOpen))
    @[tableV(r)]

  pm.fn "fermer", proc (L: Interp, a: seq[Value]): seq[Value] =
    let p = L.checkUser[:SerialPort](a, 1, "fermer", "port série")
    closePort(p)
    @[boolV(true)]

  discard L.userMeta("serie", pm)

  let m = newLib()
  m.fn "ports", proc (L: Interp, a: seq[Value]): seq[Value] =
    let r = newLTable()
    var k = 1
    for (c, d, id, fab) in listPorts():
      let t = newLTable()
      t.set("chemin", strV(c))
      t.set("description", strV(d))
      t.set("id", strV(id))
      t.set("fabricant", strV(fab))
      r.rawSet(k, tableV(t)); inc k
    @[tableV(r)]

  m.fn "ouvrir", proc (L: Interp, a: seq[Value]): seq[Value] =
    ## ouvrir(chemin, [débit=115200], [{bits=8, parite="n", arret=1, dtr=vrai, rts=vrai}])
    var path = L.checkStr(a, 1, "ouvrir")
    let baud = int(L.optInt(a, 2, "ouvrir", 115200))
    let o = if arg(a, 3).kind == vkTable: a[2].t else: nil
    let bits = optField(o, "bits", 8)
    let parity = optField(o, "parite", "n").toLowerAscii
    let stop = optField(o, "arret", 1)
    let dtr = optField(o, "dtr", true)
    let rts = optField(o, "rts", true)
    let p = SerialPort(path: path, baud: baud)
    when defined(windows):
      var dev = path
      if not dev.startsWith("\\\\.\\"): dev = "\\\\.\\" & dev
      let h = createFileW(newWideCString(dev), GENERIC_READ or GENERIC_WRITE, 0, nil,
                          OPEN_EXISTING, 0, 0)
      if h == INVALID_HANDLE_VALUE:
        rtError("serie : ouverture de " & path & " : " & osErrorMsg(osLastError()) &
                " (port utilisé par un autre programme ?)")
      var d: DCB
      d.DCBlength = int32(sizeof(DCB))
      discard GetCommState(h, addr d)
      d.BaudRate = int32(baud)
      d.ByteSize = uint8(bits)
      d.Parity = (if parity in ["p", "e"]: 2'u8 elif parity in ["i", "o"]: 1'u8 else: 0'u8)
      d.StopBits = (if stop == 2: 2'u8 else: 0'u8)
      # fBinary=1, fDtrControl (bits 4-5), fRtsControl (bits 12-13), pas de contrôle de flux
      var f = 1'i32
      if dtr: f = f or (1'i32 shl 4)
      if rts: f = f or (1'i32 shl 12)
      d.flags = f
      if SetCommState(h, addr d) == 0:
        discard closeHandle(h)
        rtError("serie : réglage de " & path & " (" & $baud & " bauds) : " & osErrorMsg(osLastError()))
      p.h = h
    else:
      let fd = posix.open(cstring(path), O_RDWR or O_NOCTTY or O_NONBLOCK)
      if fd < 0:
        let e = errno
        var msg = osErrorMsg(osLastError())
        if e == EACCES:
          msg &= " (sous Linux : sudo usermod -aG dialout $USER puis se reconnecter)"
        elif e == EBUSY:
          msg &= " (port utilisé par un autre programme)"
        rtError("serie : ouverture de " & path & " : " & msg)
      var t: Termios
      if tcGetAttr(fd, addr t) != 0:
        discard posix.close(fd)
        rtError("serie : " & path & " n'est pas un port série")
      # mode brut
      t.c_iflag = t.c_iflag and not Cflag(IGNBRK or BRKINT or PARMRK or ISTRIP or INLCR or IGNCR or ICRNL or IXON or IXOFF or IXANY)
      t.c_oflag = t.c_oflag and not Cflag(OPOST)
      t.c_lflag = t.c_lflag and not Cflag(ECHO or ECHONL or ICANON or ISIG or IEXTEN)
      t.c_cflag = t.c_cflag and not Cflag(CSIZE or PARENB or PARODD or CSTOPB)
      t.c_cflag = t.c_cflag or Cflag(CREAD or CLOCAL)
      t.c_cflag = t.c_cflag or (case bits
                                of 5: Cflag(CS5)
                                of 6: Cflag(CS6)
                                of 7: Cflag(CS7)
                                else: Cflag(CS8))
      if parity in ["p", "e"]: t.c_cflag = t.c_cflag or Cflag(PARENB)
      elif parity in ["i", "o"]: t.c_cflag = t.c_cflag or Cflag(PARENB or PARODD)
      if stop == 2: t.c_cflag = t.c_cflag or Cflag(CSTOPB)
      t.c_cc[VMIN] = 0.char
      t.c_cc[VTIME] = 0.char
      let sp = baudConst(baud)
      if sp == Speed(0):
        discard posix.close(fd)
        rtError("serie : débit " & $baud & " non pris en charge (300 à 230400)")
      discard cfSetIspeed(addr t, sp)
      discard cfSetOspeed(addr t, sp)
      if tcSetAttr(fd, TCSANOW, addr t) != 0:
        discard posix.close(fd)
        rtError("serie : réglage de " & path & " : " & osErrorMsg(osLastError()))
      p.fd = fd
    p.isOpen = true
    setLine(p, true, dtr)
    setLine(p, false, rts)
    L.closers.add proc () = closePort(p)
    @[L.wrap(p, "serie", pm)]
  tableV(m)

registerPackage PackageDef(name: "serie", open: openSerie,
  description: "Ports série (USB-série CH340, CP210x, FTDI, ACM, COM) : GRBL, Arduino, modems",
  docs: docs("serie", [
    "serie.ports()", "Ports présents : {chemin (\"/dev/ttyUSB0\", \"COM3\"), description (\"USB-série CH340\"...), id (\"1a86:7523\" sous Linux), fabricant}.",
    "serie.ouvrir(chemin, [débit=115200], [{bits=8, parité=\"n\" (n, p, i), arrêt=1, dtr=vrai, rts=vrai}])", "Ouvre le port en mode brut, sans contrôle de flux. Erreur explicite si le port est occupé ou l'accès refusé (groupe dialout sous Linux).",
    "s:écrire(texte)", "Envoie des octets ; renvoie le nombre envoyé.",
    "s:lire([max=4096], [délai_ms=0])", "Octets reçus (\"\" si rien). Délai 0 : ne bloque pas (à appeler depuis une minuterie) ; sinon attend au plus délai_ms en libérant l'interpréteur.",
    "s:disponible()", "Nombre d'octets en attente de lecture.",
    "s:dtr([actif=vrai])", "Positionne la ligne DTR (une impulsion réinitialise une carte Arduino).",
    "s:rts([actif=vrai])", "Positionne la ligne RTS.",
    "s:vider()", "Abandonne les octets en attente (entrée et sortie).",
    "s:ouvert()", "Vrai tant que le port est ouvert.",
    "s:chemin()", "Chemin du port.",
    "s:statistiques()", "{chemin, débit, octetslus, octetsécrits, ouvert}.",
    "s:fermer()", "Ferme le port (fait aussi à la fin du programme)."]))
