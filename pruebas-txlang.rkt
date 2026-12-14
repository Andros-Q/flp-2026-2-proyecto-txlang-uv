#lang eopl
;Autores: Andres Felipe Quiceno gil Codigo:2477362
;Yonier Alejandro Vega Rojas Codigo:2477056
;Jhon Fabricio Hurtado Marin Codigo: 2459472
;Juan Esteban Aguirre Castañeda Codigo:2459676

#|
  Batería de pruebas del interpretador de TxLang-UV.

  Cada prueba compara el texto que devuelve `correr` con el que se espera, o
  comprueba que un programa se rechace. La primera entrega deja aquí al
  menos 15 programas que cubran todo su alcance; la segunda, al menos 20 que
  cubran el proyecto completo y al menos 5 programas mal tipados con el
  error que el chequeador reporta en cada uno.

  Se ejecuta con:  racket pruebas-txlang.rkt
|#

(require (only-in racket/base with-handlers exn:fail? exn-message))
(require "interprete-txlang.rkt")

(define pasadas 0)
(define fallidas 0)

;; Corre el programa y, si aborta, devuelve el mensaje precedido de ERROR.
(define intentar
  (lambda (texto)
    (with-handlers ((exn:fail? (lambda (e) (string-append "ERROR: " (exn-message e)))))
      (correr texto))))

(define empieza-con-error?
  (lambda (texto)
    (and (>= (string-length texto) 5) (string=? (substring texto 0 5) "ERROR"))))

(define verificar
  (lambda (etiqueta obtenido esperado)
    (if (string=? obtenido esperado)
        (begin (set! pasadas (+ pasadas 1))
               (eopl:printf "  ok    ~a~%" etiqueta))
        (begin (set! fallidas (+ fallidas 1))
               (eopl:printf "  FALLA ~a: se esperaba ~s y llegó ~s~%"
                            etiqueta esperado obtenido)))))

;; El programa devuelve el texto esperado.
(define prueba
  (lambda (etiqueta texto esperado)
    (verificar etiqueta (intentar texto) esperado)))

;; El chequeador asigna al programa el tipo esperado.
(define prueba-tipo
  (lambda (etiqueta texto esperado)
    (verificar etiqueta
               (with-handlers ((exn:fail? (lambda (e) (string-append "ERROR: " (exn-message e)))))
                 (tipo-del-programa texto))
               esperado)))

;; El programa se rechaza, por el chequeador o por el intérprete.
(define prueba-rechazo
  (lambda (etiqueta texto)
    (let ((r (intentar texto)))
      (if (empieza-con-error? r)
          (begin (set! pasadas (+ pasadas 1))
                 (eopl:printf "  ok    ~a  [~a]~%" etiqueta r))
          (begin (set! fallidas (+ fallidas 1))
                 (eopl:printf "  FALLA ~a: se esperaba un rechazo y llegó ~s~%" etiqueta r))))))

