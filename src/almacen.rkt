#lang eopl
;Autores: Andres Felipe Quiceno gil Codigo:2477362
;Yonier Alejandro Vega Rojas Codigo:2477056
;Jhon Fabricio Hurtado Marin Codigo: 2459472
;Juan Esteban Aguirre Castañeda Codigo:2459676

;; El almacen se representa mediante una lista.
;; Cada posicion de la lista representa una ubicacion.
;;
;; Ejemplo:
;;   Ubicacion 0 -> primer elemento
;;   Ubicacion 1 -> segundo elemento
;;   Ubicacion 2 -> tercer elemento
;;
;; En esta primera entrega las modificaciones son definitivas.
;; En la segunda entrega se ampliara para soportar transacciones.

(define the-store '())

;; Inicializa el almacen vacio.
(define initialize-store!
  (lambda ()
    (set! the-store '())))

;; Comprueba que una ubicacion exista en el almacen.
(define referencia-valida?
  (lambda (ubicacion)
    (and (integer? ubicacion)
         (>= ubicacion 0)
         (< ubicacion (length the-store)))))

;; Reserva una nueva celda y devuelve su ubicacion.
(define newref
  (lambda (valor)
    (let ((ubicacion (length the-store)))
      (begin
        (set! the-store (append the-store (list valor)))
        ubicacion))))

;; Consulta el contenido de una ubicacion.
(define deref
  (lambda (ubicacion)
    (if (referencia-valida? ubicacion)
        (list-ref the-store ubicacion)
        (eopl:error 'deref
                    "ubicacion invalida: ~s"
                    ubicacion))))

;; Funcion auxiliar que reemplaza un elemento de una lista.
(define reemplazar-posicion
  (lambda (lista posicion nuevo-valor)
    (cond
      ((null? lista)
       (eopl:error 'reemplazar-posicion
                   "posicion inexistente: ~s"
                   posicion))
      ((= posicion 0)
       (cons nuevo-valor (cdr lista)))
      (else
       (cons (car lista)
             (reemplazar-posicion
              (cdr lista)
              (- posicion 1)
              nuevo-valor))))))

;; Modifica el contenido de una ubicacion existente.
(define setref!
  (lambda (ubicacion nuevo-valor)
    (if (referencia-valida? ubicacion)
        (begin
          (set! the-store
                (reemplazar-posicion
                 the-store ubicacion nuevo-valor))
          'unit)
        (eopl:error 'setref!
                    "ubicacion invalida: ~s"
                    ubicacion))))

(provide (all-defined-out))
