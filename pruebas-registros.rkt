#lang eopl
;Autores: Andres Felipe Quiceno gil Codigo:2477362
;Yonier Alejandro Vega Rojas Codigo:2477056
;Jhon Fabricio Hurtado Marin Codigo: 2459472
;Juan Esteban Aguirre Castañeda Codigo:2459676

(require (only-in rackunit check-equal? check-exn)
         "interprete-txlang.rkt")

(define declaracion "record Cuenta { titular: string, saldo: ref(int) } ")

(define correr-cuenta
  (lambda (cuerpo)
    (correr (string-append declaracion cuerpo))))

(check-equal?
 (correr-cuenta
  "field(new Cuenta { titular = \"Ana\", saldo = ref(300) }, titular)")
 "\"Ana\"")

(check-equal?
 (correr-cuenta
  "let c = new Cuenta { saldo = ref(300), titular = \"Ana\" } in
     begin set field(c, saldo) := 250; deref(field(c, saldo)) end
   end")
 "250")

(check-equal?
 (correr-cuenta
  "letrec Cuenta crear () = new Cuenta { titular = \"Ana\", saldo = ref(300) }
   in field(apply crear(), titular) end")
 "\"Ana\"")

(check-equal? (correr "record Marca { activa: bool } field(new Marca { activa = false }, activa)")
              "false")

(check-exn #rx"new: falta el campo saldo"
           (lambda () (correr-cuenta "new Cuenta { titular = \"Ana\" }")))

(check-exn #rx"new: campo no declarado extra"
           (lambda ()
             (correr-cuenta "new Cuenta { titular = \"Ana\", saldo = ref(300), extra = 1 }")))

(check-exn #rx"new: campo repetido titular"
           (lambda ()
             (correr-cuenta "new Cuenta { titular = \"Ana\", titular = \"Eva\", saldo = ref(300) }")))

(check-exn #rx"field: el registro Cuenta no tiene el campo extra"
           (lambda ()
             (correr-cuenta "field(new Cuenta { titular = \"Ana\", saldo = ref(300) }, extra)")))

(check-exn #rx"new: registro no declarado: Cuenta"
           (lambda () (correr "new Cuenta { titular = \"Ana\", saldo = ref(300) }")))

(check-exn #rx"field: se esperaba un registro"
           (lambda () (correr "field(5, saldo)")))
