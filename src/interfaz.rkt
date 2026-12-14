#lang eopl
;Autores: Andres Felipe Quiceno gil Codigo:2477362
;Yonier Alejandro Vega Rojas Codigo:2477056
;Jhon Fabricio Hurtado Marin Codigo: 2459472
;Juan Esteban Aguirre Castañeda Codigo:2459676

(require "sintaxis.rkt"
         "ambiente.rkt"
         "almacen.rkt"
         "valores.rkt"
         "tipos.rkt"
         "interprete.rkt")

;; Tipo del programa, escrito como texto: "int", "ref(bool)", "(int -> int)".
(define tipo-del-programa
  (lambda (texto)
    (let ((pgm (scan&parse texto)))
      (cases programa pgm
        (un-programa (declaraciones cuerpo)
          (tabla-de-registros declaraciones)
          (tipo->texto (tipo-de-programa pgm)))))))

(define verificar-nombres-distintos
  (lambda (nombres contexto)
    (cond
      ((null? nombres) #t)
      ((memq (car nombres) (cdr nombres))
       (eopl:error 'record "nombre repetido en ~a: ~s" contexto (car nombres)))
      (else
       (verificar-nombres-distintos (cdr nombres) contexto)))))

;; cada entrada guarda el nombre del registro y los pares campo y tipo
(define tabla-de-registros
  (lambda (declaraciones)
    (let ((tabla
           (map (lambda (declaracion)
                  (cases decl-registro declaracion
                    (decl-program (nombre campos)
                      (let ((entradas
                             (map (lambda (campo)
                                    (cases campo-register campo
                                      (un-campo (id tipo) (cons id tipo))))
                                  campos)))
                        (verificar-nombres-distintos (map car entradas) nombre)
                        (cons nombre entradas)))))
                declaraciones)))
      (verificar-nombres-distintos (map car tabla) 'declaraciones)
      tabla)))

(define interpretar
  (lambda (texto)
    (let ((pgm (scan&parse texto)))
      (cases programa pgm
        (un-programa (declaraciones cuerpo)
          (let ((tabla (tabla-de-registros declaraciones)))
            (chequear-programa pgm)
            (initialize-store!)
            (value-of cuerpo (ambiente-con-registros tabla))))))))

;; Lo que usan las baterías: un texto de TxLang-UV y el valor como texto.
(define correr
  (lambda (texto) (valor->texto (interpretar texto))))

(provide (all-defined-out))