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

;; Cada transaccion guarda la longitud inicial del almacen y una lista de
;; pares (ubicacion . valor-anterior), con una entrada por ubicacion.
(define historial-transacciones '())

;; Inicializa el almacen vacio.
(define initialize-store!
  (lambda ()
    (begin
      (set! the-store '())
      (set! historial-transacciones '()))))

;; Inicia un nivel de transaccion.
(define begin-transaction!
  (lambda ()
    (set! historial-transacciones
          (cons (cons (length the-store) '())
                historial-transacciones))
    'unit))

;; Indica si hay algun bloque atomic activo.
(define transaction-active?
  (lambda ()
    (not (null? historial-transacciones))))

;; Incorpora al diario padre los valores anteriores que aun no tenga.
(define combinar-historiales
  (lambda (historial-hijo historial-padre)
    (if (null? historial-hijo)
        historial-padre
        (let ((entrada (car historial-hijo)))
          (if (assq (car entrada) historial-padre)
              (combinar-historiales (cdr historial-hijo) historial-padre)
              (combinar-historiales
               (cdr historial-hijo)
               (cons entrada historial-padre)))))))

;; Confirma el nivel actual; una transaccion hija conserva su historial
;; dentro del padre para que este aun pueda revertirlo.
(define commit-transaction!
  (lambda ()
    (if (null? historial-transacciones)
        (eopl:error 'commit-transaction! "no hay una transaccion activa")
        (let ((hijo (car historial-transacciones))
              (padres (cdr historial-transacciones)))
          (begin
            (set! historial-transacciones
                  (if (null? padres)
                      '()
                      (cons
                       (cons (caar padres)
                             (combinar-historiales (cdr hijo) (cdar padres)))
                       (cdr padres))))
            'unit)))))

;; Recorta una lista a la cantidad de elementos indicada.
(define primeros-elementos
  (lambda (lista cantidad)
    (if (= cantidad 0)
        '()
        (cons (car lista)
              (primeros-elementos (cdr lista) (- cantidad 1))))))

;; Revierte las escrituras del nivel actual y elimina las celdas que creo.
(define rollback-transaction!
  (lambda ()
    (if (null? historial-transacciones)
        (eopl:error 'rollback-transaction! "no hay una transaccion activa")
        (let ((actual (car historial-transacciones)))
          (begin
            (set! the-store
                  (let restaurar ((historial (cdr actual))
                                  (almacen the-store))
                    (if (null? historial)
                        (primeros-elementos almacen (car actual))
                        (restaurar
                         (cdr historial)
                         (reemplazar-posicion almacen
                                              (caar historial)
                                              (cdar historial))))))
            (set! historial-transacciones (cdr historial-transacciones))
            'unit)))))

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
          (if (and (not (null? historial-transacciones))
                   (not (assq ubicacion
                              (cdar historial-transacciones))))
              (set! historial-transacciones
                    (cons
                     (cons (caar historial-transacciones)
                           (cons (cons ubicacion (deref ubicacion))
                                 (cdar historial-transacciones)))
                     (cdr historial-transacciones)))
              'unit)
          (set! the-store
                (reemplazar-posicion
                 the-store ubicacion nuevo-valor))
          'unit)
        (eopl:error 'setref!
                    "ubicacion invalida: ~s"
                    ubicacion))))

(provide (all-defined-out))
