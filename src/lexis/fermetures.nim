# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   wdlexis+ - compilation de l'arbre syntaxique en fermetures (« closure compilation »)
#
# Inclus par interp.nim (accès à ses procédures internes). Au premier appel d'une
# procédure, son corps est traduit une fois pour toutes en fermetures Nim : une par
# instruction et par expression, chacune dédiée à son cas (opérateur, variable locale,
# appel par nom, constante...). L'exécution n'a plus à réexaminer le genre de chaque
# nœud ni à parcourir l'arbre.
#
# Types déclarés : une expression « pure » (constantes, variables locales, opérations
# arithmétiques et comparaisons entre elles, sans appel ni accès à une table) dont les
# feuilles sont déclarées entier (ou décimal) est compilée en fermetures qui calculent
# directement sur int64 (ou float64), sans construire de Value intermédiaire. Chaque
# lecture de variable vérifie qu'elle contient bien un entier (ou un décimal) : nul
# avant la première affectation, ou 3.0 rangé dans un entier, font reprendre le calcul
# par les fermetures génériques. L'expression étant pure, ce second calcul donne
# exactement le résultat (ou l'erreur) de l'interprétation par l'arbre.
#
# Le débogueur, le profileur, l'arrêt demandé et les numéros de ligne fonctionnent
# comme avec l'arbre : chaque instruction compilée commence par le même prologue.
# Variable d'environnement LEXIS_ARBRE=1 : interprétation par l'arbre (comparaison).

type
  CVal = proc (L: Interp, fr: Frame): Value {.closure.}
  CBool = proc (L: Interp, fr: Frame): bool {.closure.}
  CInt = proc (L: Interp, fr: Frame, ok: var bool): int64 {.closure.}
  CFlt = proc (L: Interp, fr: Frame, ok: var bool): float64 {.closure.}
  CMulti = proc (L: Interp, fr: Frame): seq[Value] {.closure.}
  CStmt = proc (L: Interp, fr: Frame): ExecResult {.closure.}

  CompiledBody* = ref object of RootObj
    run: CStmt

  Statique = enum stAutre, stEntier, stDecimal   # type sûr d'une expression pure

var compileLock: Lock
initLock(compileLock)

var compteursEntiers: HashSet[int]
  # Cases des compteurs de « pour » à début et pas entiers de la procédure en cours de
  # compilation (sous compileLock) : lus en entier comme les variables déclarées entier.

proc compileExpr(L: Interp, p: Proto, e: Expr): CVal
proc compileBlock(L: Interp, p: Proto, body: seq[Stmt]): CStmt

#
# Types statiques des expressions pures
#

proc slotType(p: Proto, slot: int): TypeSpec =
  if slot < p.slotTypes.len: return p.slotTypes[slot]
  if slot < p.nparams and slot < p.paramTypes.len: return p.paramTypes[slot]
  TypeSpec(kind: tyAny, nullable: true)

proc pure(e: Expr): bool =
  ## Expression sans effet de bord ni appel : on peut la recalculer sans risque.
  if e.isNil: return false
  case e.kind
  of ekNil, ekTrue, ekFalse, ekInt, ekNum, ekStr, ekLocal: true
  of ekParen, ekNeg, ekNot: pure(e.e)
  of ekBin: e.op != opIn and pure(e.lhs) and pure(e.rhs)
  of ekAnd, ekOr: pure(e.a) and pure(e.b)
  else: false

proc statique(p: Proto, e: Expr): Statique =
  ## Type numérique garanti (aux contrôles de lecture près) d'une expression pure.
  case e.kind
  of ekInt: stEntier
  of ekNum: stDecimal
  of ekLocal:
    case slotType(p, e.slot).kind
    of tyInt: stEntier
    of tyDecimal: stDecimal
    of tyAny: (if e.slot in compteursEntiers: stEntier else: stAutre)
    else: stAutre
  of ekParen: statique(p, e.e)
  of ekNeg: statique(p, e.e)
  of ekBin:
    let a = statique(p, e.lhs)
    let b = statique(p, e.rhs)
    if a == stAutre or b == stAutre: return stAutre
    case e.op
    of opAdd, opSub, opMul, opMod:
      if a == stEntier and b == stEntier: stEntier else: stDecimal
    of opDiv:
      # entier / entier : entier si la division tombe juste, décimal sinon
      if a == stEntier and b == stEntier: stAutre else: stDecimal
    of opPow: stDecimal
    else: stAutre
  else: stAutre

proc numerique(p: Proto, e: Expr): bool = pure(e) and statique(p, e) != stAutre

#
# Fermetures sur int64 et float64 (ok passe à faux : reprise générique)
#

