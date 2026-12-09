# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
#   Lexis+ - arbre syntaxique sérialisé
#
# Les applications générées et les bibliothèques Lexis+ (.lxb) n'embarquent plus le
# texte des sources mais l'arbre que l'analyseur en a tiré (Program : programme
# principal et procédures, variables locales déjà résolues en cases). Au lancement, le
# runtime le relit tel quel : ni analyse lexicale ni analyse syntaxique, et ni les
# commentaires ni la mise en forme ne figurent dans l'exécutable.
#
# Format (petit-boutiste, entiers en varint « zigzag ») : signature (voir
# astSignature), puis le programme principal et les procédures. Un nœud absent (nil)
# s'écrit 255. Le chemin des sources (Proto.source) n'est pas écrit : le lecteur le
# fournit (chemin virtuel dans l'application, « lib:nom/fichier.prg » pour une
# bibliothèque), pour les messages d'erreur et la pile d'appels.
#
# AstFormat est à incrémenter à chaque changement de Expr, Stmt ou Proto (core.nim) ;
# la signature contient aussi le nombre de genres de nœuds, pour qu'un oubli soit
# détecté : un arbre écrit par une autre version du langage est refusé.

import core
from parser import Program

const AstFormat* = 2   # 2 : types déclarés (TypeSpec)

proc astSignature*(): string =
  "LXAST" & $AstFormat & "." & $ord(high(ExprKind)) & "." & $ord(high(StmtKind)) & "." &
    $ord(high(ZoneKind)) & "." & $ord(high(BinOp)) & "." & $ord(high(TypeKind))

type AstError* = object of ValueError

#
# Écriture
#

proc wInt(w: var string, v: int64) =
  var u = (cast[uint64](v) shl 1) xor cast[uint64](ashr(v, 63))       # zigzag
  while u >= 0x80'u64:
    w.add char((u and 0x7F) or 0x80)
    u = u shr 7
  w.add char(u)

proc wStr(w: var string, s: string) =
  w.wInt(s.len)
  w.add s

proc wBool(w: var string, b: bool) = w.add char(ord(b))

proc wType(w: var string, t: TypeSpec) =
  w.add char(ord(t.kind))
  w.wBool(t.nullable)
  w.wStr(t.name)

proc wTypes(w: var string, ts: seq[TypeSpec]) =
  w.wInt(ts.len)
  for t in ts: w.wType(t)

proc wExpr(w: var string, e: Expr)

proc wExprs(w: var string, es: seq[Expr]) =
  w.wInt(es.len)
  for e in es: w.wExpr(e)

proc wExpr(w: var string, e: Expr) =
  if e.isNil:
    w.add char(255)
    return
  w.add char(ord(e.kind))
  w.wInt(e.line)
  case e.kind
  of ekInt: w.wInt(e.ival)
  of ekNum: w.wInt(cast[int64](e.nval))
  of ekStr: w.wStr(e.sval)
  of ekLocal:
    w.wInt(e.slot)
    w.wStr(e.vname)
  of ekName, ekProcRef: w.wStr(e.gname)
  of ekField:
    w.wStr(e.alias)
    w.wStr(e.field)
  of ekIndex:
    w.wExpr(e.obj)
    w.wExpr(e.key)
  of ekCall:
    w.wExpr(e.fn)
    w.wExprs(e.args)
  of ekMethod:
    w.wExpr(e.mobj)
    w.wStr(e.mname)
    w.wExprs(e.margs)
  of ekBin:
    w.add char(ord(e.op))
    w.wExpr(e.lhs)
    w.wExpr(e.rhs)
  of ekAnd, ekOr:
    w.wExpr(e.a)
    w.wExpr(e.b)
  of ekNot, ekNeg, ekLen, ekParen: w.wExpr(e.e)
  of ekTable:
    w.wInt(e.items.len)
    for it in e.items:
      w.wBool(it.keyed)
      w.wExpr(it.key)
      w.wExpr(it.val)
  of ekIif:
    w.wExpr(e.cnd)
    w.wExpr(e.yes)
    w.wExpr(e.no)
  else: discard

