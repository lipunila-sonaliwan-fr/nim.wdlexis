// appel.zig : utiliser la bibliothèque Lexis+ « geometrie » depuis Zig.
//   zig build-exe appel.zig -lc -L. -lgeometrie -rpath '$ORIGIN'
const std = @import("std");

extern fn wdlexis_appeler(procedure: [*:0]const u8, args: [*:0]const u8) ?[*:0]u8;
extern fn wdlexis_liberer(r: [*:0]u8) void;
extern fn wdlexis_derniere_erreur() [*:0]const u8;
extern fn wdlexis_terminer() void;

fn montrer(procedure: [*:0]const u8, args: [*:0]const u8) void {
    if (wdlexis_appeler(procedure, args)) |r| {
        defer wdlexis_liberer(r);
        std.debug.print("{s}{s} = {s}\n", .{ procedure, args, r });
    } else {
        std.debug.print("{s} : erreur : {s}\n", .{ procedure, wdlexis_derniere_erreur() });
    }
}

pub fn main() void {
    montrer("surface", "[3, 4.5]");
    montrer("cercle", "[2]");
    montrer("saluer", "[\"Ada\"]");
    montrer("total", "[[1, 2, 3.5]]");
    montrer("saluer", "[42]");
    wdlexis_terminer();
}