proc compileInt(L: Interp, p: Proto, e: Expr): CInt =
  case e.kind
  of ekInt:
    let k = e.ival
    result = proc (L: Interp, fr: Frame, ok: var bool): int64 = k
  of ekLocal:
    let slot = e.slot
    result = proc (L: Interp, fr: Frame, ok: var bool): int64 =
      let c = fr.slots[slot]
      if c.isNil or c.v.kind != vkInt:
        ok = false
        return 0
      c.v.i
  of ekParen:
    result = compileInt(L, p, e.e)
  of ekNeg:
    let a = compileInt(L, p, e.e)
    result = proc (L: Interp, fr: Frame, ok: var bool): int64 =
      let x = a(L, fr, ok)
      if not ok: return 0
      wrapSub(0, x)
  of ekBin:
    let a = compileInt(L, p, e.lhs)
    let b = compileInt(L, p, e.rhs)
    case e.op
    of opAdd:
      result = proc (L: Interp, fr: Frame, ok: var bool): int64 =
        let x = a(L, fr, ok)
        if not ok: return 0
        let y = b(L, fr, ok)
        if not ok: return 0
        wrapAdd(x, y)
    of opSub:
      result = proc (L: Interp, fr: Frame, ok: var bool): int64 =
        let x = a(L, fr, ok)
        if not ok: return 0
        let y = b(L, fr, ok)
        if not ok: return 0
        wrapSub(x, y)
    of opMul:
      result = proc (L: Interp, fr: Frame, ok: var bool): int64 =
        let x = a(L, fr, ok)
        if not ok: return 0
        let y = b(L, fr, ok)
        if not ok: return 0
        wrapMul(x, y)
    of opMod:
      result = proc (L: Interp, fr: Frame, ok: var bool): int64 =
        let x = a(L, fr, ok)
        if not ok: return 0
        let y = b(L, fr, ok)
        if not ok: return 0
        if y == 0: rtError("modulo par zéro")
        var r = x mod y
        if r != 0 and ((r < 0) != (y < 0)): r += y
        r
    else:
      raiseAssert "compileInt : opérateur " & $e.op
  else:
    raiseAssert "compileInt : " & $e.kind

proc compileFlt(L: Interp, p: Proto, e: Expr): CFlt =
  if statique(p, e) == stEntier:
    # sous-expression entière : calculée en entier (débordement, division) puis convertie
    let ci = compileInt(L, p, e)
    return proc (L: Interp, fr: Frame, ok: var bool): float64 =
      let x = ci(L, fr, ok)
      if not ok: return 0
      float64(x)
  case e.kind
  of ekNum:
    let k = e.nval
    result = proc (L: Interp, fr: Frame, ok: var bool): float64 = k
  of ekLocal:
    let slot = e.slot
    result = proc (L: Interp, fr: Frame, ok: var bool): float64 =
      let c = fr.slots[slot]
      if c.isNil or c.v.kind != vkNum:
        ok = false
        return 0
      c.v.n
  of ekParen:
    result = compileFlt(L, p, e.e)
  of ekNeg:
    let a = compileFlt(L, p, e.e)
    result = proc (L: Interp, fr: Frame, ok: var bool): float64 =
      let x = a(L, fr, ok)
      if not ok: return 0
      -x
  of ekBin:
    let a = compileFlt(L, p, e.lhs)
    let b = compileFlt(L, p, e.rhs)
    case e.op
    of opAdd:
      result = proc (L: Interp, fr: Frame, ok: var bool): float64 =
        let x = a(L, fr, ok)
        if not ok: return 0
        let y = b(L, fr, ok)
        if not ok: return 0
        x + y
    of opSub:
      result = proc (L: Interp, fr: Frame, ok: var bool): float64 =
        let x = a(L, fr, ok)
        if not ok: return 0
        let y = b(L, fr, ok)
        if not ok: return 0
        x - y
    of opMul:
      result = proc (L: Interp, fr: Frame, ok: var bool): float64 =
        let x = a(L, fr, ok)
        if not ok: return 0
        let y = b(L, fr, ok)
        if not ok: return 0
        x * y
    of opDiv:
      result = proc (L: Interp, fr: Frame, ok: var bool): float64 =
        let x = a(L, fr, ok)
        if not ok: return 0
        let y = b(L, fr, ok)
        if not ok: return 0
        if y == 0: rtError("division par zéro")
        x / y
    of opMod:
      result = proc (L: Interp, fr: Frame, ok: var bool): float64 =
        let x = a(L, fr, ok)
        if not ok: return 0
        let y = b(L, fr, ok)
        if not ok: return 0
        if y == 0: rtError("modulo par zéro")
        x - floor(x / y) * y
    of opPow:
      result = proc (L: Interp, fr: Frame, ok: var bool): float64 =
        let x = a(L, fr, ok)
        if not ok: return 0
        let y = b(L, fr, ok)
        if not ok: return 0
        pow(x, y)
    else:
      raiseAssert "compileFlt : opérateur " & $e.op
  else:
    raiseAssert "compileFlt : " & $e.kind

#
# Expressions (fermetures génériques dédiées)
#

proc compileArgs(L: Interp, p: Proto, exprs: seq[Expr]): seq[CVal] =
  for x in exprs: result.add compileExpr(L, p, x)

template evalAll(cs: seq[CVal], L: Interp, fr: Frame): seq[Value] =
  var vs = newSeq[Value](cs.len)
  for i in 0 ..< cs.len: vs[i] = cs[i](L, fr)
  vs