proc wBody(w: var string, body: seq[Stmt])

proc wStmt(w: var string, s: Stmt) =
  if s.isNil:
    w.add char(255)
    return
  w.add char(ord(s.kind))
  w.wInt(s.line)
  w.add char(ord(s.zk))
  w.wExprs(s.e)
  w.wInt(s.slots.len)
  for x in s.slots: w.wInt(x)
  w.wStr(s.name)
  w.wStr(s.name2)
  w.wInt(s.names.len)
  for n in s.names: w.wStr(n)
  w.wBool(s.flag)
  w.add char(ord(s.op))
  w.wBody(s.body)
  w.wInt(s.blocks.len)
  for b in s.blocks: w.wBody(b)
  w.wBool(s.typed)
  if s.typed: w.wType(s.ty)

proc wBody(w: var string, body: seq[Stmt]) =
  w.wInt(body.len)
  for s in body: w.wStmt(s)

proc wProto(w: var string, p: Proto) =
  w.wStr(p.name)
  w.wInt(p.line)
  w.wInt(p.lastLine)
  w.wInt(p.nparams)
  w.wInt(p.nslots)
  w.wInt(p.slotNames.len)
  for n in p.slotNames: w.wStr(n)
  w.wBool(p.usesArgs)
  w.wTypes(p.paramTypes)
  w.wBool(p.hasRet)
  if p.hasRet: w.wType(p.retType)
  w.wTypes(p.slotTypes)
  w.wBody(p.body)

proc serializeProgram*(prog: Program): string =
  ## Arbre d'un fichier .prg (résultat de parseChunk) en octets.
  result.wStr(astSignature())
  result.wProto(prog.main)
  result.wInt(prog.procs.len)
  for p in prog.procs: result.wProto(p)

#
# Lecture
#

type R = object
  d: string
  p: int

proc fail(msg = "arbre syntaxique tronqué ou invalide") {.noreturn.} =
  raise newException(AstError, msg)

proc rByte(r: var R): int =
  if r.p >= r.d.len: fail()
  result = ord(r.d[r.p])
  inc r.p

