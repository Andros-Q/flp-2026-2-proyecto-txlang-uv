#lang eopl
;Autores: Andres Felipe Quiceno gil Codigo:2477362
;Yonier Alejandro Vega Rojas Codigo:2477056
;Jhon Fabricio Hurtado Marin Codigo: 2459472
;Juan Esteban Aguirre Castañeda Codigo:2459676

(require "sintaxis.rkt")

;; Clausuras, referencias y conversion de valores a texto.
(define-datatype procval procval?
  (cerradura
    (parametros list?)
    (cuerpo expresion?)
    ;; Se valida al extenderlo al aplicar el procedimiento.
    ;; Asi valores no necesita importar ambiente.
    (ambiente (lambda (amb) #t))))

;; los campos guardan pares de nombre y valor
(define-datatype registro-val registro-val?
  (un-registro
    (nombre symbol?)
    (campos (list-of pair?))))

(define entero-txl?
  (lambda (v) (and (integer? v) (exact? v))))

(define flotante-txl?
  (lambda (v) (and (real? v) (inexact? v))))

(define numero-txl?
  (lambda (v) (or (entero-txl? v) (flotante-txl? v))))

;; Convierte el valor que devuelve value-of en el texto que imprime correr.
;; Las cadenas y los caracteres se escriben con sus comillas, igual que en el
;; programa. Las referencias y los procedimientos no tienen literal propio,
;; por eso se escriben entre < >. Los demas valores (numeros, booleanos y
;; unit) usan la misma conversion que las primitivas.
(define valor->texto
  (lambda (v)
    (cond
      ((string? v) (string-append "\"" v "\""))
      ((char? v) (string-append "'" (string v) "'"))
      ((referencia-interprete? v)
       (string-append "<ref " (number->string (ubicacion-referencia v)) ">"))
      ((procval? v) "<procedimiento>")
      ((registro-val? v)
       (cases registro-val v
         (un-registro (nombre campos)
           (string-append "<registro " (symbol->string nombre) ">"))))
      (else (valor-interprete-a-texto v)))))

;; Convierte valores del lenguaje a texto para las primitivas.
(define valor-interprete-a-texto
  (lambda (valor)
    (cond
      ((number? valor) (number->string valor))
      ((string? valor) valor)
      ((char? valor) (string valor))
      ((boolean? valor)
       (if valor "true" "false"))
      ((eq? valor 'unit) "unit")
      (else
       (eopl:error 'value-of
                   "No se puede convertir el valor: ~s"
                   valor)))))

;; Representacion de las referencias del lenguaje.
;; La ubicacion real se guarda en el TAD almacen.
(define referencia-interprete?
  (lambda (valor)
    (and (list? valor)
         (= (length valor) 2)
         (eq? (car valor) 'referencia)
         (integer? (cadr valor)))))

;; Obtiene la ubicacion de una referencia.
(define ubicacion-referencia
  (lambda (valor)
    (if (referencia-interprete? valor)
        (cadr valor)
        (eopl:error 'value-of
                    "Se esperaba una referencia y se recibio: ~s"
                    valor))))

(provide (all-defined-out))
