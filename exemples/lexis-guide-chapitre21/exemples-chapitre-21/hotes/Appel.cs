// Appel.cs : utiliser la bibliothèque Lexis+ « geometrie » depuis C# (.NET 6+, P/Invoke).
//   dotnet run   (geometrie.dll, libgeometrie.so ou libgeometrie.dylib à côté du programme)
using System;
using System.Runtime.InteropServices;
using System.Text.Json;

static class Geometrie
{
    const string Lib = "geometrie";        // .NET ajoute lib…so / lib…dylib / ….dll

    [DllImport(Lib, CallingConvention = CallingConvention.Cdecl)]
    static extern IntPtr wdlexis_appeler([MarshalAs(UnmanagedType.LPUTF8Str)] string procedure,
                                         [MarshalAs(UnmanagedType.LPUTF8Str)] string argsJson);
    [DllImport(Lib, CallingConvention = CallingConvention.Cdecl)]
    static extern void wdlexis_liberer(IntPtr resultat);
    [DllImport(Lib, CallingConvention = CallingConvention.Cdecl)]
    static extern IntPtr wdlexis_derniere_erreur();
    [DllImport(Lib, CallingConvention = CallingConvention.Cdecl)]
    public static extern void wdlexis_terminer();

    /// Appelle une procédure Lexis+ : arguments et résultat en JSON.
    public static JsonElement Appeler(string procedure, params object[] args)
    {
        IntPtr r = wdlexis_appeler(procedure, JsonSerializer.Serialize(args));
        if (r == IntPtr.Zero)
            throw new InvalidOperationException(Marshal.PtrToStringUTF8(wdlexis_derniere_erreur()));
        try { return JsonDocument.Parse(Marshal.PtrToStringUTF8(r)!).RootElement.Clone(); }
        finally { wdlexis_liberer(r); }
    }
}

class Programme
{
    static void Main()
    {
        Console.WriteLine(Geometrie.Appeler("surface", 3, 4.5));                  // 13.5
        Console.WriteLine(Geometrie.Appeler("cercle", 2).GetProperty("SURFACE")); // 12.566…
        Console.WriteLine(Geometrie.Appeler("saluer", "Ada").GetString());
        Console.WriteLine(Geometrie.Appeler("total", new[] { 1, 2, 3.5 }));
        try { Geometrie.Appeler("saluer", 42); }
        catch (InvalidOperationException e) { Console.WriteLine("erreur : " + e.Message); }
        Geometrie.wdlexis_terminer();
    }
}