proc rInt(r: var R): int64 =
  var u = 0'u64
  var shift = 0
  while true:
    let b = r.rByte()
    u = u or (uint64(b and 0x7F) shl shift)
    if (b and 0x80) == 0: break
    shift += 7
    if shift > 63: fail()
  cast[int64]((u shr 1) xor (0'u64 - (u and 1)))

proc rLen(r: var R): int =
  let n = r.rInt()
  if n < 0 or n > r.d.len - r.p + 1_000_000: fail()
  int(n)

proc rStr(r: var R): string =
  let n = r.rLen()
  if r.p + n > r.d.len: fail()
  result = r.d[r.p ..< r.p + n]
  r.p += n

proc rBool(r: var R): bool = r.rByte() != 0

proc rEnum[T: enum](r: var R, t: typedesc[T]): T =
  let b = r.rByte()
  if b < ord(low(T)) or b > ord(high(T)): fail()
  T(b)

proc rType(r: var R): TypeSpec =
  result.kind = r.rEnum(TypeKind)
  result.nullable = r.rBool()
  result.name = r.rStr()

proc rTypes(r: var R): seq[TypeSpec] =
  let n = r.rLen()
  for _ in 0 ..< n: result.add r.rType()

proc rExpr(r: var R): Expr

proc rExprs(r: var R): seq[Expr] =
  let n = r.rLen()
  for _ in 0 ..< n: result.add r.rExpr()

proc rExpr(r: var R): Expr =
  let b = r.rByte()
  if b == 255: return nil
  if b > ord(high(ExprKind)): fail()
  let k = ExprKind(b)
  let line = int(r.rInt())
  case k
  of ekInt: result = Expr(kind: ekInt, line: line, ival: r.rInt())
  of ekNum: result = Expr(kind: ekNum, line: line, nval: cast[float64](r.rInt()))
  of ekStr: result = Expr(kind: ekStr, line: line, sval: r.rStr())
  of ekLocal:
    result = Expr(kind: ekLocal, line: line)
    result.slot = int(r.rInt())
    result.vname = r.rStr()
  of ekName: result = Expr(kind: ekName, line: line, gname: r.rStr())
  of ekProcRef: result = Expr(kind: ekProcRef, line: line, gname: r.rStr())
  of ekField:
    result = Expr(kind: ekField, line: line)
    result.alias = r.rStr()
    result.field = r.rStr()
  of ekIndex:
    result = Expr(kind: ekIndex, line: line)
    result.obj = r.rExpr()
    result.key = r.rExpr()
  of ekCall:
    result = Expr(kind: ekCall, line: line)
    result.fn = r.rExpr()
    result.args = r.rExprs()
  of ekMethod:
    result = Expr(kind: ekMethod, line: line)
    result.mobj = r.rExpr()
    result.mname = r.rStr()
    result.margs = r.rExprs()
  of ekBin:
    result = Expr(kind: ekBin, line: line)
    result.op = r.rEnum(BinOp)
    result.lhs = r.rExpr()
    result.rhs = r.rExpr()
  of ekAnd, ekOr:
    result = Expr(kind: k, line: line)
    result.a = r.rExpr()
    result.b = r.rExpr()
  of ekNot, ekNeg, ekLen, ekParen:
    result = Expr(kind: k, line: line)
    result.e = r.rExpr()
  of ekTable:
    result = Expr(kind: ekTable, line: line)
    let n = r.rLen()
    for _ in 0 ..< n:
      var it: TItem
      it.keyed = r.rBool()
      it.key = r.rExpr()
      it.val = r.rExpr()
      result.items.add it
  of ekIif:
    result = Expr(kind: ekIif, line: line)
    result.cnd = r.rExpr()
    result.yes = r.rExpr()
    result.no = r.rExpr()
  else: result = Expr(kind: k, line: line)

proc rBody(r: var R): seq[Stmt]

proc rStmt(r: var R): Stmt =
  let b = r.rByte()
  if b == 255: return nil
  if b > ord(high(StmtKind)): fail()
  result = Stmt(kind: StmtKind(b))
  result.line = int(r.rInt())
  result.zk = r.rEnum(ZoneKind)
  result.e = r.rExprs()
  let ns = r.rLen()
  for _ in 0 ..< ns: result.slots.add int(r.rInt())
  result.name = r.rStr()
  result.name2 = r.rStr()
  let nn = r.rLen()
  for _ in 0 ..< nn: result.names.add r.rStr()
  result.flag = r.rBool()
  result.op = r.rEnum(BinOp)
  result.body = r.rBody()
  let nb = r.rLen()
  for _ in 0 ..< nb: result.blocks.add r.rBody()
  result.typed = r.rBool()
  if result.typed: result.ty = r.rType()

proc rBody(r: var R): seq[Stmt] =
  let n = r.rLen()
  for _ in 0 ..< n: result.add r.rStmt()

proc rProto(r: var R, source: string): Proto =
  result = Proto(source: source)
  result.name = r.rStr()
  result.line = int(r.rInt())
  result.lastLine = int(r.rInt())
  result.nparams = int(r.rInt())
  result.nslots = int(r.rInt())
  let n = r.rLen()
  for _ in 0 ..< n: result.slotNames.add r.rStr()
  result.usesArgs = r.rBool()
  result.paramTypes = r.rTypes()
  result.hasRet = r.rBool()
  if result.hasRet: result.retType = r.rType()
  result.slotTypes = r.rTypes()
  result.body = r.rBody()

proc deserializeProgram*(data, source: string): Program =
  ## Relit un arbre écrit par serializeProgram ; `source` : chemin affiché dans les
  ## messages d'erreur. Lève AstError si l'arbre vient d'une autre version de Lexis+.
  var r = R(d: data, p: 0)
  let sig = r.rStr()
  if sig != astSignature():
    fail("arbre syntaxique d'une autre version de Lexis+ (" & sig & ", attendu " & astSignature() & ")")
  result.main = r.rProto(source)
  let n = r.rLen()
  for _ in 0 ..< n: result.procs.add r.rProto(source)
  if r.p != r.d.len: fail()