;; ¿el texto contiene el fragmento?
(define contiene?
  (lambda (texto fragmento)
    (let ((n (string-length texto)) (k (string-length fragmento)))
      (let buscar ((i 0))
        (cond
          ((> (+ i k) n) #f)
          ((string=? (substring texto i (+ i k)) fragmento) #t)
          (else (buscar (+ i 1))))))))

;; El chequeador rechaza el programa y el mensaje dice qué esperaba y qué
;; encontró. El mensaje debe ser del chequeador (type-of) y no del evaluador.
(define prueba-mal-tipado
  (lambda (etiqueta texto fragmento)
    (let ((r (intentar texto)))
      (if (and (empieza-con-error? r) (contiene? r fragmento))
          (begin (set! pasadas (+ pasadas 1))
                 (eopl:printf "  ok    ~a  [~a]~%" etiqueta r))
          (begin (set! fallidas (+ fallidas 1))
                 (eopl:printf "  FALLA ~a: se esperaba un error con ~s y llegó ~s~%"
                              etiqueta fragmento r))))))

;; unparse del árbol de un texto vuelve a parsear al mismo árbol.
(define ida-y-vuelta
  (lambda (etiqueta texto)
    (let ((una (unparse (scan&parse texto))))
      (verificar etiqueta (unparse (scan&parse una)) una))))

;;; ==========================================================
;;; Primera entrega: léxico, gramática, unparse y núcleo
;;; ==========================================================

(eopl:printf "~%== Primera entrega ==~%")

(prueba "literal entero" "42" "42")
(ida-y-vuelta "unparse de un literal" "42")

;; Literales de cada clase. Las cadenas y los caracteres se escriben con sus
;; comillas, igual que en el programa.
(prueba "entero negativo" "-15" "-15")
(prueba "flotante" "3.14" "3.14")
(prueba "flotante negativo" "-2.5" "-2.5")
(prueba "cadena" "\"hola\"" "\"hola\"")
(prueba "caracter" "'a'" "'a'")
(prueba "booleano true" "true" "true")
(prueba "booleano false" "false" "false")
(prueba "valor unit" "unit" "unit")

;; TAD almacen: se prueba directo, sin pasar por el interpretador.
(initialize-store!)
(verificar "newref devuelve la primera ubicacion" (number->string (newref 7)) "0")
(verificar "newref devuelve la siguiente ubicacion" (number->string (newref 8)) "1")
(verificar "deref lee lo guardado" (number->string (deref 0)) "7")
(verificar "setref! cambia el contenido"
           (begin (setref! 0 9) (number->string (deref 0)))
           "9")
(verificar "referencia-valida? acepta una ubicacion existente"
           (if (referencia-valida? 1) "si" "no")
           "si")
(verificar "referencia-valida? rechaza una ubicacion inexistente"
           (if (referencia-valida? 5) "si" "no")
           "no")

;; let e identificadores
(prueba "let y suma" "let a = 1, b = 2 in +(a, b) end" "3")
(prueba "let anidado" "let x = 5 in let y = 7 in *(x, y) end end" "35")
(prueba "let oculta una variable" "let x = 1 in let x = 2 in x end end" "2")
(prueba "las ligaduras de un let no se ven entre si"
        "let x = 1 in let x = 2, y = x in y end end"
        "1")

;; ref, deref y set
(prueba "una celda" "let c = ref(0) in begin set c := 5; deref(c) end end" "5")
(prueba "deref de una referencia recien creada" "deref(ref(10))" "10")
(prueba "dos celdas independientes"
        "let a = ref(1), b = ref(2) in begin set a := 10; +(deref(a), deref(b)) end end"
        "12")

;; begin, if con elif y while
(prueba "begin devuelve la ultima expresion" "begin 1; 2; 3 end" "3")
(prueba "if toma la rama then" "if true then 1 else 2 end" "1")
(prueba "if toma la rama else" "if false then 1 else 2 end" "2")
(prueba "if con elif" "if false then 1 elif true then 2 else 3 end" "2")
(prueba "if con varios elif"
        "if false then 1 elif false then 2 elif true then 3 else 4 end"
        "3")
(prueba "while suma los primeros numeros"
        "let i = ref(0), s = ref(0) in begin while <(deref(i), 4) do begin set s := +(deref(s), deref(i)); set i := +(deref(i), 1) end end; deref(s) end end"
        "6")
(prueba "while que no entra"
        "let i = ref(5) in begin while <(deref(i), 0) do set i := 0 end; deref(i) end end"
        "5")

;; Primitivas aritmeticas y relacionales
(prueba "suma" "+(2, 3)" "5")
(prueba "resta" "-(10, 4)" "6")
(prueba "multiplicacion" "*(3, 4)" "12")
(prueba "division" "/(10, 2)" "5")
(prueba "residuo" "%(10, 3)" "1")
(prueba "suma con flotantes" "+(1.5, 2.5)" "4.0")
(prueba "mayor" ">(2, 1)" "true")
(prueba "menor" "<(2, 1)" "false")
(prueba "mayor o igual" ">=(2, 2)" "true")
(prueba "menor o igual" "<=(1, 2)" "true")
(prueba "igual" "==(3, 3)" "true")
(prueba "diferente" "!=(3, 3)" "false")

;; Primitivas booleanas, de cadenas y de conversion
(prueba "and" "and(true, false)" "false")
(prueba "or" "or(false, true)" "true")
(prueba "not" "not(true)" "false")
(prueba "concat" "concat(\"ho\", \"la\")" "\"hola\"")
(prueba "length" "length(\"hola\")" "4")
(prueba "to-string" "to-string(5)" "\"5\"")
(prueba "to-number" "to-number(\"42\")" "42")
;; print escribe hola en pantalla y devuelve unit.
(prueba "print devuelve unit" "print(\"hola\")" "unit")

;; Procedimientos y aplicacion
(prueba "proc y apply" "let f = proc (x: int) +(x, 1) end in apply f(41) end" "42")
(prueba "proc de dos parametros"
        "let suma = proc (a: int, b: int) +(a, b) end in apply suma(3, 4) end"
        "7")
(prueba "la clausura recuerda su ambiente"
        "let n = 10 in let f = proc (x: int) +(x, n) end in let n = 99 in apply f(1) end end end"
        "11")
(prueba "un procedimiento como argumento"
        "let aplica = proc (g: (int -> int), v: int) apply g(v) end in apply aplica(proc (x: int) *(x, 2) end, 21) end"
        "42")

;; letrec: recursion simple y recursion mutua
(prueba "letrec factorial"
        "letrec int fact (n: int) = if ==(n, 0) then 1 else *(n, apply fact(-(n, 1))) end in apply fact(5) end"
        "120")
(prueba "letrec fibonacci"
        "letrec int fib (n: int) = if <(n, 2) then n else +(apply fib(-(n, 1)), apply fib(-(n, 2))) end in apply fib(10) end"
        "55")
(prueba "letrec con recursion mutua"
        "letrec bool par (n: int) = if ==(n, 0) then true else apply impar(-(n, 1)) end bool impar (n: int) = if ==(n, 0) then false else apply par(-(n, 1)) end in apply par(10) end"
        "true")
(prueba "recursion mutua con respuesta falsa"
        "letrec bool par (n: int) = if ==(n, 0) then true else apply impar(-(n, 1)) end bool impar (n: int) = if ==(n, 0) then false else apply par(-(n, 1)) end in apply impar(10) end"
        "false")

;; Programas que el interpretador debe rechazar
(prueba-rechazo "identificador sin ligar" "x")
(prueba-rechazo "deref de algo que no es referencia" "deref(5)")
(prueba-rechazo "set sobre algo que no es referencia" "let x = 1 in set x := 2 end")
(prueba-rechazo "division por cero" "/(1, 0)")
(prueba-rechazo "if con prueba no booleana" "if 1 then 2 else 3 end")
(prueba-rechazo "while con condicion no booleana" "while 1 do 2 end")
(prueba-rechazo "and con un operando no booleano" "and(1, true)")
(prueba-rechazo "length de algo que no es cadena" "length(5)")
(prueba-rechazo "to-number de una cadena que no es numero" "to-number(\"abc\")")
(prueba-rechazo "primitiva con cantidad incorrecta de argumentos" "+(1)")
(prueba-rechazo "apply de algo que no es procedimiento" "apply 5(1)")
(prueba-rechazo "apply con cantidad incorrecta de argumentos"
                "let f = proc (x: int) x end in apply f(1, 2) end")

;; unparse: el texto que devuelve vuelve a parsear al mismo texto
(ida-y-vuelta "unparse de let" "let a = 1, b = 2 in +(a, b) end")
(ida-y-vuelta "unparse de if con elif" "if false then 1 elif true then 2 else 3 end")
(ida-y-vuelta "unparse de proc y apply" "let f = proc (x: int) +(x, 1) end in apply f(41) end")
(ida-y-vuelta "unparse de cadena y caracter" "begin \"hola\"; 'a' end")
(ida-y-vuelta "unparse de letrec"
              "letrec int fact (n: int) = if ==(n, 0) then 1 else *(n, apply fact(-(n, 1))) end in apply fact(5) end")

;;; ==========================================================
;;; Segunda entrega: transacciones, registros y tipos
;;; ==========================================================

(eopl:printf "~%== Segunda entrega ==~%")

;; Transacciones: confirmacion, reversión, escrituras repetidas y anidamiento.
(prueba "atomic confirma sus escrituras"
        "let x = ref(1) in begin atomic set x := 5 onfail (m) unit end; deref(x) end end"
        "5")
(prueba "atomic revierte sus escrituras"
        "let x = ref(1) in begin atomic begin set x := 5; abort(\"fallo\") end onfail (m) 0 end; deref(x) end end"
        "1")
(prueba "atomic conserva el valor anterior a varias escrituras"
        "let x = ref(1) in begin atomic begin set x := 2; set x := 3; abort(\"fallo\") end onfail (m) 0 end; deref(x) end end"
        "1")
(prueba "abort hijo revierte solo la transaccion hija"
        "let a = ref(1), b = ref(1) in begin atomic begin set a := 2; atomic begin set b := 9; abort(\"hija\") end onfail (m) unit end; set b := +(deref(b), 10); +(deref(a), deref(b)) end onfail (m) 0 end end end"
        "13")
(prueba "el padre puede revertir una hija confirmada"
        "let a = ref(1), b = ref(1) in begin atomic begin set a := 2; atomic set b := 9 onfail (m) unit end; abort(\"padre\") end onfail (m) unit end; +(deref(a), deref(b)) end end"
        "2")
(prueba-rechazo "abort fuera de atomic se rechaza" "abort(\"sin transaccion\")")

;; El diario tambien restaura las celdas previas y elimina las creadas.
(initialize-store!)
(define ubicacion-base (newref 'antes))
(begin-transaction!)
(setref! ubicacion-base 'durante)
(newref 'nueva)
(rollback-transaction!)
(verificar "rollback restaura valores y quita referencias nuevas"
           (if (and (eq? (deref ubicacion-base) 'antes)
                    (= (length the-store) 1))
               "si"
               "no")
           "si")

;; Registros: construccion, acceso, campos en cualquier orden y mutacion por
;; la celda que guarda el campo.
(define cuenta "record Cuenta { titular: string, saldo: ref(int) } ")

(prueba "registro: acceso a un campo"
        (string-append cuenta "field(new Cuenta { titular = \"Ana\", saldo = ref(300) }, titular)")
        "\"Ana\"")
(prueba "registro: campos en otro orden"
        (string-append cuenta "let c = new Cuenta { saldo = ref(7), titular = \"Eva\" } in deref(field(c, saldo)) end")
        "7")
(prueba "registro: el campo mutable se escribe"
        (string-append cuenta "let c = new Cuenta { titular = \"Ana\", saldo = ref(300) } in begin set field(c, saldo) := 250; deref(field(c, saldo)) end end")
        "250")
(prueba "registro: pasa como argumento"
        (string-append cuenta "let c = new Cuenta { titular = \"Ana\", saldo = ref(1) }, leer = proc (x: Cuenta) deref(field(x, saldo)) end in apply leer(c) end")
        "1")
(prueba "registro: lo devuelve una funcion"
        (string-append cuenta "letrec Cuenta crear (n: int) = new Cuenta { titular = \"Ana\", saldo = ref(n) } in deref(field(apply crear(9), saldo)) end")
        "9")
(prueba-mal-tipado "registro: falta un campo"
                   (string-append cuenta "new Cuenta { titular = \"Ana\" }")
                   "falta el campo saldo en Cuenta")
(prueba-mal-tipado "registro: sobra un campo"
                   (string-append cuenta "new Cuenta { titular = \"Ana\", saldo = ref(1), extra = 1 }")
                   "campo no declarado extra en Cuenta")
(prueba-mal-tipado "registro: campo repetido"
                   (string-append cuenta "new Cuenta { titular = \"A\", titular = \"B\", saldo = ref(1) }")
                   "campo repetido titular en Cuenta")
(prueba-mal-tipado "registro: campo inexistente en field"
                   (string-append cuenta "field(new Cuenta { titular = \"A\", saldo = ref(1) }, extra)")
                   "el registro Cuenta no tiene el campo extra")
(prueba-mal-tipado "registro: new de un registro no declarado"
                   "new Cuenta { titular = \"A\" }"
                   "registro no declarado: Cuenta")

;; Transacciones: el mensaje del aborto llega al manejador y un aborto dentro
;; de un manejador lo atrapa la transaccion padre.
(prueba "el manejador recibe el mensaje del aborto"
        "atomic abort(\"boom\") onfail (m) m end"
        "\"boom\"")
(prueba "un aborto dentro del manejador lo atrapa el padre"
        "atomic atomic abort(\"a\") onfail (m) abort(\"b\") end onfail (m2) m2 end"
        "\"b\"")
(prueba "el bloque atomic devuelve el valor del cuerpo si confirma"
        "let x = ref(1) in atomic begin set x := 8; deref(x) end onfail (m) 0 end end"
        "8")
(prueba "dentro del bloque deref ve lo que se escribio"
        "let x = ref(1) in atomic begin set x := 8; if ==(deref(x), 8) then abort(\"visto\") else abort(\"no\") end end onfail (m) m end end"
        "\"visto\"")

;;; ==========================================================
;;; Chequeo de tipos: el tipo que se le asigna a cada programa
;;; ==========================================================

(eopl:printf "~%== Tipos ==~%")

(prueba-tipo "tipo de un entero" "42" "int")
(prueba-tipo "tipo de un flotante" "3.14" "float")
(prueba-tipo "tipo de una cadena" "\"hola\"" "string")
(prueba-tipo "tipo de un caracter" "'a'" "char")
(prueba-tipo "tipo de un booleano" "true" "bool")
(prueba-tipo "tipo de unit" "unit" "unit")
(prueba-tipo "tipo de un proc" "proc (x: int) x end" "(int -> int)")
(prueba-tipo "tipo de un proc de dos parametros"
             "proc (a: int, b: bool) b end" "(int, bool -> bool)")
(prueba-tipo "tipo de un proc sin parametros" "proc () 1 end" "( -> int)")
(prueba-tipo "tipo de un proc que devuelve un proc"
             "proc (x: int) proc (y: int) +(x, y) end end" "(int -> (int -> int))")
(prueba-tipo "tipo de ref" "ref(1)" "ref(int)")
(prueba-tipo "tipo de ref de ref" "ref(ref(true))" "ref(ref(bool))")
(prueba-tipo "tipo de deref" "deref(ref(\"a\"))" "string")
(prueba-tipo "tipo de set" "let c = ref(1) in set c := 2 end" "unit")
(prueba-tipo "tipo de while" "while false do 1 end" "unit")
(prueba-tipo "suma de flotantes" "+(1.5, 2.5)" "float")
(prueba-tipo "division entera" "/(7, 2)" "int")
(prueba-tipo "relacional devuelve bool" "<(1, 2)" "bool")
(prueba-tipo "igualdad de cadenas" "==(\"a\", \"b\")" "bool")
(prueba-tipo "length devuelve int" "length(\"hola\")" "int")
(prueba-tipo "to-string devuelve string" "to-string(5)" "string")
(prueba-tipo "to-number devuelve int" "to-number(\"5\")" "int")
(prueba-tipo "print devuelve unit" "print(1)" "unit")
(prueba-tipo "if toma el tipo de sus ramas"
             "if true then 1 elif false then 2 else 3 end" "int")
(prueba-tipo "begin toma el tipo de la ultima expresion" "begin 1; true end" "bool")
(prueba-tipo "let toma el tipo del cuerpo" "let a = 1, b = \"x\" in b end" "string")
(prueba-tipo "las ligaduras de un let no se ven entre si en los tipos"
             "let x = 1 in let x = true, y = x in y end end" "int")
(prueba-tipo "letrec con tipo declarado"
             "letrec int fact (n: int) = if ==(n, 0) then 1 else *(n, apply fact(-(n, 1))) end in fact end"
             "(int -> int)")
(prueba-tipo "letrec con recursion mutua"
             "letrec bool par (n: int) = if ==(n, 0) then true else apply impar(-(n, 1)) end bool impar (n: int) = if ==(n, 0) then false else apply par(-(n, 1)) end in apply par(4) end"
             "bool")
(prueba-tipo "apply devuelve el tipo de retorno"
             "apply proc (x: int) <(x, 0) end (5)" "bool")
(prueba-tipo "atomic: cuerpo y manejador del mismo tipo"
             "atomic 1 onfail (m) length(m) end" "int")
(prueba-tipo "en el manejador m es una cadena" "atomic unit onfail (m) print(m) end" "unit")
(prueba-tipo "abort es compatible con cualquier tipo esperado"
             "if true then 1 else abort(\"x\") end" "int")
(prueba-tipo "abort como rama del atomic" "atomic abort(\"x\") onfail (m) 5 end" "int")
(prueba-tipo "tipo de un registro" (string-append cuenta "new Cuenta { titular = \"A\", saldo = ref(1) }") "Cuenta")
(prueba-tipo "tipo de un campo"
             (string-append cuenta "field(new Cuenta { titular = \"A\", saldo = ref(1) }, saldo)")
             "ref(int)")
(prueba-tipo "un registro como parametro"
             (string-append cuenta "proc (c: Cuenta) deref(field(c, saldo)) end")
             "(Cuenta -> int)")

;;; ==========================================================
;;; Programas mal tipados: el chequeador los rechaza con el tipo
;;; que esperaba y el que encontro
;;; ==========================================================

(eopl:printf "~%== Programas mal tipados ==~%")

(prueba-mal-tipado "ejemplo 9: escribir un int en una ref(bool)"
                   "let bandera = ref(true) in set bandera := 1 end"
                   "En set (valor asignado): se esperaba bool y se encontro int")
(prueba-mal-tipado "ejemplo 9, segundo caso: deref de un int"
                   "deref(5)"
                   "En deref: se esperaba una referencia ref(T) y se encontro int")
(prueba-mal-tipado "set sobre algo que no es una referencia"
                   "set 1 := 2"
                   "En set (lado izquierdo): se esperaba una referencia ref(T) y se encontro int")
(prueba-mal-tipado "suma de int y bool"
                   "+(1, true)"
                   "En la primitiva +: se esperaba int y se encontro bool")
(prueba-mal-tipado "suma de int y float"
                   "+(1, 2.0)"
                   "se esperaba int y se encontro float")
(prueba-mal-tipado "residuo de flotantes"
                   "%(1.5, 2)"
                   "En la primitiva %: se esperaba int y se encontro float")
(prueba-mal-tipado "operandos no numericos"
                   "-(\"a\", \"b\")"
                   "En la primitiva -: se esperaba int o float y se encontro string")
(prueba-mal-tipado "and con un entero"
                   "and(1, true)"
                   "En la primitiva and: se esperaba bool y se encontro int")
(prueba-mal-tipado "concat de un entero"
                   "concat(\"a\", 1)"
                   "En la primitiva concat: se esperaba string y se encontro int")
(prueba-mal-tipado "length de un entero"
                   "length(5)"
                   "En la primitiva length: se esperaba string y se encontro int")
(prueba-mal-tipado "if con prueba entera"
                   "if 1 then 2 else 3 end"
                   "En la prueba del if: se esperaba bool y se encontro int")
(prueba-mal-tipado "if con ramas de distinto tipo"
                   "if true then 1 else \"a\" end"
                   "En las ramas del if: se esperaba int y se encontro string")
(prueba-mal-tipado "elif con rama de otro tipo"
                   "if false then 1 elif true then true else 3 end"
                   "En las ramas del if: se esperaba int y se encontro bool")
(prueba-mal-tipado "while con condicion entera"
                   "while 1 do 2 end"
                   "En la condicion del while: se esperaba bool y se encontro int")
(prueba-mal-tipado "apply de algo que no es procedimiento"
                   "apply 5(1)"
                   "En apply (operador): se esperaba un procedimiento y se encontro int")
(prueba-mal-tipado "apply con argumento de otro tipo"
                   "apply proc (x: int) x end (true)"
                   "En el argumento 1 de apply: se esperaba int y se encontro bool")
(prueba-mal-tipado "apply con cantidad incorrecta de argumentos"
                   "apply proc (x: int) x end (1, 2)"
                   "se esperaban 1 argumentos y se encontraron 2")
(prueba-mal-tipado "ref(int) donde se espera ref(bool)"
                   "let f = proc (r: ref(bool)) deref(r) end in apply f(ref(1)) end"
                   "se esperaba ref(bool) y se encontro ref(int)")
(prueba-mal-tipado "cuerpo de letrec que no devuelve el tipo declarado"
                   "letrec int f (n: int) = true in apply f(1) end"
                   "En el cuerpo de la funcion f: se esperaba int y se encontro bool")
(prueba-mal-tipado "atomic con cuerpo y manejador de distinto tipo"
                   "atomic 1 onfail (m) \"a\" end"
                   "En atomic (manejador onfail): se esperaba int y se encontro string")
(prueba-mal-tipado "en el manejador m es una cadena, no un entero"
                   "atomic 1 onfail (m) +(m, 1) end"
                   "En la primitiva +")
(prueba-mal-tipado "abort exige una cadena"
                   "abort(5)"
                   "En abort: se esperaba string y se encontro int")
(prueba-mal-tipado "campo de registro con otro tipo"
                   (string-append cuenta "new Cuenta { titular = \"A\", saldo = 1 }")
                   "En el campo saldo de new Cuenta: se esperaba ref(int) y se encontro int")
(prueba-mal-tipado "field sobre algo que no es un registro"
                   "field(5, saldo)"
                   "field: se esperaba un registro y se encontro int")
(prueba-mal-tipado "tipo de registro no declarado"
                   "proc (x: Fantasma) x end"
                   "tipo no declarado: Fantasma")
(prueba-mal-tipado "identificador sin ligar"
                   "+(x, 1)"
                   "identificador no ligado: x")

;; Un programa mal tipado no se evalua: ni siquiera se alcanza a reservar la
;; celda del ref que lo precede, asi que el almacen queda como estaba.
(initialize-store!)
(newref 'marca)
(intentar "begin ref(1); +(1, true) end")
(verificar "un programa mal tipado no se evalua"
           (number->string (length the-store))
           "1")
(prueba-mal-tipado "ese programa si se rechaza por tipos"
                   "begin ref(1); +(1, true) end"
                   "type-of")

;;; ==========================================================
;;; Resumen
;;; ==========================================================

(eopl:printf "~%==========================================~%")
(eopl:printf "  pasadas ~s, fallidas ~s~%" pasadas fallidas)
(eopl:printf "==========================================~%")