proc compileCall(L: Interp, p: Proto, e: Expr): CMulti =
  if e.kind == ekMethod:
    let co = compileExpr(L, p, e.mobj)
    let mname = e.mname
    let key = strV(mname)
    let cargs = compileArgs(L, p, e.margs)
    return proc (L: Interp, fr: Frame): seq[Value] =
      let o = co(L, fr)
      let m = L.index(o, key)
      if m.kind == vkNil: rtError("méthode inconnue : " & mname.toLowerAscii)
      var args = newSeq[Value](cargs.len + 1)
      args[0] = o
      for i in 0 ..< cargs.len: args[i + 1] = cargs[i](L, fr)
      L.call(m, args)
  let f = e.fn
  let cargs = compileArgs(L, p, e.args)
  case f.kind
  of ekName:
    let name = f.gname
    result = proc (L: Interp, fr: Frame): seq[Value] =
      if not fr.proto.ns.isNil:
        let q = fr.proto.ns.getOrDefault(name, nilV)
        if q.kind != vkNil: return L.call(q, evalAll(cargs, L, fr))
      L.callName(name, evalAll(cargs, L, fr))
  of ekLocal:
    let slot = f.slot
    let name = cle(f.vname)
    result = proc (L: Interp, fr: Frame): seq[Value] =
      let c = fr.slots[slot]
      let v = if c.isNil: nilV else: c.v
      if L.callable(v): return L.call(v, evalAll(cargs, L, fr))
      if not fr.proto.ns.isNil:
        let q = fr.proto.ns.getOrDefault(name, nilV)
        if q.kind != vkNil: return L.call(q, evalAll(cargs, L, fr))
      L.callName(name, evalAll(cargs, L, fr))
  else:
    let cf = compileExpr(L, p, f)
    result = proc (L: Interp, fr: Frame): seq[Value] =
      let fv = cf(L, fr)
      L.call(fv, evalAll(cargs, L, fr))

proc compileCallValue(L: Interp, p: Proto, e: Expr): CVal =
  ## Appel dans une expression : seule la première valeur sert (pas de liste de résultats).
  if e.kind == ekMethod:
    let co = compileExpr(L, p, e.mobj)
    let mname = e.mname
    let key = strV(mname)
    let cargs = compileArgs(L, p, e.margs)
    return proc (L: Interp, fr: Frame): Value =
      let o = co(L, fr)
      let m = L.index(o, key)
      if m.kind == vkNil: rtError("méthode inconnue : " & mname.toLowerAscii)
      var args = newSeq[Value](cargs.len + 1)
      args[0] = o
      for i in 0 ..< cargs.len: args[i + 1] = cargs[i](L, fr)
      L.callValue(m, args)
  let f = e.fn
  let cargs = compileArgs(L, p, e.args)
  case f.kind
  of ekName:
    let name = f.gname
    result = proc (L: Interp, fr: Frame): Value =
      if not fr.proto.ns.isNil:
        let q = fr.proto.ns.getOrDefault(name, nilV)
        if q.kind != vkNil: return L.callValue(q, evalAll(cargs, L, fr))
      L.callNameValue(name, evalAll(cargs, L, fr))
  of ekLocal:
    let slot = f.slot
    let name = cle(f.vname)
    result = proc (L: Interp, fr: Frame): Value =
      let c = fr.slots[slot]
      let v = if c.isNil: nilV else: c.v
      if L.callable(v): return L.callValue(v, evalAll(cargs, L, fr))
      if not fr.proto.ns.isNil:
        let q = fr.proto.ns.getOrDefault(name, nilV)
        if q.kind != vkNil: return L.callValue(q, evalAll(cargs, L, fr))
      L.callNameValue(name, evalAll(cargs, L, fr))
  else:
    let cf = compileExpr(L, p, f)
    result = proc (L: Interp, fr: Frame): Value =
      let fv = cf(L, fr)
      L.callValue(fv, evalAll(cargs, L, fr))

template binClo(ca, cb: CVal, body: untyped): CVal {.dirty.} =
  proc (L: Interp, fr: Frame): Value =
    let a = ca(L, fr)
    let b = cb(L, fr)
    body

proc compileBinGeneric(L: Interp, p: Proto, e: Expr): CVal =
  let ca = compileExpr(L, p, e.lhs)
  let cb = compileExpr(L, p, e.rhs)
  let op = e.op
  case op
  of opAdd:
    binClo(ca, cb):
      if a.kind == vkInt and b.kind == vkInt: intV(wrapAdd(a.i, b.i))
      elif a.kind == vkNum and b.kind == vkNum: numV(a.n + b.n)
      else: L.arith(opAdd, a, b)
  of opSub:
    binClo(ca, cb):
      if a.kind == vkInt and b.kind == vkInt: intV(wrapSub(a.i, b.i))
      elif a.kind == vkNum and b.kind == vkNum: numV(a.n - b.n)
      else: L.arith(opSub, a, b)
  of opMul:
    binClo(ca, cb):
      if a.kind == vkInt and b.kind == vkInt: intV(wrapMul(a.i, b.i))
      elif a.kind == vkNum and b.kind == vkNum: numV(a.n * b.n)
      else: L.arith(opMul, a, b)
  of opDiv, opMod, opPow, opConcat:
    binClo(ca, cb): L.arith(op, a, b)
  of opEq:
    binClo(ca, cb):
      if a.kind == vkInt and b.kind == vkInt: boolV(a.i == b.i)
      else: boolV(L.equals(a, b))
  of opNe:
    binClo(ca, cb):
      if a.kind == vkInt and b.kind == vkInt: boolV(a.i != b.i)
      else: boolV(not L.equals(a, b))
  of opLt:
    binClo(ca, cb):
      if a.kind == vkInt and b.kind == vkInt: boolV(a.i < b.i)
      else: boolV(L.lessThan(a, b, false, "<"))
  of opLe:
    binClo(ca, cb):
      if a.kind == vkInt and b.kind == vkInt: boolV(a.i <= b.i)
      else: boolV(L.lessThan(a, b, true, "<="))
  of opGt:
    binClo(ca, cb):
      if a.kind == vkInt and b.kind == vkInt: boolV(a.i > b.i)
      else: boolV(L.lessThan(b, a, false, ">"))
  of opGe:
    binClo(ca, cb):
      if a.kind == vkInt and b.kind == vkInt: boolV(a.i >= b.i)
      else: boolV(L.lessThan(b, a, true, ">="))
  of opIn:
    binClo(ca, cb): boolV(L.tostr(b).contains(L.tostr(a)))

