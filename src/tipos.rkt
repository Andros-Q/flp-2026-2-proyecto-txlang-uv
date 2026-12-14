#lang eopl
;Autores: Andres Felipe Quiceno gil Codigo:2477362
;Yonier Alejandro Vega Rojas Codigo:2477056
;Jhon Fabricio Hurtado Marin Codigo: 2459472
;Juan Esteban Aguirre Castañeda Codigo:2459676

(require "sintaxis.rkt"
         "unparse.rkt")

;; Chequeador de tipos de TxLang-UV (EOPL 7.3).
;;
;; Recorre el arbol de sintaxis abstracta, le asigna un tipo a cada expresion
;; y reporta el primer error con el tipo que esperaba y el que encontro.
;; Trabaja con un ambiente de tipos (identificador -> tipo) y con la tabla de
;; registros declarados; nunca consulta el almacen: es estatico.
;;
;; Los tipos del chequeador son los mismos del arbol (datatype tipo). Hay un
;; unico tipo extra, interno: tipo-abort, el de abort(E). Como de esa
;; expresion no se regresa, es compatible con cualquier tipo esperado.

;;; ==========================================================
;;; Tipo de abort y compatibilidad de tipos
;;; ==========================================================

;; El nombre <abort> no lo puede escribir un programa (el scanner no lo
;; reconoce como identificador), asi que no choca con un registro.
(define tipo-abort (type-identificador '<abort>))

(define tipo-abort?
  (lambda (t)
    (cases tipo t
      (type-identificador (nombre) (eq? nombre '<abort>))
      (else #f))))

(define tipo->texto
  (lambda (t) (unparse-tipo t)))

;; Igualdad estructural de tipos; tipo-abort concuerda con todo, tambien
;; dentro de ref(...) y de los tipos de procedimiento.
(define tipos-compatibles?
  (lambda (a b)
    (cond
      ((tipo-abort? a) #t)
      ((tipo-abort? b) #t)
      (else
       (cases tipo a
         (type-ref (interno-a)
           (cases tipo b
             (type-ref (interno-b) (tipos-compatibles? interno-a interno-b))
             (else #f)))
         (type-tipo (args-a retorno-a)
           (cases tipo b
             (type-tipo (args-b retorno-b)
               (and (= (length args-a) (length args-b))
                    (listas-compatibles? args-a args-b)
                    (tipos-compatibles? retorno-a retorno-b)))
             (else #f)))
         (else (string=? (tipo->texto a) (tipo->texto b))))))))

(define listas-compatibles?
  (lambda (as bs)
    (cond
      ((null? as) #t)
      ((tipos-compatibles? (car as) (car bs))
       (listas-compatibles? (cdr as) (cdr bs)))
      (else #f))))

;; El mas informativo de dos tipos compatibles.
(define tipo-mas-preciso
  (lambda (a b)
    (if (tipo-abort? a) b a)))

;;; ==========================================================
;;; Errores
;;; ==========================================================

;; esperado es un tipo o un texto que lo describe ("int o float").
(define falla-tipo
  (lambda (contexto esperado encontrado)
    (eopl:error 'type-of "~a: se esperaba ~a y se encontro ~a"
                contexto
                (if (string? esperado) esperado (tipo->texto esperado))
                (tipo->texto encontrado))))

;; Exige que el tipo encontrado sea compatible con el esperado.
(define exigir-tipo
  (lambda (esperado encontrado contexto)
    (if (tipos-compatibles? esperado encontrado)
        #t
        (falla-tipo contexto esperado encontrado))))

;; Une dos tipos que deben coincidir (ramas de un if, cuerpo y manejador...).
(define unir-tipos
  (lambda (esperado encontrado contexto)
    (exigir-tipo esperado encontrado contexto)
    (tipo-mas-preciso esperado encontrado)))

;;; ==========================================================
;;; Ambiente de tipos: identificador -> tipo
;;; ==========================================================

(define ambiente-tipos-vacio (lambda () '()))

(define extender-tipos
  (lambda (nombres tipos amb)
    (append (map cons nombres tipos) amb)))

(define buscar-tipo
  (lambda (amb id)
    (let ((entrada (assq id amb)))
      (if entrada
          (cdr entrada)
          (eopl:error 'type-of "identificador no ligado: ~s" id)))))

;;; ==========================================================
;;; Registros: la tabla guarda (nombre (campo . tipo) ...)
;;; ==========================================================

(define tabla-de-tipos-de-registros
  (lambda (declaraciones)
    (map (lambda (declaracion)
           (cases decl-registro declaracion
             (decl-program (nombre campos)
               (cons nombre
                     (map (lambda (campo)
                            (cases campo-register campo
                              (un-campo (id t) (cons id t))))
                          campos)))))
         declaraciones)))

;; Todo identificador usado como tipo debe ser un registro declarado.
(define validar-tipo
  (lambda (t tabla)
    (cases tipo t
      (type-ref (interno) (validar-tipo interno tabla))
      (type-tipo (args retorno)
        (validar-tipos args tabla)
        (validar-tipo retorno tabla))
      (type-identificador (nombre)
        (if (or (tipo-abort? t) (assq nombre tabla))
            #t
            (eopl:error 'type-of "tipo no declarado: ~s" nombre)))
      (else #t))))

(define validar-tipos
  (lambda (tipos tabla)
    (if (null? tipos)
        #t
        (begin (validar-tipo (car tipos) tabla)
               (validar-tipos (cdr tipos) tabla)))))

(define nombre-de-parametro
  (lambda (p) (cases parametro p (un-parametro (nombre t) nombre))))

(define tipo-de-parametro
  (lambda (p) (cases parametro p (un-parametro (nombre t) t))))

(define nombre-de-ligadura
  (lambda (l) (cases ligadura l (ligadura-exp (nombre e) nombre))))

(define expresion-de-ligadura
  (lambda (l) (cases ligadura l (ligadura-exp (nombre e) e))))

;;; ==========================================================
;;; Programa
;;; ==========================================================

;; tipo-de-programa : programa -> tipo
(define tipo-de-programa
  (lambda (pgm)
    (cases programa pgm
      (un-programa (declaraciones cuerpo)
        (let ((tabla (tabla-de-tipos-de-registros declaraciones)))
          (validar-campos-declarados tabla)
          (type-of cuerpo (ambiente-tipos-vacio) tabla))))))

;; los tipos de los campos declarados tambien deben existir
(define validar-campos-declarados
  (lambda (tabla)
    (if (null? tabla)
        #t
        (begin (validar-tipos (map cdr (cdr (car tabla))) tabla)
               (validar-campos-declarados (cdr tabla))))))

;; Recibe el programa y lo devuelve si esta bien tipado; si no, aborta con
;; eopl:error antes de que se evalue.
(define chequear-programa
  (lambda (pgm)
    (begin (tipo-de-programa pgm)
           pgm)))

;;; ==========================================================
;;; Reglas de tipo de las expresiones
;;; ==========================================================

(define types-of
  (lambda (exps tenv tabla)
    (map (lambda (e) (type-of e tenv tabla)) exps)))

(define type-of
  (lambda (exp tenv tabla)
    (cases expresion exp

      ;; Literales
      (int-exp (n) (type-int))
      (float-exp (n) (type-float))
      (string-exp (s) (type-string))
      (char-exp (c) (type-char))
      (true-exp () (type-bool))
      (false-exp () (type-bool))
      (unit-exp () (type-unit))

      ;; Variables: se busca en el ambiente de tipos
      (identificador-exp (id) (buscar-tipo tenv id))

      ;; let: las ligaduras se chequean en el ambiente exterior
      (let-exp (ligaduras cuerpo)
        (let ((tipos (types-of (map expresion-de-ligadura ligaduras) tenv tabla)))
          (type-of cuerpo
                   (extender-tipos (map nombre-de-ligadura ligaduras) tipos tenv)
                   tabla)))

      ;; Referencias
      (ref-exp (e) (type-ref (type-of e tenv tabla)))

      (deref-exp (e)
        (let ((t (type-of e tenv tabla)))
          (cases tipo t
            (type-ref (interno) interno)
            (else (if (tipo-abort? t)
                      tipo-abort
                      (falla-tipo "En deref" "una referencia ref(T)" t))))))

      (set-exp (izquierda derecha)
        (let ((t-izq (type-of izquierda tenv tabla))
              (t-der (type-of derecha tenv tabla)))
          (cases tipo t-izq
            (type-ref (interno)
              (exigir-tipo interno t-der "En set (valor asignado)")
              (type-unit))
            (else (if (tipo-abort? t-izq)
                      (type-unit)
                      (falla-tipo "En set (lado izquierdo)"
                                  "una referencia ref(T)" t-izq))))))

      ;; Secuencia: el tipo es el de la ultima expresion
      (begin-exp (primera resto)
        (let ((tipos (types-of (cons primera resto) tenv tabla)))
          (ultimo tipos)))

      ;; Condicional: prueba bool y todas las ramas del mismo tipo
      (if-exp (prueba entonces elifs elif-cuerpos sino)
        (begin
          (exigir-tipo (type-bool) (type-of prueba tenv tabla) "En la prueba del if")
          (let ((t-entonces (type-of entonces tenv tabla)))
            (unir-ramas-elif
             elifs elif-cuerpos
             sino t-entonces tenv tabla))))

      ;; Ciclo: condicion bool; el ciclo tiene tipo unit
      (while-exp (condicion cuerpo)
        (begin
          (exigir-tipo (type-bool) (type-of condicion tenv tabla) "En la condicion del while")
          (type-of cuerpo tenv tabla)
          (type-unit)))

      ;; Primitivas
      (prim-exp (prim args)
        (tipo-primitiva prim (types-of args tenv tabla)))

      ;; Procedimientos: (T1, ..., Tn -> T)
      (proc-exp (parametros cuerpo)
        (let ((tipos (map tipo-de-parametro parametros)))
          (validar-tipos tipos tabla)
          (type-tipo tipos
                     (type-of cuerpo
                              (extender-tipos (map nombre-de-parametro parametros)
                                              tipos tenv)
                              tabla))))

      ;; Aplicacion: el operador es un procedimiento y los argumentos
      ;; coinciden uno a uno con los parametros
      (apply-exp (operador args)
        (let ((t-operador (type-of operador tenv tabla))
              (t-args (types-of args tenv tabla)))
          (cases tipo t-operador
            (type-tipo (t-params retorno)
              (if (= (length t-params) (length t-args))
                  (begin (exigir-argumentos t-params t-args 1)
                         retorno)
                  (eopl:error 'type-of
                              "En apply: se esperaban ~s argumentos y se encontraron ~s"
                              (length t-params) (length t-args))))
            (else (if (tipo-abort? t-operador)
                      tipo-abort
                      (falla-tipo "En apply (operador)" "un procedimiento" t-operador))))))

      ;; letrec: el tipo declarado de cada funcion entra al ambiente antes de
      ;; chequear los cuerpos, lo que permite la recursion (y la mutua)
      (letrec-exp (retornos nombres parametros cuerpos cuerpo)
        (let* ((tipos-params (map (lambda (ps) (map tipo-de-parametro ps)) parametros))
               (tipos-fun (map type-tipo tipos-params retornos))
               (tenv-rec (extender-tipos nombres tipos-fun tenv)))
          (validar-tipos retornos tabla)
          (map (lambda (ts) (validar-tipos ts tabla)) tipos-params)
          (chequear-cuerpos-letrec nombres parametros tipos-params retornos cuerpos
                                   tenv-rec tabla)
          (type-of cuerpo tenv-rec tabla)))

      ;; atomic: cuerpo y manejador del mismo tipo; m es una cadena
      (atomic-exp (cuerpo id manejador)
        (let ((t-cuerpo (type-of cuerpo tenv tabla))
              (t-manejador (type-of manejador
                                    (extender-tipos (list id)
                                                    (list (type-string))
                                                    tenv)
                                    tabla)))
          (unir-tipos t-cuerpo t-manejador "En atomic (manejador onfail)")))

      ;; abort: exige una cadena y es compatible con cualquier tipo
      (abort-exp (e)
        (begin
          (exigir-tipo (type-string) (type-of e tenv tabla) "En abort")
          tipo-abort))

      ;; Registros
      (new-exp (nombre campos)
        (tipo-de-new nombre campos tenv tabla))

      (field-exp (registro campo)
        (tipo-de-field (type-of registro tenv tabla) campo tabla)))))

;;; ==========================================================
;;; Auxiliares de las reglas
;;; ==========================================================

(define ultimo
  (lambda (lista)
    (if (null? (cdr lista))
        (car lista)
        (ultimo (cdr lista)))))

;; todas las ramas (then, elif, else) deben tener el mismo tipo
(define unir-ramas-elif
  (lambda (condiciones cuerpos sino t-acumulado tenv tabla)
    (if (null? condiciones)
        (unir-tipos t-acumulado (type-of sino tenv tabla) "En las ramas del if")
        (begin
          (exigir-tipo (type-bool) (type-of (car condiciones) tenv tabla)
                       "En la prueba del elif")
          (unir-ramas-elif
           (cdr condiciones) (cdr cuerpos) sino
           (unir-tipos t-acumulado (type-of (car cuerpos) tenv tabla)
                       "En las ramas del if")
           tenv tabla)))))

(define exigir-argumentos
  (lambda (t-params t-args posicion)
    (if (null? t-params)
        #t
        (begin
          (exigir-tipo (car t-params) (car t-args)
                       (string-append "En el argumento "
                                      (number->string posicion)
                                      " de apply"))
          (exigir-argumentos (cdr t-params) (cdr t-args) (+ posicion 1))))))

;; cada cuerpo se chequea con sus parametros y debe dar el tipo declarado
(define chequear-cuerpos-letrec
  (lambda (nombres parametros tipos-params retornos cuerpos tenv tabla)
    (if (null? nombres)
        #t
        (let ((t-cuerpo
               (type-of (car cuerpos)
                        (extender-tipos (map nombre-de-parametro (car parametros))
                                        (car tipos-params)
                                        tenv)
                        tabla)))
          (exigir-tipo (car retornos) t-cuerpo
                       (string-append "En el cuerpo de la funcion "
                                      (symbol->string (car nombres))))
          (chequear-cuerpos-letrec (cdr nombres) (cdr parametros)
                                   (cdr tipos-params) (cdr retornos)
                                   (cdr cuerpos) tenv tabla)))))

;; new: todos los campos declarados, ninguno sobrante ni repetido, y cada
;; uno con el tipo declarado
(define tipo-de-new
  (lambda (nombre campos tenv tabla)
    (let ((declaracion (assq nombre tabla)))
      (if declaracion
          (let ((declarados (cdr declaracion)))
            (verificar-campos-new nombre (map nombre-de-ligadura campos)
                                  (map car declarados) '())
            (exigir-campos-new nombre campos declarados tenv tabla)
            (type-identificador nombre))
          (eopl:error 'new "registro no declarado: ~s" nombre)))))

(define verificar-campos-new
  (lambda (nombre recibidos pendientes vistos)
    (cond
      ((null? recibidos)
       (if (null? pendientes)
           #t
           (eopl:error 'new "falta el campo ~s en ~s" (car pendientes) nombre)))
      ((memq (car recibidos) vistos)
       (eopl:error 'new "campo repetido ~s en ~s" (car recibidos) nombre))
      ((memq (car recibidos) pendientes)
       (verificar-campos-new nombre (cdr recibidos)
                             (quitar (car recibidos) pendientes)
                             (cons (car recibidos) vistos)))
      (else
       (eopl:error 'new "campo no declarado ~s en ~s" (car recibidos) nombre)))))

(define quitar
  (lambda (x lista)
    (cond
      ((null? lista) '())
      ((eq? x (car lista)) (cdr lista))
      (else (cons (car lista) (quitar x (cdr lista)))))))

(define exigir-campos-new
  (lambda (nombre campos declarados tenv tabla)
    (if (null? campos)
        #t
        (let ((campo (nombre-de-ligadura (car campos))))
          (exigir-tipo (cdr (assq campo declarados))
                       (type-of (expresion-de-ligadura (car campos)) tenv tabla)
                       (string-append "En el campo "
                                      (symbol->string campo)
                                      " de new "
                                      (symbol->string nombre)))
          (exigir-campos-new nombre (cdr campos) declarados tenv tabla)))))

;; field: la expresion debe ser de un registro que declare ese campo
(define tipo-de-field
  (lambda (t-registro campo tabla)
    (cases tipo t-registro
      (type-identificador (nombre)
        (cond
          ((tipo-abort? t-registro) tipo-abort)
          ((assq nombre tabla)
           (let ((entrada (assq campo (cdr (assq nombre tabla)))))
             (if entrada
                 (cdr entrada)
                 (eopl:error 'field "el registro ~s no tiene el campo ~s"
                             nombre campo))))
          (else
           (eopl:error 'field "se esperaba un registro y se encontro ~a"
                       (tipo->texto t-registro)))))
      (else
       (eopl:error 'field "se esperaba un registro y se encontro ~a"
                   (tipo->texto t-registro))))))

;;; ==========================================================
;;; Primitivas
;;; ==========================================================

(define exigir-aridad
  (lambda (prim tipos n)
    (if (= (length tipos) n)
        #t
        (eopl:error 'type-of "La primitiva ~a necesita ~s argumentos y recibio ~s"
                    (unparse-primitiva prim) n (length tipos)))))

(define tipo-numerico?
  (lambda (t)
    (cases tipo t
      (type-int () #t)
      (type-float () #t)
      (else (tipo-abort? t)))))

;; los dos operandos deben ser del mismo tipo numerico; devuelve ese tipo
(define tipo-operandos-numericos
  (lambda (prim tipos)
    (exigir-aridad prim tipos 2)
    (let* ((contexto (string-append "En la primitiva " (unparse-primitiva prim)))
           (unido (unir-tipos (car tipos) (cadr tipos) contexto)))
      (if (tipo-numerico? unido)
          unido
          (falla-tipo contexto "int o float" unido)))))

(define exigir-todos
  (lambda (esperado tipos contexto)
    (if (null? tipos)
        #t
        (begin (exigir-tipo esperado (car tipos) contexto)
               (exigir-todos esperado (cdr tipos) contexto)))))

(define tipo-basico?
  (lambda (t)
    (cases tipo t
      (type-int () #t)
      (type-float () #t)
      (type-bool () #t)
      (type-string () #t)
      (type-char () #t)
      (type-unit () #t)
      (else (tipo-abort? t)))))

(define tipo-primitiva
  (lambda (prim tipos)
    (let ((contexto (string-append "En la primitiva " (unparse-primitiva prim))))
      (cases primitiva prim

        ;; Aritmeticas: mismo tipo numerico, devuelven ese tipo
        (sum-prim () (tipo-operandos-numericos prim tipos))
        (minus-prim () (tipo-operandos-numericos prim tipos))
        (mult-prim () (tipo-operandos-numericos prim tipos))
        (div-prim () (tipo-operandos-numericos prim tipos))

        ;; % solo acepta enteros
        (mod-prim ()
          (exigir-aridad prim tipos 2)
          (exigir-tipo (type-int) (car tipos) contexto)
          (exigir-tipo (type-int) (cadr tipos) contexto)
          (type-int))

        ;; Relacionales de orden: operandos numericos del mismo tipo
        (mayor-prim () (tipo-operandos-numericos prim tipos) (type-bool))
        (menor-prim () (tipo-operandos-numericos prim tipos) (type-bool))
        (mayorigual-prim () (tipo-operandos-numericos prim tipos) (type-bool))
        (menorigual-prim () (tipo-operandos-numericos prim tipos) (type-bool))

        ;; Igualdad: dos operandos del mismo tipo
        (igual-prim ()
          (exigir-aridad prim tipos 2)
          (unir-tipos (car tipos) (cadr tipos) contexto)
          (type-bool))
        (no-es-igual-prim ()
          (exigir-aridad prim tipos 2)
          (unir-tipos (car tipos) (cadr tipos) contexto)
          (type-bool))

        ;; Booleanas
        (and-prim ()
          (exigir-aridad prim tipos 2)
          (exigir-todos (type-bool) tipos contexto)
          (type-bool))
        (or-prim ()
          (exigir-aridad prim tipos 2)
          (exigir-todos (type-bool) tipos contexto)
          (type-bool))
        (not-prim ()
          (exigir-aridad prim tipos 1)
          (exigir-todos (type-bool) tipos contexto)
          (type-bool))

        ;; Cadenas
        (concat-prim ()
          (exigir-aridad prim tipos 2)
          (exigir-todos (type-string) tipos contexto)
          (type-string))
        (length-prim ()
          (exigir-aridad prim tipos 1)
          (exigir-todos (type-string) tipos contexto)
          (type-int))

        ;; Conversion. to-number devuelve int: el tipo real (int o float)
        ;; depende del contenido de la cadena, que el chequeador no ve.
        (to-string-prim ()
          (exigir-aridad prim tipos 1)
          (if (tipo-basico? (car tipos))
              (type-string)
              (falla-tipo contexto
                          "un tipo basico (int, float, bool, string, char o unit)"
                          (car tipos))))
        (to-number-prim ()
          (exigir-aridad prim tipos 1)
          (exigir-todos (type-string) tipos contexto)
          (type-int))

        ;; print acepta cualquier tipo y devuelve unit
        (print-prim ()
          (exigir-aridad prim tipos 1)
          (type-unit))))))

(provide (all-defined-out))