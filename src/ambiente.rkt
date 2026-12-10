#lang eopl
;Autores: Andres Felipe Quiceno gil Codigo:2477362
;Yonier Alejandro Vega Rojas Codigo:2477056
;Jhon Fabricio Hurtado Marin Codigo: 2459472
;Juan Esteban Aguirre Castañeda Codigo:2459676

(require "sintaxis.rkt"
         "valores.rkt")

;; Liga identificadores a valores. Su interfaz va aparte de la del almacén.

;;Creacion de datatype de ambiente con su variante de ambiente extendido y otra variante de ambiente recursivo
(define-datatype  ambiente ambiente?
  (ambiente-vacio)
  (ambiente-con-registros (tabla list?))
  (ambiente-extendido (ids (list-of symbol?))
                      (valores list?)
                      (env-old ambiente?))
  (ambiente-recursivo
           (proc-names (list-of symbol?))
           (idss list?)
           (bodies (list-of expresion?))
           (env-old ambiente?))
  )

;; apply-env : ambiente x symbol -> valor
;; Busca el identificador en el ambiente, respetando el shadowing de las
;; ligaduras más recientes, y levanta eopl:error si no está ligado.
(define apply-env
  (lambda (env id)
    (cases ambiente env
      (ambiente-vacio ()
        (eopl:error 'apply-env
                    "No se encontro el identificador: ~s"
                    id))
      (ambiente-con-registros (tabla)
        (apply-env (ambiente-vacio) id))
      (ambiente-extendido (ids valores env-old)
        (letrec
            ((buscar-listas
              (lambda (id ids valores)
                (cond
                  ((null? ids) ;;Si la lista de id's es nula se ejecuta de nuevo la funcion apply-env pero con el ambiente anterior 
                   (apply-env env-old id))
                  ((eq? (car ids) id) ;;para saber si algun id de la lista coincide con el id del valor que el interprete necesita buscar y poder devolver un valor
                   (car valores))
                  (else            ;;Recorre ambas listas recursivamente hasta encontrar el valor de lo contrario devuelve error de que no se encontro         
                   (buscar-listas id (cdr ids) (cdr valores)))))))
          (buscar-listas id ids valores);;Llama ala funcion auxiliar para saber si ese id esta ligado a un valor
          ))
      (ambiente-recursivo (proc-names idss bodies env-old)
        (letrec
            ((buscar-procname
              (lambda (proc-names idss bodies currently-env)
                (cond
                  ((null? proc-names)
                   (apply-env env-old id))
                  ((eq? (car proc-names) id);;Si el nombre del procedimiento coincide con el que se esta buscando se devuelve una clausula con lista de id, body en AST y ambiente actual
                   (cerradura (car idss) (car bodies)
                              currently-env))
                  (else            ;;Se recorren las listas de procnames,de identificadores y de los cuerpos         
                   (buscar-procname (cdr proc-names)
                                    (cdr idss)
                                    (cdr bodies)
                                    currently-env))))))
          (buscar-procname proc-names idss bodies env) ;;Llamo funcion auxiliar
          )
        ))))

;; busca la declaracion en el ambiente inicial del programa
(define buscar-declaracion-registro
  (lambda (amb nombre)
    (cases ambiente amb
      (ambiente-vacio () #f)
      (ambiente-con-registros (tabla) (assq nombre tabla))
      (ambiente-extendido (ids valores anterior)
        (buscar-declaracion-registro anterior nombre))
      (ambiente-recursivo (nombres parametros cuerpos anterior)
        (buscar-declaracion-registro anterior nombre)))))

(provide (all-defined-out))