proc compileNumeric(L: Interp, p: Proto, e: Expr): CVal =
  ## Expression pure à feuilles typées : calcul sur int64 / float64, reprise générique
  ## si une variable ne contient pas (encore) un nombre du type déclaré.
  let generic = if e.kind == ekBin: compileBinGeneric(L, p, e) else: nil
  let gen = if generic.isNil: (proc (L: Interp, fr: Frame): Value = L.eval(fr, e)) else: generic
  if statique(p, e) == stEntier:
    let ci = compileInt(L, p, e)
    result = proc (L: Interp, fr: Frame): Value =
      var ok = true
      let r = ci(L, fr, ok)
      if ok: intV(r) else: gen(L, fr)
  else:
    let cf = compileFlt(L, p, e)
    result = proc (L: Interp, fr: Frame): Value =
      var ok = true
      let r = cf(L, fr, ok)
      if ok: numV(r) else: gen(L, fr)

proc compileCompare(L: Interp, p: Proto, e: Expr): CBool =
  ## Comparaison de deux expressions numériques typées : sans Value intermédiaire.
  let op = e.op
  let gen = compileBinGeneric(L, p, e)
  let sa = statique(p, e.lhs)
  let sb = statique(p, e.rhs)
  if sa == stEntier and sb == stEntier:
    let a = compileInt(L, p, e.lhs)
    let b = compileInt(L, p, e.rhs)
    result = proc (L: Interp, fr: Frame): bool =
      var ok = true
      let x = a(L, fr, ok)
      if ok:
        let y = b(L, fr, ok)
        if ok:
          return (case op
                  of opEq: x == y
                  of opNe: x != y
                  of opLt: x < y
                  of opLe: x <= y
                  of opGt: x > y
                  else: x >= y)
      truthy(gen(L, fr))
  else:
    let a = compileFlt(L, p, e.lhs)
    let b = compileFlt(L, p, e.rhs)
    result = proc (L: Interp, fr: Frame): bool =
      var ok = true
      let x = a(L, fr, ok)
      if ok:
        let y = b(L, fr, ok)
        if ok:
          return (case op
                  of opEq: x == y
                  of opNe: x != y
                  of opLt: x < y
                  of opLe: x <= y
                  of opGt: x > y
                  else: x >= y)
      truthy(gen(L, fr))

proc estComparaisonNumerique(p: Proto, e: Expr): bool =
  e.kind == ekBin and e.op in {opEq, opNe, opLt, opLe, opGt, opGe} and
    numerique(p, e.lhs) and numerique(p, e.rhs)

proc compileCond(L: Interp, p: Proto, e: Expr): CBool =
  ## Condition (si, tantque, sisinon, et / ou / non) : logique sans Value si possible.
  if estComparaisonNumerique(p, e): return compileCompare(L, p, e)
  case e.kind
  of ekTrue: return proc (L: Interp, fr: Frame): bool = true
  of ekFalse, ekNil: return proc (L: Interp, fr: Frame): bool = false
  of ekParen: return compileCond(L, p, e.e)
  of ekNot:
    let c = compileCond(L, p, e.e)
    return proc (L: Interp, fr: Frame): bool = not c(L, fr)
  of ekAnd:
    let a = compileCond(L, p, e.a)
    let b = compileCond(L, p, e.b)
    return proc (L: Interp, fr: Frame): bool = a(L, fr) and b(L, fr)
  of ekOr:
    let a = compileCond(L, p, e.a)
    let b = compileCond(L, p, e.b)
    return proc (L: Interp, fr: Frame): bool = a(L, fr) or b(L, fr)
  of ekBin:
    let ca = compileExpr(L, p, e.lhs)
    let cb = compileExpr(L, p, e.rhs)
    case e.op
    of opEq:
      return proc (L: Interp, fr: Frame): bool =
        let a = ca(L, fr)
        let b = cb(L, fr)
        if a.kind == vkInt and b.kind == vkInt: a.i == b.i else: L.equals(a, b)
    of opNe:
      return proc (L: Interp, fr: Frame): bool =
        let a = ca(L, fr)
        let b = cb(L, fr)
        if a.kind == vkInt and b.kind == vkInt: a.i != b.i else: not L.equals(a, b)
    of opLt:
      return proc (L: Interp, fr: Frame): bool =
        let a = ca(L, fr)
        let b = cb(L, fr)
        if a.kind == vkInt and b.kind == vkInt: a.i < b.i else: L.lessThan(a, b, false, "<")
    of opLe:
      return proc (L: Interp, fr: Frame): bool =
        let a = ca(L, fr)
        let b = cb(L, fr)
        if a.kind == vkInt and b.kind == vkInt: a.i <= b.i else: L.lessThan(a, b, true, "<=")
    of opGt:
      return proc (L: Interp, fr: Frame): bool =
        let a = ca(L, fr)
        let b = cb(L, fr)
        if a.kind == vkInt and b.kind == vkInt: a.i > b.i else: L.lessThan(b, a, false, ">")
    of opGe:
      return proc (L: Interp, fr: Frame): bool =
        let a = ca(L, fr)
        let b = cb(L, fr)
        if a.kind == vkInt and b.kind == vkInt: a.i >= b.i else: L.lessThan(b, a, true, ">=")
    else: discard
  else: discard
  let c = compileExpr(L, p, e)
  proc (L: Interp, fr: Frame): bool = truthy(c(L, fr))

