// appel.go : utiliser la bibliothèque Lexis+ « geometrie » depuis Go (cgo).
//   CGO_LDFLAGS="-L. -lgeometrie -Wl,-rpath,\$ORIGIN" go run appel.go
package main

/*
#include <stdlib.h>
#include "geometrie.h"
*/
import "C"

import (
	"encoding/json"
	"errors"
	"fmt"
	"unsafe"
)

// appeler appelle une procédure Lexis+ : arguments et résultat en JSON.
func appeler(procedure string, args ...any) (any, error) {
	a, _ := json.Marshal(args)
	cp, ca := C.CString(procedure), C.CString(string(a))
	defer C.free(unsafe.Pointer(cp))
	defer C.free(unsafe.Pointer(ca))
	r := C.wdlexis_appeler(cp, ca)
	if r == nil {
		return nil, errors.New(C.GoString(C.wdlexis_derniere_erreur()))
	}
	defer C.wdlexis_liberer(r)
	var v any
	err := json.Unmarshal([]byte(C.GoString(r)), &v)
	return v, err
}

func main() {
	s, _ := appeler("surface", 3, 4.5)
	fmt.Println(s) // 13.5
	c, _ := appeler("cercle", 2)
	fmt.Printf("%.2f\n", c.(map[string]any)["SURFACE"])
	t, _ := appeler("saluer", "Ada")
	fmt.Println(t)
	n, _ := appeler("total", []float64{1, 2, 3.5})
	fmt.Println(n)
	if _, err := appeler("saluer", 42); err != nil {
		fmt.Println("erreur :", err)
	}
	C.wdlexis_terminer()
}
