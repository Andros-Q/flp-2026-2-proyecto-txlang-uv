#lang eopl
;Autores: Andres Felipe Quiceno gil Codigo:2477362
;Yonier Alejandro Vega Rojas Codigo:2477056
;Jhon Fabricio Hurtado Marin Codigo: 2459472
;Juan Esteban Aguirre Castañeda Codigo:2459676

(require (only-in racket/base remq with-handlers raise)
         "sintaxis.rkt"
         "ambiente.rkt"
         "almacen.rkt"
         "valores.rkt")

;; Obtiene el contenido de una cadena quitando las comillas externas.
(define quitar-comillas
  (lambda (texto)
    (if (and (>= (string-length texto) 2)
             (char=? (string-ref texto 0) #\")
             (char=? (string-ref texto (- (string-length texto) 1)) #\"))
        (substring texto 1 (- (string-length texto) 1))
        texto)))

;; Obtiene el contenido de un caracter quitando las comillas simples.
(define quitar-comillas-caracter
  (lambda (texto)
    (if (and (>= (string-length texto) 2)
             (char=? (string-ref texto 0) #\')
             (char=? (string-ref texto (- (string-length texto) 1)) #\'))
        (substring texto 1 (- (string-length texto) 1))
        texto)))

;; Comprueba que un valor sea booleano.
(define comprobar-booleano
  (lambda (valor expresion)
    (if (boolean? valor)
        valor
        (eopl:error 'value-of
                    "Se esperaba un booleano en: ~s"
                    expresion))))

;; Comprueba la cantidad de argumentos de una primitiva.
(define comprobar-argumentos
  (lambda (args cantidad nombre)
    (if (= (length args) cantidad)
        args
        (eopl:error 'value-of
                    "La primitiva ~s necesita ~s argumentos"
                    nombre cantidad))))

(define comprobar-numeros
  (lambda (args nombre)
    (if (and (numero-txl? (car args)) (numero-txl? (cadr args)))
        args
        (eopl:error 'value-of
                    "La primitiva ~s necesita dos numeros y recibio: ~s y ~s"
                    nombre (car args) (cadr args)))))

(define comprobar-enteros
  (lambda (args nombre)
    (if (and (entero-txl? (car args)) (entero-txl? (cadr args)))
        args
        (eopl:error 'value-of
                    "La primitiva ~s solo acepta enteros y recibio: ~s y ~s"
                    nombre (car args) (cadr args)))))

(define valor-a-imprimir
  (lambda (v)
    (if (or (referencia-interprete? v) (procval? v) (registro-val? v))
        (valor->texto v)
        (valor-interprete-a-texto v))))

;; Obtiene el nombre de un parametro.
(define nombre-parametro
  (lambda (param)
    (cases parametro param
      (un-parametro (nombre tipo)
        nombre))))

;; Obtiene el nombre de una ligadura.
(define nombre-ligadura
  (lambda (lig)
    (cases ligadura lig
      (ligadura-exp (nombre exp)
        nombre))))

;; Evalua las expresiones de las ligaduras en el ambiente exterior.
;; Las ligaduras de un mismo let no se ven entre si.
(define valores-ligaduras
  (lambda (ligaduras amb)
    (if (null? ligaduras)
        '()
        (cases ligadura (car ligaduras)
          (ligadura-exp (nombre exp)
            (cons (value-of exp amb)
                  (valores-ligaduras (cdr ligaduras) amb)))))))

;; Evalua las expresiones de una secuencia y devuelve la ultima.
(define evaluar-secuencia
  (lambda (primera resto amb)
    (if (null? resto)
        (value-of primera amb)
        (begin
          (value-of primera amb)
          (evaluar-secuencia (car resto) (cdr resto) amb)))))

;; Evalua las condiciones elif hasta encontrar una verdadera.
(define evaluar-elif
  (lambda (condiciones cuerpos sino amb)
    (if (null? condiciones)
        (value-of sino amb)
        (let ((resultado (comprobar-booleano
                          (value-of (car condiciones) amb)
                          (car condiciones))))
          (if resultado
              (value-of (car cuerpos) amb)
              (evaluar-elif (cdr condiciones)
                            (cdr cuerpos)
                            sino
                            amb))))))

;; Ejecuta el ciclo mientras su condicion sea verdadera.
(define evaluar-while
  (lambda (condicion cuerpo amb)
    (let ((resultado (comprobar-booleano
                      (value-of condicion amb)
                      condicion)))
      (if resultado
          (begin
            (value-of cuerpo amb)
            (evaluar-while condicion cuerpo amb))
          'unit))))

;; Evalua las primitivas del lenguaje.
(define evaluar-primitiva
  (lambda (prim args)
    (cases primitiva prim

      ;; Primitivas aritmeticas
      (sum-prim ()
        (comprobar-argumentos args 2 '+)
        (comprobar-numeros args '+)
        (+ (car args) (cadr args)))

      (minus-prim ()
        (comprobar-argumentos args 2 '-)
        (comprobar-numeros args '-)
        (- (car args) (cadr args)))

      (mult-prim ()
        (comprobar-argumentos args 2 '*)
        (comprobar-numeros args '*)
        (* (car args) (cadr args)))

      (div-prim ()
        (comprobar-argumentos args 2 '/)
        (comprobar-numeros args '/)
        (if (zero? (cadr args))
            (eopl:error 'value-of "Division por cero")
            (if (and (entero-txl? (car args))
                     (entero-txl? (cadr args)))
                (quotient (car args) (cadr args))
                (/ (car args) (cadr args)))))

      (mod-prim ()
        (comprobar-argumentos args 2 '%)
        (comprobar-enteros args '%)
        (if (zero? (cadr args))
            (eopl:error 'value-of "Division por cero")
            (remainder (car args) (cadr args))))

      ;; Primitivas relacionales
      (mayor-prim ()
        (comprobar-argumentos args 2 '>)
        (comprobar-numeros args '>)
        (> (car args) (cadr args)))

      (menor-prim ()
        (comprobar-argumentos args 2 '<)
        (comprobar-numeros args '<)
        (< (car args) (cadr args)))

      (mayorigual-prim ()
        (comprobar-argumentos args 2 '>=)
        (comprobar-numeros args '>=)
        (>= (car args) (cadr args)))

      (menorigual-prim ()
        (comprobar-argumentos args 2 '<=)
        (comprobar-numeros args '<=)
        (<= (car args) (cadr args)))

      (igual-prim ()
        (comprobar-argumentos args 2 '==)
        (equal? (car args) (cadr args)))

      (no-es-igual-prim ()
        (comprobar-argumentos args 2 '!=)
        (not (equal? (car args) (cadr args))))

      ;; Primitivas booleanas
      (and-prim ()
        (comprobar-argumentos args 2 'and)
        (and (comprobar-booleano (car args) 'and)
             (comprobar-booleano (cadr args) 'and)))

      (or-prim ()
        (comprobar-argumentos args 2 'or)
        (or (comprobar-booleano (car args) 'or)
            (comprobar-booleano (cadr args) 'or)))

      (not-prim ()
        (comprobar-argumentos args 1 'not)
        (not (comprobar-booleano (car args) 'not)))

      ;; Primitivas para cadenas
      (concat-prim ()
        (comprobar-argumentos args 2 'concat)
        (if (and (string? (car args))
                 (string? (cadr args)))
            (string-append (car args) (cadr args))
            (eopl:error 'value-of
                        "concat necesita dos cadenas")))

      (length-prim ()
        (comprobar-argumentos args 1 'length)
        (if (string? (car args))
            (string-length (car args))
            (eopl:error 'value-of
                        "length necesita una cadena")))

      ;; Primitivas de conversion
      (to-string-prim ()
        (comprobar-argumentos args 1 'to-string)
        (valor-interprete-a-texto (car args)))

      (to-number-prim ()
        (comprobar-argumentos args 1 'to-number)
        (if (string? (car args))
            (let ((numero (string->number (car args))))
              (if numero
                  numero
                  (eopl:error 'value-of
                              "La cadena no representa un numero: ~s"
                              (car args))))
            (eopl:error 'value-of
                        "to-number necesita una cadena")))

      ;; Primitiva de output
      (print-prim ()
        (comprobar-argumentos args 1 'print)
        (display (valor-a-imprimir (car args)))
        (newline)
        'unit))))

;; Evalua una aplicacion de procedimiento.
(define aplicar-procedimiento
  (lambda (procedimiento argumentos)
    (if (procval? procedimiento)
        (cases procval procedimiento
          (cerradura (parametros cuerpo ambiente-guardado)
            (if (= (length parametros) (length argumentos))
                (let ((nombres (map nombre-parametro parametros)))
                  (value-of cuerpo
                            (ambiente-extendido
                             nombres
                             argumentos
                             ambiente-guardado)))
                (eopl:error 'value-of
                            "Cantidad incorrecta de argumentos"))))
        (eopl:error 'value-of
                    "Se intento aplicar un valor que no es procedimiento: ~s"
                    procedimiento))))

;; quita de la lista cada campo encontrado; los que queden son faltantes
(define validar-campos-registro
  (lambda (nombre recibidos declarados)
    (let recorrer ((pendientes declarados) (campos recibidos))
      (cond
        ((null? campos)
         (if (null? pendientes)
             #t
             (eopl:error 'new "falta el campo ~s en ~s"
                         (car pendientes) nombre)))
        ((memq (car campos) pendientes)
         (recorrer (remq (car campos) pendientes) (cdr campos)))
        ((memq (car campos) declarados)
         (eopl:error 'new "campo repetido ~s en ~s" (car campos) nombre))
        (else
         (eopl:error 'new "campo no declarado ~s en ~s" (car campos) nombre))))))

(define construir-registro
  (lambda (nombre campos amb)
    (let ((declaracion (buscar-declaracion-registro amb nombre)))
      (if declaracion
          (let ((nombres (map nombre-ligadura campos)))
            (validar-campos-registro nombre nombres (map car (cdr declaracion)))
            (un-registro nombre (map cons nombres (valores-ligaduras campos amb))))
          (eopl:error 'new "registro no declarado: ~s" nombre)))))

(define leer-campo-registro
  (lambda (valor campo)
    (if (registro-val? valor)
        (cases registro-val valor
          (un-registro (nombre campos)
            (let ((entrada (assq campo campos)))
              (if entrada
                  (cdr entrada)
                  (eopl:error 'field "el registro ~s no tiene el campo ~s"
                              nombre campo)))))
        (eopl:error 'field "se esperaba un registro y se recibio: ~s" valor))))

;; Reconoce el valor interno que transporta un abort hasta el atomic mas
;; cercano. Los demas errores de Racket se propagan despues de revertir.
(define aborto-txlang?
  (lambda (valor)
    (and (list? valor)
         (= (length valor) 2)
         (eq? (car valor) 'txlang-abort))))

(define value-of
  (lambda (exp amb)
    (cases expresion exp

      ;; Literales
      (int-exp (n) n)
      (float-exp (n) n)
      (string-exp (s) (quitar-comillas s))
      (char-exp (s)
        (let ((contenido (quitar-comillas-caracter s)))
          (if (= (string-length contenido) 1)
              (string-ref contenido 0)
              (eopl:error 'value-of
                          "Caracter invalido: ~s"
                          s))))
      (true-exp () #t)
      (false-exp () #f)
      (unit-exp () 'unit)

      ;; Variables
      (identificador-exp (id)
        (apply-env amb id))

      ;; Ligaduras locales
      (let-exp (ligaduras cuerpo)
        (let ((nombres (map nombre-ligadura ligaduras))
              (valores (valores-ligaduras ligaduras amb)))
          (value-of cuerpo
                    (ambiente-extendido nombres valores amb))))

      ;; Referencias
      (ref-exp (expresion)
        (list 'referencia
              (newref (value-of expresion amb))))

      (deref-exp (expresion)
        (deref
         (ubicacion-referencia
          (value-of expresion amb))))

      (set-exp (izquierda derecha)
        (let ((referencia (value-of izquierda amb))
              (nuevo-valor (value-of derecha amb)))
          (setref! (ubicacion-referencia referencia)
                   nuevo-valor)
          'unit))

      ;; Secuencia de expresiones
      (begin-exp (primera resto)
        (evaluar-secuencia primera resto amb))

      ;; Condicionales
      (if-exp (prueba entonces elifs elif-cuerpos sino)
        (let ((resultado (comprobar-booleano
                          (value-of prueba amb)
                          prueba)))
          (if resultado
              (value-of entonces amb)
              (evaluar-elif elifs elif-cuerpos sino amb))))

      ;; Ciclos
      (while-exp (condicion cuerpo)
        (evaluar-while condicion cuerpo amb))

      ;; Primitivas
      (prim-exp (prim args)
        (evaluar-primitiva
         prim
         (map (lambda (arg)
                (value-of arg amb))
              args)))

      ;; Procedimientos y clausuras
      (proc-exp (parametros cuerpo)
        (cerradura parametros cuerpo amb))

      ;; Aplicacion de procedimientos
      (apply-exp (operador args)
        (let ((procedimiento (value-of operador amb))
              (argumentos
               (map (lambda (arg)
                      (value-of arg amb))
                    args)))
          (aplicar-procedimiento procedimiento argumentos)))

      ;; Recursion mediante letrec
      (letrec-exp (tipos nombres parametros cuerpos cuerpo)
        (let ((ambiente-rec
               (ambiente-recursivo
                nombres
                parametros
                cuerpos
                amb)))
          (value-of cuerpo ambiente-rec)))

      (new-exp (nombre campos)
        (construir-registro nombre campos amb))

      (field-exp (registro campo)
        (leer-campo-registro (value-of registro amb) campo))

      (atomic-exp (cuerpo identificador manejador)
        (begin
          (begin-transaction!)
          (with-handlers
              (((lambda (error) #t)
                (lambda (error)
                  (rollback-transaction!)
                  (if (aborto-txlang? error)
                      (value-of manejador
                                (ambiente-extendido
                                 (list identificador)
                                 (list (cadr error))
                                 amb))
                      (raise error)))))
            (let ((resultado (value-of cuerpo amb)))
              (begin
                (commit-transaction!)
                resultado)))))

      (abort-exp (expresion)
        (if (transaction-active?)
            (raise (list 'txlang-abort (value-of expresion amb)))
            (eopl:error 'abort "no hay un atomic activo")))

      (else
       (eopl:error 'value-of
                   "Esta expresion no pertenece al alcance de la primera entrega: ~s"
                   exp)))))

(provide (all-defined-out))