proc compileExpr(L: Interp, p: Proto, e: Expr): CVal =
  if e.isNil: return proc (L: Interp, fr: Frame): Value = nilV
  if e.kind in {ekBin, ekNeg} and numerique(p, e):
    return compileNumeric(L, p, e)
  case e.kind
  of ekNil: result = proc (L: Interp, fr: Frame): Value = nilV
  of ekTrue: result = proc (L: Interp, fr: Frame): Value = boolV(true)
  of ekFalse: result = proc (L: Interp, fr: Frame): Value = boolV(false)
  of ekInt:
    let k = e.ival
    result = proc (L: Interp, fr: Frame): Value = intV(k)
  of ekNum:
    let k = e.nval
    result = proc (L: Interp, fr: Frame): Value = numV(k)
  of ekStr:
    let k = e.sval
    result = proc (L: Interp, fr: Frame): Value = strV(k)
  of ekLocal:
    let slot = e.slot
    result = proc (L: Interp, fr: Frame): Value =
      let c = fr.slots[slot]
      if c.isNil: nilV else: c.v
  of ekName:
    let name = e.gname
    result = proc (L: Interp, fr: Frame): Value =
      if not fr.proto.ns.isNil and fr.proto.ns.hasKey(name): fr.proto.ns[name]
      else: L.lookupName(name)
  of ekProcRef:
    let name = e.gname
    result = proc (L: Interp, fr: Frame): Value =
      if not fr.proto.ns.isNil and fr.proto.ns.hasKey(name): fr.proto.ns[name]
      else: L.procRef(name)
  of ekField:
    let alias = e.alias
    let field = e.field
    result = proc (L: Interp, fr: Frame): Value = L.aliasField(alias, field)
  of ekIndex:
    let co = compileExpr(L, p, e.obj)
    let ck = compileExpr(L, p, e.key)
    result = proc (L: Interp, fr: Frame): Value =
      let o = co(L, fr)
      let k = ck(L, fr)
      if o.kind == vkTable and o.t.meta.isNil: o.t.rawGet(k)    # cas courant : table simple
      else: L.index(o, k)
  of ekCall, ekMethod:
    result = compileCallValue(L, p, e)
  of ekParen:
    result = compileExpr(L, p, e.e)
  of ekAnd:
    let ca = compileExpr(L, p, e.a)
    let cb = compileExpr(L, p, e.b)
    result = proc (L: Interp, fr: Frame): Value =
      let a = ca(L, fr)
      if not truthy(a): a else: cb(L, fr)
  of ekOr:
    let ca = compileExpr(L, p, e.a)
    let cb = compileExpr(L, p, e.b)
    result = proc (L: Interp, fr: Frame): Value =
      let a = ca(L, fr)
      if truthy(a): a else: cb(L, fr)
  of ekIif:
    let cc = compileCond(L, p, e.cnd)
    let cy = compileExpr(L, p, e.yes)
    let cn = compileExpr(L, p, e.no)
    result = proc (L: Interp, fr: Frame): Value =
      if cc(L, fr): cy(L, fr) else: cn(L, fr)
  of ekNot:
    let c = compileCond(L, p, e.e)
    result = proc (L: Interp, fr: Frame): Value = boolV(not c(L, fr))
  of ekNeg:
    let c = compileExpr(L, p, e.e)
    result = proc (L: Interp, fr: Frame): Value =
      let v = c(L, fr)
      if v.kind == vkInt: intV(wrapSub(0, v.i)) else: L.negate(v)
  of ekLen:
    let c = compileExpr(L, p, e.e)
    result = proc (L: Interp, fr: Frame): Value =
      let v = c(L, fr)
      if v.kind == vkTable and v.t.meta.isNil: intV(v.t.rawLen) else: L.length(v)
  of ekBin:
    result = compileBinGeneric(L, p, e)
  of ekTable:
    var keyed: seq[bool]
    var ckeys, cvals: seq[CVal]
    for it in e.items:
      keyed.add it.keyed
      ckeys.add (if it.keyed: compileExpr(L, p, it.key) else: nil)
      cvals.add compileExpr(L, p, it.val)
    result = proc (L: Interp, fr: Frame): Value =
      let t = newLTable()
      var n = 1
      for i in 0 ..< cvals.len:
        if keyed[i]:
          let k = ckeys[i](L, fr)
          if k.kind == vkNil: rtError("clef de table nulle")
          try: t.rawSet(k, cvals[i](L, fr))
          except ValueError as ex: rtError(ex.msg)
        else:
          let v = cvals[i](L, fr)
          if v.kind != vkNil: t.rawSet(intV(n), v)
          inc n
      tableV(t)

