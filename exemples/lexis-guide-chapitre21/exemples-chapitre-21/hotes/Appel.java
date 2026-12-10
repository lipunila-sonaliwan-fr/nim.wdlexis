// Appel.java : utiliser la bibliothèque Lexis+ « geometrie » depuis Java 22+
// (API Foreign Function & Memory, sans JNI).
//   javac Appel.java && java --enable-native-access=ALL-UNNAMED Appel
import java.lang.foreign.*;
import java.lang.invoke.MethodHandle;
import java.nio.file.Path;
import static java.lang.foreign.ValueLayout.ADDRESS;

public class Appel {
    static final Linker LINKER = Linker.nativeLinker();
    static final SymbolLookup LIB =
        SymbolLookup.libraryLookup(Path.of("./libgeometrie.so"), Arena.global());   // .dylib, .dll

    static MethodHandle fonction(String nom, FunctionDescriptor fd) {
        return LINKER.downcallHandle(LIB.find(nom).orElseThrow(), fd);
    }
    static final MethodHandle APPELER = fonction("wdlexis_appeler", FunctionDescriptor.of(ADDRESS, ADDRESS, ADDRESS));
    static final MethodHandle LIBERER = fonction("wdlexis_liberer", FunctionDescriptor.ofVoid(ADDRESS));
    static final MethodHandle ERREUR = fonction("wdlexis_derniere_erreur", FunctionDescriptor.of(ADDRESS));
    static final MethodHandle TERMINER = fonction("wdlexis_terminer", FunctionDescriptor.ofVoid());

    /** Appelle une procédure Lexis+ : arguments et résultat en JSON (texte). */
    static String appeler(String procedure, String argsJson) throws Throwable {
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment r = (MemorySegment) APPELER.invokeExact(
                arena.allocateFrom(procedure), arena.allocateFrom(argsJson));
            if (r.equals(MemorySegment.NULL)) {
                MemorySegment e = (MemorySegment) ERREUR.invokeExact();
                throw new RuntimeException(e.reinterpret(Long.MAX_VALUE).getString(0));
            }
            try {
                return r.reinterpret(Long.MAX_VALUE).getString(0);
            } finally {
                LIBERER.invokeExact(r);
            }
        }
    }

    public static void main(String[] args) throws Throwable {
        System.out.println(appeler("surface", "[3, 4.5]"));       // 13.5
        System.out.println(appeler("cercle", "[2]"));             // {"PERIMETRE":...,"SURFACE":...}
        System.out.println(appeler("saluer", "[\"Ada\"]"));       // "Bonjour Ada !"
        System.out.println(appeler("total", "[[1, 2, 3.5]]"));    // 6.5
        try {
            appeler("saluer", "[42]");
        } catch (RuntimeException e) {
            System.out.println("erreur : " + e.getMessage());
        }
        TERMINER.invokeExact();
    }
}