#
# Affectations
#

proc compileStore(L: Interp, p: Proto, target: Expr): proc (L: Interp, fr: Frame, v: Value) {.closure.} =
  ## Écriture d'une valeur déjà calculée dans la cible (mêmes contrôles que assign).
  case target.kind
  of ekLocal:
    let slot = target.slot
    let ty = slotType(p, slot)
    if ty.kind == tyAny:
      result = proc (L: Interp, fr: Frame, v: Value) =
        if fr.slots[slot].isNil: fr.slots[slot] = Cell(v: v) else: fr.slots[slot].v = v
    else:
      let nom = (if slot < p.slotNames.len: p.slotNames[slot] else: target.vname)
      result = proc (L: Interp, fr: Frame, v: Value) =
        if not typeMatches(v, ty): typeError("« " & nom & " »", ty, v)
        if fr.slots[slot].isNil: fr.slots[slot] = Cell(v: v) else: fr.slots[slot].v = v
  of ekIndex:
    let co = compileExpr(L, p, target.obj)
    let ck = compileExpr(L, p, target.key)
    result = proc (L: Interp, fr: Frame, v: Value) =
      L.setIndex(co(L, fr), ck(L, fr), v)
  else:
    result = proc (L: Interp, fr: Frame, v: Value) = L.assign(fr, target, v)

#
# Instructions
#

template prologue(L: Interp, fr: Frame, s: Stmt) =
  fr.line = s.line
  if not L.dbg.isNil and L.dbg.active: L.debugLine(fr, s)
  if not L.profLine.isNil: L.profLine(L, fr, s.line)
  if L.stopRequested(): raise newException(LexisStop, "exécution arrêtée")

template stmtClo(body: untyped): CStmt {.dirty.} =
  proc (L: Interp, fr: Frame): ExecResult =
    prologue(L, fr, s)
    body
    erNormal

proc compileLocalAssign(L: Interp, p: Proto, s: Stmt, target, value: Expr): CStmt =
  ## « x = e » vers une variable locale typée entier / décimal avec e numérique : écrit
  ## le résultat sans contrôle de type (il est garanti) ni Value intermédiaire.
  let slot = target.slot
  let ty = slotType(p, slot)
  let st = statique(p, value)
  let store = compileStore(L, p, target)
  let cv = compileExpr(L, p, value)
  if pure(value) and ((ty.kind == tyInt and st == stEntier) or (ty.kind == tyDecimal and st != stAutre)):
    if st == stEntier:
      let ci = compileInt(L, p, value)
      return stmtClo:
        var ok = true
        let r = ci(L, fr, ok)
        if ok:
          let c = fr.slots[slot]
          if c.isNil: fr.slots[slot] = Cell(v: intV(r)) else: c.v = intV(r)
        else: store(L, fr, cv(L, fr))
    else:
      let cf = compileFlt(L, p, value)
      return stmtClo:
        var ok = true
        let r = cf(L, fr, ok)
        if ok:
          let c = fr.slots[slot]
          if c.isNil: fr.slots[slot] = Cell(v: numV(r)) else: c.v = numV(r)
        else: store(L, fr, cv(L, fr))
  stmtClo:
    store(L, fr, cv(L, fr))

proc compileStmt(L: Interp, p: Proto, s: Stmt): CStmt =
  case s.kind
  of skLocal:
    let slot = s.slots[0]
    let cv = if s.e.len > 0: compileExpr(L, p, s.e[0]) else: nil
    let check = s.typed and s.e.len > 0 and s.ty.kind != tyAny
    let ty = s.ty
    let nom = (if slot < p.slotNames.len: p.slotNames[slot] else: "")
    result = stmtClo:
      let v = if cv.isNil: nilV else: cv(L, fr)
      if check and not typeMatches(v, ty): typeError("« " & nom & " »", ty, v)
      fr.slots[slot] = Cell(v: v)
  of skAssign:
    let target = s.e[0]
    if target.kind == ekLocal:
      return compileLocalAssign(L, p, s, target, s.e[1])
    let cv = compileExpr(L, p, s.e[1])
    let store = compileStore(L, p, target)
    result = stmtClo:
      let v = cv(L, fr)
      store(L, fr, v)
  of skStore:
    let cv = compileExpr(L, p, s.e[0])
    var stores: seq[proc (L: Interp, fr: Frame, v: Value) {.closure.}]
    for i in 1 ..< s.e.len: stores.add compileStore(L, p, s.e[i])
    result = stmtClo:
      let v = cv(L, fr)
      for st in stores: st(L, fr, v)
  of skCompound:
    let t = s.e[0]
    let op = s.op
    let cr = compileExpr(L, p, s.e[1])
    if t.kind == ekIndex:
      let co = compileExpr(L, p, t.obj)
      let ck = compileExpr(L, p, t.key)
      result = stmtClo:
        let o = co(L, fr)
        let k = ck(L, fr)
        let old = L.index(o, k)
        let rhs = cr(L, fr)
        L.setIndex(o, k, L.arith(op, old, rhs))
    elif t.kind == ekLocal:
      let slot = t.slot
      let store = compileStore(L, p, t)
      result = stmtClo:
        let c = fr.slots[slot]
        let old = if c.isNil: nilV else: c.v
        let rhs = cr(L, fr)
        if old.kind == vkInt and rhs.kind == vkInt and op in {opAdd, opSub}:
          # i += 1 : entier sur entier, toujours du type de la variable
          let r = if op == opAdd: wrapAdd(old.i, rhs.i) else: wrapSub(old.i, rhs.i)
          if c.isNil: fr.slots[slot] = Cell(v: intV(r)) else: c.v = intV(r)
        else:
          store(L, fr, L.arith(op, old, rhs))
    else:
      let cold = compileExpr(L, p, t)
      let store = compileStore(L, p, t)
      result = stmtClo:
        let old = cold(L, fr)
        let rhs = cr(L, fr)
        store(L, fr, L.arith(op, old, rhs))
  of skCall:
    let cc = compileCall(L, p, s.e[0])
    result = stmtClo:
      discard cc(L, fr)
  of skPrint:
    let cs = compileArgs(L, p, s.e)
    let nl = s.flag
    result = stmtClo:
      var parts = newSeq[string](cs.len)
      for i in 0 ..< cs.len: parts[i] = L.tostr(cs[i](L, fr))
      L.output(parts.join(" ") & (if nl: "\n" else: ""))
  of skIf:
    var conds: seq[CBool]
    var blocks: seq[CStmt]
    for c in s.e: conds.add compileCond(L, p, c)
    for b in s.blocks: blocks.add compileBlock(L, p, b)
    let hasElse = s.blocks.len > s.e.len
    result = proc (L: Interp, fr: Frame): ExecResult =
      prologue(L, fr, s)
      for i in 0 ..< conds.len:
        if conds[i](L, fr): return blocks[i](L, fr)
      if hasElse: return blocks[^1](L, fr)
      erNormal
  of skWhile:
    let cond = compileCond(L, p, s.e[0])
    let body = compileBlock(L, p, s.body)
    let line = s.line
    result = proc (L: Interp, fr: Frame): ExecResult =
      prologue(L, fr, s)
      while cond(L, fr):
        case body(L, fr)
        of erBreak: break
        of erReturn: return erReturn
        else: discard
        fr.line = line
      erNormal
  of skNumFor:
    let ca = compileExpr(L, p, s.e[0])
    let cb = compileExpr(L, p, s.e[1])
    let cst = if s.e.len > 2: compileExpr(L, p, s.e[2]) else: nil
    let slot = s.slots[0]
    let body = compileBlock(L, p, s.body)
    let line = s.line
    result = proc (L: Interp, fr: Frame): ExecResult =
      prologue(L, fr, s)
      let a = numArg(ca(L, fr), "pour")
      let b = numArg(cb(L, fr), "pour")
      let st = if cst.isNil: intV(1) else: numArg(cst(L, fr), "pour")
      if a.kind == vkInt and st.kind == vkInt:
        if st.i == 0: rtError("pas nul dans « pour »")
        let lim = if b.kind == vkInt: float64(b.i) else: b.n
        let pas = st.i
        fr.setLocal(slot, a)
        while true:
          # compteur entier : lu tel quel ; modifié par le corps en autre chose : conversion
          let c = fr.slots[slot]
          var x: float64
          if not c.isNil and c.v.kind == vkInt: x = float64(c.v.i)
          else:
            var ok: bool
            let cur = toNumber(fr.getLocal(slot), ok)
            if not ok: rtError("la variable de « pour » doit rester un nombre")
            x = if cur.kind == vkInt: float64(cur.i) else: cur.n
          if (pas > 0 and x > lim) or (pas < 0 and x < lim): break
          case body(L, fr)
          of erBreak: break
          of erReturn: return erReturn
          else: discard
          let c2 = fr.slots[slot]
          if not c2.isNil and c2.v.kind == vkInt:
            c2.v = intV(wrapAdd(c2.v.i, pas))
          else:
            var ok: bool
            let now = toNumber(fr.getLocal(slot), ok)
            if not ok: rtError("la variable de « pour » doit rester un nombre")
            fr.setLocal(slot, (if now.kind == vkInt: intV(wrapAdd(now.i, pas)) else: numV(now.n + float64(pas))))
          fr.line = line
      else:
        let x0 = if a.kind == vkInt: float64(a.i) else: a.n
        let x1 = if b.kind == vkInt: float64(b.i) else: b.n
        let dx = if st.kind == vkInt: float64(st.i) else: st.n
        if dx == 0: rtError("pas nul dans « pour »")
        fr.setLocal(slot, numV(x0))
        while true:
          var ok: bool
          let cur = toNumber(fr.getLocal(slot), ok)
          if not ok: rtError("la variable de « pour » doit rester un nombre")
          let x = if cur.kind == vkInt: float64(cur.i) else: cur.n
          if (dx > 0 and x > x1) or (dx < 0 and x < x1): break
          case body(L, fr)
          of erBreak: break
          of erReturn: return erReturn
          else: discard
          let now = toNumber(fr.getLocal(slot), ok)
          let nx = if now.kind == vkInt: float64(now.i) else: now.n
          fr.setLocal(slot, numV(nx + dx))
          fr.line = line
      erNormal
  of skForEach:
    let cv = compileExpr(L, p, s.e[0])
    let body = compileBlock(L, p, s.body)
    let slots = s.slots
    let line = s.line
    result = proc (L: Interp, fr: Frame): ExecResult =
      prologue(L, fr, s)
      let v = cv(L, fr)
      case v.kind
      of vkNil: discard
      of vkTable:
        for (k, x) in v.t.snapshotPairs:
          if slots.len == 1: fr.setLocal(slots[0], x)
          else:
            fr.setLocal(slots[0], k)
            fr.setLocal(slots[1], x)
          case body(L, fr)
          of erBreak: break
          of erReturn: return erReturn
          else: discard
          fr.line = line
      of vkFunc, vkUser:
        while true:
          let r = L.call(v, @[])
          if first(r).kind == vkNil: break
          if slots.len == 1: fr.setLocal(slots[0], r[0])
          else:
            fr.setLocal(slots[0], r[0])
            fr.setLocal(slots[1], (if r.len > 1: r[1] else: nilV))
          case body(L, fr)
          of erBreak: break
          of erReturn: return erReturn
          else: discard
          fr.line = line
      else: rtError("« pour chaque » : table attendue, " & typeName(v) & " reçu")
      erNormal
  of skBreak:
    result = proc (L: Interp, fr: Frame): ExecResult =
      prologue(L, fr, s)
      erBreak
  of skContinue:
    result = proc (L: Interp, fr: Frame): ExecResult =
      prologue(L, fr, s)
      erContinue
  of skReturn:
    let cv = if s.e.len > 0: compileExpr(L, p, s.e[0]) else: nil
    result = proc (L: Interp, fr: Frame): ExecResult =
      prologue(L, fr, s)
      fr.ret = if cv.isNil: nilV else: cv(L, fr)
      erReturn
  of skTry:
    let tryBlock = compileBlock(L, p, s.blocks[0])
    let catchBlock = if s.blocks.len > 1: compileBlock(L, p, s.blocks[1]) else: nil
    let slot = if s.slots.len > 0: s.slots[0] else: -1
    result = proc (L: Interp, fr: Frame): ExecResult =
      prologue(L, fr, s)
      let c = ctx()
      let depth = c.frames.len
      try:
        return tryBlock(L, fr)
      except LexisStop:
        raise
      except LexisError as e:
        c.frames.setLen(depth)
        L.lastErrorTrace = e.msg & (if e.traceback.len > 0: "\n" & e.traceback else: "")
        if not catchBlock.isNil:
          if slot >= 0: fr.setLocal(slot, (if e.value.kind == vkNil: strV(e.msg) else: e.value))
          return catchBlock(L, fr)
      except CatchableError as e:
        c.frames.setLen(depth)
        L.lastErrorTrace = e.msg
        if not catchBlock.isNil:
          if slot >= 0: fr.setLocal(slot, strV(e.msg))
          return catchBlock(L, fr)
      erNormal
  of skInsert:
    if s.name in ["position", "clef"]:
      result = proc (L: Interp, fr: Frame): ExecResult = L.execStmt(fr, s)
    else:
      let cv = compileExpr(L, p, s.e[0])
      let ct = compileExpr(L, p, s.e[1])
      result = stmtClo:
        let v = cv(L, fr)
        let t = ct(L, fr)
        if t.kind != vkTable: rtError("« inserer » : table attendue, " & typeName(t) & " reçu")
        if v.kind != vkNil: t.t.rawSet(intV(t.t.rawLen + 1), v)
  else:
    # instructions rares ou lourdes (zones, sql, globales...) : par l'arbre ; execStmt
    # fait lui-même le prologue
    result = proc (L: Interp, fr: Frame): ExecResult = L.execStmt(fr, s)

proc compileBlock(L: Interp, p: Proto, body: seq[Stmt]): CStmt =
  var cs: seq[CStmt]
  for s in body: cs.add compileStmt(L, p, s)
  case cs.len
  of 0: result = proc (L: Interp, fr: Frame): ExecResult = erNormal
  of 1: result = cs[0]
  else:
    result = proc (L: Interp, fr: Frame): ExecResult =
      for c in cs:
        let r = c(L, fr)
        if r != erNormal: return r
      erNormal

proc entierSur(p: Proto, e: Expr): bool =
  ## Constante entière ou variable déclarée entier (début et pas d'un « pour »).
  if e.isNil: return true
  case e.kind
  of ekInt: true
  of ekNeg, ekParen: entierSur(p, e.e)
  of ekLocal: slotType(p, e.slot).kind == tyInt
  else: false

proc collecterCompteurs(p: Proto, body: seq[Stmt], res: var HashSet[int]) =
  for s in body:
    if s.kind == skNumFor and entierSur(p, s.e[0]) and (s.e.len < 3 or entierSur(p, s.e[2])):
      res.incl s.slots[0]
    collecterCompteurs(p, s.body, res)
    for b in s.blocks: collecterCompteurs(p, b, res)

proc runCompiled(L: Interp, fr: Frame, p: Proto): ExecResult =
  ## Exécute le corps compilé d'une procédure (compilé au premier appel, puis partagé).
  if p.code.isNil:
    withLock compileLock:
      if p.code.isNil:
        compteursEntiers.clear()
        collecterCompteurs(p, p.body, compteursEntiers)
        p.code = CompiledBody(run: compileBlock(L, p, p.body))
  # lecture sans copie (pas de comptage de références sur la fermeture à chaque appel)
  let cb {.cursor.} = cast[CompiledBody](p.code)
  cb.run(L, fr)
