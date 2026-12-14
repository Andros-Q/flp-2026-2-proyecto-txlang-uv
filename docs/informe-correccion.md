# Informe de corrección — Proyecto final: TxLang-UV

**Curso:** Fundamentos de Interpretación y Compilación de Lenguajes — Universidad del Valle, Sede Tuluá.

**Integrantes del grupo:**

| Nombre | Código | Correo institucional |
|---|---|---|
| Andres Felipe Quiceno Gil | 2477362 | quiceno.andres@correounivalle.edu.co |
| Yonier Alejandro Vega Rojas | 2477056 | yonier.vega@correounivalle.edu.co |
| Jhon Fabricio Hurtado Marin | 2459472 | hurtado.jhoan@correounivalle.edu.co |
| Juan Esteban Aguirre Castañeda | 2459676 | juan.esteban.aguirre@correounivalle.edu.co |

## 1. Marco formal

La finalidad del intérprete es analizar y ejecutar programas TxLang-UV con alcance léxico, referencias explícitas, registros y transacciones. La fachada [`interprete-txlang.rkt`](../interprete-txlang.rkt) reúne los módulos. El análisis sintáctico construye un árbol; el chequeador lo recorre sin ejecutar el programa y el evaluador lo recorre para producir valores y efectos.

| Notación | Significado |
|---|---|
| $p$, $e$ | Programa o expresión del árbol de sintaxis abstracta (AST). |
| $\rho$ | Ambiente de evaluación: liga identificadores a valores. |
| $\Gamma$ | Ambiente de tipos: liga identificadores a tipos. |
| $\Delta$ | Declaraciones de registros: para cada nombre, asocia sus campos con sus tipos. |
| $\sigma$ | Almacén: lista de valores, indexada por ubicaciones desde cero. |
| $H$ | Pila de transacciones. Cada entrada es $(n,D)$, con longitud inicial $n$ y diario $D$ de valores anteriores. |
| $\Delta;\Gamma\vdash e:T$ | El chequeador asigna el tipo $T$ a $e$. |
| $\langle e,\rho,\sigma,H\rangle\Downarrow\langle v,\sigma',H'\rangle$ | Evaluación normal que devuelve $v$ y deja el estado indicado. También se distinguen aborto, error y divergencia. |

### 1.1 Corrección de programas recursivos

Para una función con precondición $P$ y postcondición $Q$, se comprueba que, si $P(a)$ y la llamada termina con $r$, entonces $Q(a,r)$. Si además termina para toda entrada que satisface $P$, se obtiene corrección total en ese dominio. Cuando la entrada es un árbol o una lista, la prueba separa un caso base y un paso inductivo sobre hijos propios o sobre la cola. Para `value-of`, las llamadas a procedimientos recursivos y las iteraciones se justifican por inducción sobre una **derivación finita de evaluación**, porque la ejecución puede volver a visitar el mismo cuerpo.

### 1.2 Corrección de programas iterativos

Se fija un invariante $I(s)$ del estado. Debe cumplirse al inicio, conservarse tras un paso y, junto con la condición de salida, implicar la postcondición. Para demostrar que el proceso acaba se usa una medida sobre $\mathbb N$ que disminuye estrictamente. Este método se usa para el diario de transacción y para recorrer listas de ramas o campos. Un `while` del lenguaje puede no terminar; su corrección se demuestra para las ejecuciones finitas y su terminación depende de la condición y del cuerpo concretos.

## 2. Funciones analizadas

Los fragmentos muestran las definiciones o las cláusulas relevantes; los enlaces llevan al código completo.

### 2.1 `scan&parse`: léxico, gramática y AST

**Especificación.** `scan&parse : string → programa`. Dado texto que satisface el léxico y la gramática implementados, devuelve un AST con las declaraciones y el cuerpo. El scanner distingue enteros y flotantes con signo opcional, cadenas entre comillas dobles, caracteres entre comillas simples, identificadores y terminales de la gramática. Omite espacios, comentarios `//` hasta el final de la línea y comentarios `#| ... |#`; el contenido de estos últimos no admite `|`.

**Código** ([`src/sintaxis.rkt`](../src/sintaxis.rkt)):

```racket
(sllgen:make-define-datatypes especificacion-lexica especificacion-gramatical)

(define scan&parse
  (sllgen:make-string-parser especificacion-lexica especificacion-gramatical))
```

**Demostración.** En un caso base, un token de entero genera `int-exp`, mientras que un identificador en posición de expresión genera `identificador-exp`. Para una producción compuesta, suponemos que se construyó el AST de cada subexpresión. Sus terminales delimitan los hijos y SLLGEN aplica el constructor de la producción; por ejemplo, `field(e, f)` genera `field-exp` con un hijo para $e$ y el símbolo `f`. `new` distingue construcción de registro y variable con una palabra inicial; `field` evita una producción recursiva por la izquierda para el acceso a campos. `un-programa` reúne la lista de declaraciones y una expresión final. Los ejemplos anotados y sus árboles están en el [informe de AST](informe-ast.md).

**Terminación.** La entrada es finita. El scanner consume caracteres y la gramática no usa recursión izquierda para volver a expandir una producción compuesta sin consumir un terminal. En cada repetición se avanza o se termina con un error. La correspondencia con el enunciado tiene la salvedad de aridad sintáctica descrita en §3.5.

### 2.2 `unparse`: reconstrucción del texto

**Especificación.** `unparse : programa → string`. Para AST obtenidos del parser cuyos literales se pueden representar en su sintaxis, reconstruye un texto que vuelve a producir un árbol estructuralmente igual:

$$
\operatorname{scan\&parse}(\operatorname{unparse}(p))=p.
$$

**Código** ([`src/unparse.rkt`](../src/unparse.rkt)):

```racket
(define unparse
  (lambda (pgm)
    (cases programa pgm
      (un-programa (declaraciones cuerpo)
        (if (null? declaraciones)
            (unparse-expresion cuerpo)
            (string-append
             (unir-textos
              (map (lambda (d)
                     (string-append (unparse-decl-registro d) "\n"))
                   declaraciones)
              "")
             (unparse-expresion cuerpo)))))))
```

**Demostración.** Las hojas emiten su literal, palabra reservada o nombre. En un constructor compuesto se aplica la hipótesis inductiva a cada hijo y se colocan los delimitadores de su producción. Por ejemplo, `unparse-tipo` escribe `ref(`, el tipo interno y `)`; las anotaciones de parámetros, campos y retornos de `letrec` se reconstruyen con ese mismo recorrido. Un programa sin declaraciones emite solo el cuerpo; con declaraciones las emite antes y en el mismo orden. El texto puede cambiar espacios y omitir comentarios porque estos no forman parte del AST.

**Terminación.** Las llamadas recursivas visitan nodos propios o colas de listas finitas. El caso límite de los flotantes para los que `number->string` emite notación científica se documenta en §3.5.

### 2.3 `apply-env`: búsqueda y alcance léxico

**Especificación.** `apply-env : ambiente × símbolo → valor`. Devuelve la primera ligadura del nombre empezando por el marco más cercano. Si no existe, emite un error. En un marco recursivo, un nombre de procedimiento devuelve una clausura que captura ese marco.

**Código** ([`src/ambiente.rkt`](../src/ambiente.rkt), ramas del marco extendido):

```racket
(cond
  ((null? ids) (apply-env env-old id))
  ((eq? (car ids) id) (car valores))
  (else (buscar-listas id (cdr ids) (cdr valores))))
```

**Demostración.** En el ambiente vacío, o en su base de declaraciones sin ligaduras de variables, la búsqueda falla. En un marco extendido, si la cabeza coincide, su valor es el de la ligadura más cercana; si no coincide, se busca por inducción en la cola. Al agotar el marco se repite la búsqueda en el padre. La rama recursiva busca en listas paralelas de nombres, parámetros y cuerpos; al encontrar un nombre forma `(cerradura (car idss) (car bodies) currently-env)`. Así, cuando la clausura se ejecute, puede volver a resolver su propio nombre y los de sus compañeras.

**Terminación.** Para cada marco se consume un nombre por paso y, al agotar los nombres, se avanza al ambiente exterior. Construir una clausura durante la búsqueda no ejecuta su cuerpo.

### 2.4 `valores-ligaduras`: ligaduras simultáneas de `let`

**Especificación.** `valores-ligaduras : lista de ligaduras × ambiente → lista de valores`. Evalúa los inicializadores, de izquierda a derecha, en el mismo ambiente exterior; sus efectos en el almacén sí son visibles a los siguientes inicializadores.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt)):

```racket
(define valores-ligaduras
  (lambda (ligaduras amb)
    (if (null? ligaduras)
        '()
        (cases ligadura (car ligaduras)
          (ligadura-exp (nombre exp)
            (cons (value-of exp amb)
                  (valores-ligaduras (cdr ligaduras) amb)))))))
```

**Demostración.** La lista vacía produce una lista vacía. En el paso inductivo se evalúa la primera expresión con `amb` y la hipótesis aplica a la cola con el mismo `amb`. `value-of` extiende el ambiente una sola vez, después de obtener los valores. En `let x = 1 in let x = 2, y = x in y end end`, el programa devuelve `1`.

**Terminación.** Disminuye el número de ligaduras; la llamada completa termina si los inicializadores que alcanza terminan.

### 2.5 `newref`: reserva de celdas

**Especificación.** `newref : valor → ubicación`. Si antes hay $n=|\sigma|$ celdas, devuelve $n$ y deja $\sigma'=\sigma\mathbin{+\!\!+}[v]$.

**Código** ([`src/almacen.rkt`](../src/almacen.rkt)):

```racket
(define newref
  (lambda (valor)
    (let ((ubicacion (length the-store)))
      (begin
        (set! the-store (append the-store (list valor)))
        ubicacion))))
```

**Demostración.** Si $\sigma$ está vacío, se crea la celda cero. Para cualquier lista no vacía, `append` conserva el prefijo anterior y agrega exactamente una celda al final. Su índice es la longitud anterior y no coincide con una ubicación ya existente. Durante una transacción, la longitud inicial basta para identificar esta celda como nueva en una reversión.

**Terminación.** `length` y `append` recorren listas finitas.

### 2.6 `deref`: lectura de una celda

**Especificación.** `deref : ubicación → valor`. Para una ubicación producida por el almacén, devuelve $\sigma(\ell)$ si $0\leq\ell<|\sigma|$; una ubicación fuera de rango provoca error. No cambia el estado.

**Código** ([`src/almacen.rkt`](../src/almacen.rkt)):

```racket
(define deref
  (lambda (ubicacion)
    (if (referencia-valida? ubicacion)
        (list-ref the-store ubicacion)
        (eopl:error 'deref
                    "ubicacion invalida: ~s"
                    ubicacion))))
```

**Demostración.** Para $\ell=0$ devuelve la cabeza; para $\ell>0$ el índice se reduce a $\ell-1$ en la cola. La validación precede al acceso. Como se lee `the-store`, la transacción ve de inmediato sus escrituras tentativas.

**Terminación.** La comprobación de rango recorre una lista finita y `list-ref` avanza un número finito de posiciones.

### 2.7 `reemplazar-posicion`: actualización de una lista

**Especificación.** `reemplazar-posicion : lista × ubicación × valor → lista`. Para una ubicación válida conserva la longitud, reemplaza únicamente la celda indicada y no muta otros valores.

**Código** ([`src/almacen.rkt`](../src/almacen.rkt), casos de la cláusula `cond`):

```racket
((null? lista)
 (eopl:error 'reemplazar-posicion "posicion inexistente: ~s" posicion))
((= posicion 0)
 (cons nuevo-valor (cdr lista)))
(else
 (cons (car lista)
       (reemplazar-posicion (cdr lista) (- posicion 1) nuevo-valor)))
```

**Demostración.** En la posición cero se sustituye la cabeza y se conserva la cola. Para una posición positiva se conserva la cabeza y se aplica la hipótesis inductiva a la cola. Si se agota la lista, no existe una celda que sustituir.

**Terminación.** En el caso recursivo disminuye la longitud de la lista.

### 2.8 `setref!`: escritura y primera anotación

**Especificación.** `setref! : ubicación × valor → unit`. En una ubicación válida deja $\sigma'=\sigma[\ell\mapsto v]$. Si hay una transacción activa y el diario superior aún no contiene $\ell$, anota el valor previo; una segunda escritura en la misma celda no lo reemplaza.

**Código** ([`src/almacen.rkt`](../src/almacen.rkt), dentro de la rama válida):

```racket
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
      (reemplazar-posicion the-store ubicacion nuevo-valor))
```

**Demostración.** Sin transacción solo se hace el reemplazo. Con una transacción y sin entrada previa se lee la celda **antes** de escribir y se agrega un par al diario superior. Si la entrada ya existe, se preserva. Una ubicación inválida se rechaza antes de cambiar el estado. La actualización puntual se sigue de §2.7.

**Terminación.** El diario y el almacén son listas finitas; la búsqueda, lectura y sustitución terminan.

### 2.9 `evaluar-secuencia`: bloque `begin`

**Especificación.** Para una secuencia no vacía evalúa cada expresión en orden, conserva los efectos y devuelve solo el resultado de la última.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt)):

```racket
(define evaluar-secuencia
  (lambda (primera resto amb)
    (if (null? resto)
        (value-of primera amb)
        (begin
          (value-of primera amb)
          (evaluar-secuencia (car resto) (cdr resto) amb)))))
```

**Demostración.** Sin resto se devuelve el resultado de la primera. Con resto se ejecuta primero la cabeza y, si termina normalmente, la hipótesis sobre la cola da su último valor con los efectos acumulados. Un error o aborto interrumpe el resto.

**Terminación.** La lista disminuye; cada subevaluación alcanzada debe terminar.

### 2.10 `evaluar-elif`: condicionales

**Especificación.** En `if` se evalúa solo el cuerpo de la primera condición verdadera, o el `else` si todas son falsas. En `evaluar-elif` las listas de condiciones y cuerpos tienen la misma longitud.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt)):

```racket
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
```

**Demostración.** Sin más condiciones se evalúa `else`. Si una prueba es verdadera, se ejecuta su cuerpo sin visitar los siguientes. Si es falsa, ambas listas pierden una cabeza y se aplica la hipótesis. La primera condición de `if` usa la misma validación booleana. El chequeador visita todas las ramas para verificar sus tipos, aunque la ejecución solo elija una.

**Terminación.** Disminuye la cantidad de ramas si las subevaluaciones alcanzadas terminan.

### 2.11 `evaluar-while`: ciclos

**Especificación.** Evalúa la condición antes de cada iteración; si es falsa termina con `unit`, y si es verdadera ejecuta el cuerpo y vuelve a comprobarla. Una condición no booleana provoca error.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt)):

```racket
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
```

**Demostración.** Con cero iteraciones la condición es falsa y se devuelve `unit`. Si es verdadera y el cuerpo termina, sus efectos son el estado de entrada de la siguiente prueba; por inducción sobre las iteraciones restantes se obtiene el mismo resultado que la semántica del ciclo. El ambiente se conserva entre iteraciones, pero el almacén puede cambiar.

**Terminación.** Para `while false` es inmediata. En el ciclo de la batería que incrementa una celda `i` desde `0` mientras `i < 4`, la medida $4-i$ disminuye en cada iteración. Un ciclo con condición siempre verdadera puede divergir.

### 2.12 `evaluar-primitiva`: aritmética

**Especificación.** Para programas bien tipados, `+`, `-`, `*` y `/` reciben dos operandos del mismo tipo numérico y devuelven ese tipo. `%` requiere enteros. `/` y `%` reportan error con divisor cero.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt), cláusulas de división y residuo):

```racket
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
```

**Demostración.** Suma, resta y multiplicación delegan al operador correspondiente después de revisar la aridad y los valores. La igualdad de tipos de los operandos se exige en `tipo-primitiva`. Para división entera, `quotient` descarta la parte fraccionaria hacia cero (`/(7, 2)` da `3`); para flotantes se usa `/`. `%` devuelve el residuo entero y la rama de cero evita llamar al operador anfitrión con un divisor inválido.

**Terminación.** Una vez evaluados los operandos, se ejecuta un número finito de verificaciones y una operación aritmética.

### 2.13 `evaluar-primitiva`: relaciones y lógica

**Especificación.** `<`, `>`, `<=` y `>=` comparan números; `==` y `!=` comparan valores de tipos compatibles; `and`, `or` y `not` operan sobre booleanos. El resultado es booleano.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt), casos representativos):

```racket
(igual-prim ()
  (comprobar-argumentos args 2 '==)
  (equal? (car args) (cadr args)))
(no-es-igual-prim ()
  (comprobar-argumentos args 2 '!=)
  (not (equal? (car args) (cadr args))))
(not-prim ()
  (comprobar-argumentos args 1 'not)
  (not (comprobar-booleano (car args) 'not)))
```

**Demostración.** Las cuatro relaciones de orden aplican la comparación de Racket que corresponde al operador, después de validar los operandos. `!=` niega el resultado de `equal?`. `and`, `or` y `not` siguen las tablas de verdad de los booleanos. En `prim-exp`, los argumentos se evalúan **antes** de despachar la primitiva; por eso `and` y `or` no suprimen los efectos de la segunda expresión, aunque el operador anfitrión pueda omitir la segunda comprobación sobre los valores ya calculados. El chequeador exige que ambos sean `bool`.

**Terminación.** El recorrido de argumentos es finito si sus expresiones terminan. Las comprobaciones y las comparaciones sobre los valores producidos terminan.

### 2.14 `evaluar-primitiva`: cadenas, conversiones y `print`

**Especificación.** `concat` une dos cadenas, `length` devuelve su número de caracteres, `to-string` convierte valores básicos a cadena y `print` escribe el texto del valor con salto de línea y devuelve `unit`. El comportamiento de `to-number` se analiza con su limitación en §3.5.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt), salida; [`src/valores.rkt`](../src/valores.rkt), representación):

```racket
(print-prim ()
  (comprobar-argumentos args 1 'print)
  (display (valor-a-imprimir (car args)))
  (newline)
  'unit)
```

**Demostración.** El scanner guarda el lexema de cadena con sus comillas. `string-exp` retira los delimitadores al evaluar, por lo que `length("hola")` cuenta cuatro caracteres. `concat` usa `string-append`; `to-string` usa la representación de los valores básicos y `to-number` delega en `string->number`, reportando error si la conversión falla. `valor-a-imprimir` usa texto descriptivo para referencias, clausuras y registros. A diferencia de la salida de `correr` para una cadena, `print` no agrega comillas a su contenido. Ninguna operación del diario captura esa salida.

**Terminación.** Con argumentos evaluados, las operaciones de cadenas y salida procesan valores finitos.

### 2.15 `aplicar-procedimiento`: aplicación y clausuras

**Especificación.** `aplicar-procedimiento : valor × lista de valores → valor`. Si el operador es una clausura y coincide la aridad, evalúa su cuerpo bajo su ambiente de definición extendido con los argumentos. Un operador que no es procedimiento o una aridad incorrecta provoca error.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt), rama de aridad válida):

```racket
(let ((nombres (map nombre-parametro parametros)))
  (value-of cuerpo
            (ambiente-extendido
             nombres
             argumentos
             ambiente-guardado)))
```

**Demostración.** `proc-exp` guarda parámetros, cuerpo y ambiente. `apply-exp` evalúa el operador y los argumentos en el ambiente del llamador. Después, cada parámetro queda asociado al valor correspondiente, y los nombres libres del cuerpo se buscan en `ambiente-guardado`. Para `letrec`, el marco recursivo está disponible para todos los cuerpos; la búsqueda descrita en §2.3 reconstruye la clausura con ese marco, lo cual permite recursión mutua.

**Terminación.** Verificar la aridad y construir el marco termina. La aplicación completa depende del cuerpo: el factorial del anexo disminuye el entero no negativo hasta cero; un procedimiento recursivo arbitrario no tiene esa garantía.

### 2.16 `tabla-de-registros`: declaraciones `record`

**Especificación.** `tabla-de-registros : lista de declaraciones → tabla`. Para declaraciones con nombres distintos y campos distintos dentro de cada registro, produce una asociación única por nombre, con sus pares `(campo . tipo)`. Si se repite un registro o un campo dentro de uno, reporta el nombre repetido.

**Código** ([`src/interfaz.rkt`](../src/interfaz.rkt), transformación de una declaración):

```racket
(decl-program (nombre campos)
  (let ((entradas
         (map (lambda (campo)
                (cases campo-register campo
                  (un-campo (id tipo) (cons id tipo))))
              campos)))
    (verificar-nombres-distintos (map car entradas) nombre)
    (cons nombre entradas)))
```

**Demostración.** Una lista vacía genera una tabla vacía. Por cada declaración se guarda el nombre asociado a todos sus campos. En `verificar-nombres-distintos`, una cabeza repetida en la cola es un contraejemplo; si no aparece, la hipótesis en la cola comprueba las restantes. La misma prueba se usa tanto para campos como para nombres de registros. La tabla se instala en la base del ambiente del programa; sus nombres no pasan a ser variables.

**Terminación.** Las listas de declaraciones y campos son finitas y cada validación recursiva reduce la lista por revisar.

### 2.17 `construir-registro`: construcción con `new`

**Especificación.** Dado un nombre declarado y sus inicializadores, construye un valor `un-registro` con exactamente los campos declarados y sus valores. El orden de presentación no determina la validez. Si el nombre no está declarado o los campos no coinciden, reporta error.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt)):

```racket
(define construir-registro
  (lambda (nombre campos amb)
    (let ((declaracion (buscar-declaracion-registro amb nombre)))
      (if declaracion
          (let ((nombres (map nombre-ligadura campos)))
            (validar-campos-registro nombre nombres (map car (cdr declaracion)))
            (un-registro nombre (map cons nombres (valores-ligaduras campos amb))))
          (eopl:error 'new "registro no declarado: ~s" nombre)))))
```

**Demostración.** El invariante de `validar-campos-registro` es que la lista `pendientes` contiene exactamente los campos declarados que aún no se han visto. Si el siguiente nombre está pendiente, se retira una vez; si no está pendiente pero está declarado, se repitió; si no está declarado, sobra. Cuando no quedan nombres recibidos, la validación tiene éxito si y solo si no quedan pendientes. Entonces se evalúan las expresiones en el orden escrito y `map cons` empareja cada resultado con su nombre. La compatibilidad de los tipos es una comprobación anterior en `tipo-de-new`.

**Terminación.** La búsqueda recorre una cadena finita de ambientes y la validación consume un campo por paso. La construcción completa termina si cada inicializador alcanzado termina.

### 2.18 `leer-campo-registro`: acceso con `field`

**Especificación.** `leer-campo-registro : valor × símbolo → valor`. Para una instancia que contiene el campo, devuelve el valor asociado sin modificarla. Si el campo no existe o el primer valor no es un registro, reporta error.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt)):

```racket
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
```

**Demostración.** Para un valor que no cumple `registro-val?`, se ejecuta la rama de error. Para un registro, `assq` devuelve un par si la cabeza coincide y busca en la cola si no; en una lista vacía no hay campo. La condición prueba la existencia del **par**, por lo que un campo con valor `false` se lee correctamente. Si el valor es una referencia, se devuelve la misma ubicación; el acceso no modifica la instancia.

**Terminación.** La búsqueda consume una lista finita de campos. La expresión a la izquierda de `field` se evalúa una sola vez, antes de la búsqueda.

### 2.19 `begin-transaction!`: apertura

**Especificación.** Si el estado es $(\sigma,H)$, devuelve `unit` y deja $(\sigma, (|\sigma|,\varnothing)::H)$.

**Código** ([`src/almacen.rkt`](../src/almacen.rkt)):

```racket
(define begin-transaction!
  (lambda ()
    (set! historial-transacciones
          (cons (cons (length the-store) '())
                historial-transacciones))
    'unit))
```

**Demostración.** Si no hay padre, se crea el único nivel. Si ya existe una pila, `cons` deja intactos los niveles exteriores y añade la hija en la cima. La longitud es la de entrada y el diario vacío es correcto porque aún no se escribió ninguna celda.

**Terminación.** La medición de la longitud del almacén finito termina y el resto son operaciones sobre la cabeza de la pila.

### 2.20 `combinar-historiales`: integración del diario hijo

**Especificación.** El diario resultado contiene todas las entradas anteriores del padre y añade solo las ubicaciones de la hija que no estaban en el padre.

**Código** ([`src/almacen.rkt`](../src/almacen.rkt)):

```racket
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
```

**Demostración.** Una hija con diario vacío deja intacto el padre. Para una entrada que el padre ya tiene, se omite la de la hija; si no la tiene, se añade sin cambiar las demás. La hipótesis inductiva en la cola completa la unión con prioridad para el padre.

**Terminación.** Cada llamada reduce la longitud del diario hijo y hace una búsqueda finita.

### 2.21 `commit-transaction!`: confirmación

**Especificación.** Con una transacción activa, conserva el almacén tentativo, quita el nivel actual y devuelve `unit`. Si hay padre, mantiene su longitud inicial e integra el diario de la hija. Sin transacción activa, falla.

**Código** ([`src/almacen.rkt`](../src/almacen.rkt), actualización de la pila):

```racket
(set! historial-transacciones
      (if (null? padres)
          '()
          (cons
           (cons (caar padres)
                 (combinar-historiales (cdr hijo) (cdar padres)))
           (cdr padres))))
```

**Demostración.** Si el nivel es raíz, el diario ya no se necesita y se vacía la pila; las escrituras quedan porque `the-store` no se modifica. Si hay padre, se conserva su longitud y se aplica §2.20 al diario. Los niveles exteriores al padre se dejan tal como estaban. La preservación del valor inicial del padre se demuestra en §3.3.

**Terminación.** Fuera de las operaciones de cabeza, la única iteración es la combinación de diarios finitos.

### 2.22 `rollback-transaction!`: reversión

**Especificación.** Con una transacción activa que cumple el invariante de §3.3, restaura exactamente el almacén de entrada $\sigma_0$, quita solo el nivel superior y devuelve `unit`. Si no hay nivel activo, reporta error.

**Código** ([`src/almacen.rkt`](../src/almacen.rkt), rama de reversión):

```racket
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
```

**Demostración.** Cada paso restaura la ubicación anotada sin modificar las demás (§2.7). No hay dos entradas para una misma ubicación: la restauración de celdas distintas conmuta y el resultado no depende del orden relativo de esas entradas. Cuando el diario queda vacío se conserva solo el prefijo de tamaño $n$. Cada ubicación original tiene entonces su valor inicial y toda reserva posterior queda fuera del prefijo. Quitar el primer nivel deja disponibles los diarios exteriores.

**Terminación.** Disminuye el número de entradas por restaurar. Los reemplazos recorren listas finitas y la operación final consume $n$ posiciones.

### 2.23 `value-of`: cláusulas `atomic` y `abort`

**Especificación.** `atomic` devuelve el valor del cuerpo si confirma. Ante `abort(m)`, restaura primero el almacén y devuelve el valor de `onfail`, evaluado con el identificador del manejador ligado a $m$. En la implementación actual, un error diferente del aborto explícito también revierte el nivel, pero se relanza y no ejecuta `onfail`. `abort` exige una transacción activa y el chequeador exige un argumento de tipo `string`.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt), cláusulas con formato abreviado):

```racket
(atomic-exp (body id final-exp)
  (begin
    (begin-transaction!)
    (with-handlers
        ([(lambda (abortaje-señal)
            (and (list? abortaje-señal)
                 (eq? (car abortaje-señal) 'value-abort)
                 (= (length abortaje-señal) 2)))
          (lambda (abortaje-señal)
            (rollback-transaction!)
            (value-of final-exp
                      (ambiente-extendido (list id)
                                          (list (cadr abortaje-señal))
                                          amb)))]
         [(lambda (abortaje-señal) #t)
          (lambda (abortaje-señal)
            (rollback-transaction!)
            (raise abortaje-señal))])
      (let ([result (value-of body amb)])
        (begin (commit-transaction!) result)))))

(abort-exp (body)
  (if (eq? (transaction-active?) #f)
      (eopl:error 'abort-exp "No hay una transaccion activa")
      (let ([save-value (value-of body amb)])
        (raise (list 'value-abort save-value)))))
```

**Demostración.** Si el cuerpo retorna, solo se ejecuta la confirmación. Si lanza `(value-abort m)`, la primera cláusula revierte y extiende el ambiente para ejecutar el manejador. Si se lanza un error ordinario, la segunda cláusula restaura el almacén y propaga el error original. El manejador se ejecuta fuera del alcance de su propio `with-handlers`: si vuelve a abortar, lo recibe el `atomic` exterior más cercano que siga activo. Si no existe ningún nivel activo, `abort-exp` informa el error.

**Terminación.** Abrir, confirmar y revertir sobre un estado finito terminan. El bloque completa su ejecución si termina el cuerpo o, si este aborta, si termina el manejador alcanzado. Un cuerpo que diverge no produce confirmación ni reversión.

### 2.24 `type-of`: chequeo de expresiones

**Especificación.** `type-of : expresión × ambiente de tipos × tabla → tipo`. Calcula el tipo según las reglas de la implementación, o reporta una incompatibilidad. No consulta ni modifica el almacén de evaluación.

**Código** ([`src/tipos.rkt`](../src/tipos.rkt), reglas de referencias):

```racket
(ref-exp (e) (type-ref (type-of e tenv tabla)))

(deref-exp (e)
  (let ((t (type-of e tenv tabla)))
    (cases tipo t
      (type-ref (interno) interno)
      (else (if (tipo-abort? t)
                tipo-abort
                (falla-tipo "En deref" "una referencia ref(T)" t))))))
```

Algunas reglas, con $\Delta;\Gamma$ omitido cuando no cambia:

$$
\frac{e:T}{\texttt{ref}(e):\operatorname{ref}(T)}
\qquad
\frac{e:\operatorname{ref}(T)}{\texttt{deref}(e):T}
\qquad
\frac{l:\operatorname{ref}(T)\quad v:T}{\texttt{set}\ l\mathrel{:=}v:\mathrm{unit}}
$$

$$
\frac{c:\mathrm{bool}\quad e_1:T\quad e_2:T}
     {\texttt{if}\ c\ \texttt{then}\ e_1\ \texttt{else}\ e_2\ \texttt{end}:T}
\qquad
\frac{c:\mathrm{bool}\quad b:U}{\texttt{while}\ c\ \texttt{do}\ b\ \texttt{end}:\mathrm{unit}}
$$

$$
\frac{\Gamma[x_i:T_i]_{i=1}^n\vdash b:U}
     {\Gamma\vdash \texttt{proc}(x_1:T_1,\ldots,x_n:T_n)\ b\ \texttt{end}:(T_1,\ldots,T_n)\to U}
\qquad
\frac{f:(T_1,\ldots,T_n)\to U\quad e_i:T_i\ \text{para todo }i}
     {\texttt{apply}\ f(e_1,\ldots,e_n):U}
$$

$$
\frac{\Delta(R)(f_i)=T_i\quad e_i:T_i\ \text{para todo }i}
     {\texttt{new}\ R\{f_i=e_i\}_{i=1}^{n}:R}
\qquad
\frac{e:R\quad \Delta(R)(f)=T}{\texttt{field}(e,f):T}
$$

En la regla de `new`, la lista de $f_i$ debe ser exactamente la declarada, sin repeticiones. Se usa $\bot$ para el tipo interno de `abort`; es compatible con un tipo esperado porque esa expresión no devuelve normalmente. Para `atomic`, $T_b\sqcup T_h$ representa la unión de tipos compatibles que calcula `unir-tipos`:

$$
\frac{e:\mathrm{string}}{\texttt{abort}(e):\bot}
\qquad
\frac{\Gamma\vdash b:T_b\quad \Gamma[m:\mathrm{string}]\vdash h:T_h}
     {\Gamma\vdash \texttt{atomic}\ b\ \texttt{onfail}(m)\ h\ \texttt{end}:T_b\sqcup T_h}
$$

**Demostración.** Los literales son los casos base; una variable obtiene el tipo de su ligadura. Para los casos compuestos se aplica la hipótesis a sus hijos. En `let` se tipan los inicializadores en el ambiente exterior y luego el cuerpo en el ambiente extendido. En `begin` se revisan todas las expresiones y se devuelve el tipo de la última; en `if` se revisan todas las condiciones y se unen los tipos de las ramas. En `letrec` se introducen todas las firmas antes de revisar los cuerpos y se compara el tipo de cada cuerpo con su retorno declarado. Las primitivas validan aridad y tipos de argumentos. Para `new`, se verifica la lista de campos y luego cada inicializador contra el tipo declarado; para `field`, se consulta su tipo en la declaración. `atomic` compara los tipos del cuerpo y del manejador, con la variable de `onfail` como `string`. `falla-tipo` identifica el contexto, el tipo esperado y el encontrado para incompatibilidades de tipos. La correspondencia con los valores de ejecución tiene la salvedad de §3.5.

**Terminación.** La recursión consume subárboles propios y listas finitas. `apply` consulta una firma; `letrec` chequea cada cuerpo sintáctico sin ejecutar las llamadas recursivas. Los tipos nominales se buscan por nombre, sin expandir recursivamente los campos de su declaración.

### 2.25 `chequear-programa`: validación previa

**Especificación.** Devuelve el mismo AST si sus tipos son aceptados; en otro caso propaga el error. La entrada pública `interpretar` comprueba también la unicidad de las declaraciones antes de evaluar.

**Código** ([`src/tipos.rkt`](../src/tipos.rkt) y [`src/interfaz.rkt`](../src/interfaz.rkt)):

```racket
(define chequear-programa
  (lambda (pgm)
    (begin (tipo-de-programa pgm)
           pgm)))
```

```racket
(let ((tabla (tabla-de-registros declaraciones)))
  (chequear-programa pgm)
  (initialize-store!)
  (value-of cuerpo (ambiente-con-registros tabla)))
```

**Demostración.** `tipo-de-programa` prepara la tabla de tipos, verifica las anotaciones de campos y llama a `type-of` con ambiente inicial vacío. Si cualquiera de esas operaciones lanza un error, no se ejecutan la inicialización del almacén ni `value-of`. Por ejemplo, un `begin` que primero contiene `print` y después una suma mal tipada se rechaza sin imprimir.

**Terminación.** El recorrido estático termina por §2.24 y la preparación de las tablas recorre listas finitas. La ejecución que viene después puede divergir.

### 2.26 `value-of`: correspondencia de la evaluación

**Especificación.** Dado un AST con ambiente y estado válidos, si su evaluación termina normalmente, devuelve el valor y realiza los efectos indicados por la semántica de su constructor. Un aborto o un error se propaga salvo donde `atomic` lo trata según §2.23.

**Código** ([`src/interprete.rkt`](../src/interprete.rkt), cláusulas de memoria):

```racket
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
```

**Demostración.** Para literales se devuelve directamente el valor correspondiente y para un identificador aplica §2.3. En una derivación compuesta y finita, la hipótesis inductiva cubre las subevaluaciones: `let` construye su marco con §2.4, las referencias usan §§2.5–2.8, los bloques y controles usan §§2.9–2.11 y las primitivas §§2.12–2.14. Los casos de clausuras, registros y transacciones quedan cubiertos por §§2.15–2.23. Los efectos de la primera subevaluación se conservan para la siguiente por compartir el mismo almacén, salvo la reversión explícita.

**Terminación.** Los casos base y las operaciones locales terminan. Para `while` y llamadas recursivas la afirmación es de corrección parcial: el tamaño del AST no disminuye necesariamente cuando se vuelve a ejecutar un cuerpo.

## 3. Propiedades adicionales

### 3.1 Sombreado y alcance

Si $\rho'=[x\mapsto v]::\rho$, entonces $\operatorname{lookup}(\rho',x)=v$ y, para $y\ne x$, $\operatorname{lookup}(\rho',y)=\operatorname{lookup}(\rho,y)$ cuando la ligadura existe. En el primer caso `apply-env` encuentra el nombre en la cabeza; en el segundo agota ese marco y continúa en $\rho$ (§2.3). El `let` de TxLang es simultáneo: el marco nuevo se usa en el cuerpo, no durante la evaluación de los inicializadores (§2.4).

### 3.2 Invariante del almacén y paso de referencias

Para una escritura válida $\sigma'=\operatorname{setref!}(\sigma,\ell,v)$, se cumple:

$$
|\sigma'|=|\sigma|,\qquad
\sigma'(\ell)=v,\qquad
\forall j\ne\ell:\ \sigma'(j)=\sigma(j).
$$

Se sigue del caso inductivo de `reemplazar-posicion`: todos los índices distintos conservan su contenido. `newref` añade una celda; la reversión puede recortar el almacén y `initialize-store!` lo reinicia entre programas.

**Paso de una referencia como valor.** Si el argumento evalúa a la ubicación $\ell$, `apply` liga el parámetro a esa misma referencia en el ambiente de la clausura. Un `set` del parámetro cambia $\sigma(\ell)$; al volver, el llamador puede observar el cambio leyendo la misma ubicación. Por ejemplo, `duplicar` del anexo recibe `ref(int)` y dos llamadas llevan el contenido de `10` a `40`. Si se pasara `deref(celda)` en lugar de `celda`, el parámetro recibiría el entero, no la ubicación; no podría escribir en la celda con ese argumento. A diferencia del modelo de referencias implícitas de EOPL, el ambiente de TxLang liga directamente nombres a valores y la mutación se solicita con `ref`, `deref` y `set`.

### 3.3 Invariante de la transacción

Sea $\sigma_0$ el almacén al entrar a un `atomic`, y $(n,D)$ su entrada en la pila. Cuando ese nivel está en la cima, el invariante para las celdas anteriores a su apertura es:

$$
n=|\sigma_0|,\qquad |\sigma|\ge n,\qquad
\forall\,0\le\ell<n:\quad
\begin{cases}
D(\ell)=\sigma_0(\ell), & \ell\in\operatorname{dom}(D),\\
\sigma(\ell)=\sigma_0(\ell), & \ell\notin\operatorname{dom}(D).
\end{cases}
$$

El diario tiene a lo sumo una entrada por ubicación. Puede incluir entradas de celdas nuevas si también se escribieron con `set`; se descartan de todas formas al recortar. Mientras una hija está activa, los cambios de la hija pueden estar pendientes de incorporar al diario padre. Para el padre, la ejecución de una hija cuenta como un paso completo al confirmar o revertir.

**Inicio.** `begin-transaction!` guarda $n$, no toca $\sigma$ y deja $D$ vacío. Para todo $\ell<n$, $\sigma(\ell)=\sigma_0(\ell)$.

**Paso inductivo sobre las escrituras.** Supongamos el invariante antes de una escritura.

1. **Primera escritura de una celda existente al entrar:** si $\ell<n$ y no está en $D$, el invariante implica que aún contiene $\sigma_0(\ell)$. `setref!` guarda ese valor antes de modificarla.
2. **Nueva escritura de una celda ya registrada:** `setref!` no sustituye su entrada. Se conserva así el valor de entrada, aunque el almacén haya pasado por varios valores intermedios.
3. **Celda creada dentro del nivel:** su índice es $\ell\ge n$. La reserva añade al final y las escrituras en esa ubicación no afectan ninguna celda original. Las lecturas y `print` tampoco modifican el diario. El efecto de consola queda fuera del invariante.

**Confirmación de una hija.** Supongamos que el padre cumplía el invariante al abrir la hija. Para una ubicación $\ell$ del almacén original del padre:

- Si el padre ya tenía $\ell$ en su diario, la unión conserva el valor anterior del padre, aunque la hija haya anotado un valor distinto.
- Si solo la hija registró $\ell$, la celda aún coincidía con el valor inicial del padre al abrir la hija, pues faltaba en el diario del padre. Por el invariante de la hija, ese es el valor que aporta su diario.
- Si ninguno anotó $\ell$, su valor permanece intacto. Las celdas nuevas respecto al padre se eliminarán por longitud si él aborta.

La unión conserva el invariante del padre. Si la hija aborta, se restaura el estado con el que ella entró y el padre conserva su diario; si `onfail` escribe después, esas escrituras ya pertenecen al nivel activo que quedó.

**Conclusión de la reversión.** Para cada $\ell<n$ registrada se restaura $\sigma_0(\ell)$; las no registradas ya tenían ese valor. Se recorta luego a las primeras $n$ posiciones, con lo que el tamaño y todos los contenidos coinciden:

$$
\operatorname{rollback}(\sigma,(n,D)::H_0)=(\sigma_0,H_0).
$$

La igualdad se cumple **antes** de ejecutar `onfail`. El manejador puede cambiar el almacén de nuevo. En un aborto sin manejador ejecutado, como un error ordinario que se relanza, no se añaden efectos de un manejador.

### 3.4 Traza de anidamiento

Con dos celdas, un padre escribe `a := 7`; la hija escribe `a := 9`, `b := 8`, reserva una tercera celda y confirma. Luego el padre aborta. Los nombres `a` y `b` representan las ubicaciones `0` y `1`.

```text
let a = ref(1), b = ref(2) in
  atomic
    begin
      set a := 7;
      atomic
        begin set a := 9; set b := 8; ref(99) end
      onfail (m) ref(0) end;
      abort("padre")
    end
  onfail (m) +(deref(a), deref(b)) end
end
```

| Paso | Almacén | Diario del padre | Diario de la hija |
|---|---|---|---|
| Entrada del padre | `[1, 2]` | vacío; longitud `2` | — |
| Escritura del padre | `[7, 2]` | `0 → 1` | — |
| Escrituras y reserva en la hija | `[9, 8, 99]` | `0 → 1` | `0 → 7`, `1 → 2` |
| Confirma la hija | `[9, 8, 99]` | `0 → 1`, `1 → 2` | — |
| Aborta el padre | `[1, 2]` | — | — |

El programa devuelve `3` y el almacén termina en `[1, 2]`, con la pila vacía. Si la hija hubiera abortado, el almacén habría vuelto a `[7, 2]`; ese `7` es una escritura previa del padre y debe sobrevivir a la reversión de la hija. La batería general comprueba ambos tipos de anidamiento y también el caso en que el manejador de la hija vuelve a abortar.

### 3.5 Alcance de la solidez y casos límite

Para hablar de solidez se requiere que $\rho$ y $\Gamma$ concuerden: cada variable ligada a $T$ debe tener un valor de $T$, las referencias deben apuntar a celdas válidas que contengan valores del tipo interno y los registros deben coincidir con sus declaraciones en $\Delta$. Al evaluar expresiones de memoria bajo esas condiciones, `ref` crea una celda del tipo de su valor, `deref` obtiene el contenido de ese tipo y una asignación aceptada conserva el tipo de la celda si el valor evaluado tiene el tipo comprobado. El argumento se extiende a secuencias y ramas que terminan normalmente aplicando la hipótesis a cada subevaluación. La reversión recupera también los tipos originales de las celdas porque recupera los valores originales.

**La solidez global de esta versión no se afirma.** El contraejemplo medido es `to-number("1.5")`: el chequeador devuelve `int`, pero el evaluador devuelve `1.5`. En particular, `%(to-number("1.5"), 2)` es aceptado estáticamente y falla en ejecución porque `%` exige enteros. Este caso es distinto de `/(1, 0)`, que tiene operandos bien tipados y falla por una restricción sobre sus valores.

También hay dos diferencias sintácticas observadas:

| Caso | Resultado actual |
|---|---|
| Listas obligatorias no vacías | El uso de `separated-list` o `arbno` permite listas vacías en producciones donde el enunciado pide al menos un elemento. Por ejemplo, `let in 1 end` se acepta y devuelve `1`. |
| Flotantes pequeños en `unparse` | `unparse` imprime `0.0000001` como `1e-7`; el scanner no reconoce esa forma como un literal flotante y el nuevo análisis falla. |

### 3.6 Evidencia de pruebas y relación con la rúbrica

Desde la raíz del repositorio:

```bash
raco test pruebas-txlang.rkt pruebas-registros.rkt ejemplos-anexo.rkt
```

Sobre el código del commit `1186b52`, la ejecución dio **161 comprobaciones pasadas y 0 fallidas** en la batería general, **10 pruebas de registros pasadas** y **10 ejemplos del anexo pasados**. Los programas cubren más de 20 casos del alcance acumulado e incluyen más de cinco entradas mal tipadas. Además, en una comprobación directa de `atomic`, se escribió `20` en una celda que contenía `10` y luego se evaluó `/(1, 0)`: se propagó el error de división, la celda volvió a `10` y no quedó una transacción activa.

La siguiente tabla recoge ejemplos de las comprobaciones y el mensaje esperado relevante; en los mensajes se conserva la escritura de la implementación.

| Programa mal tipado | Mensaje esperado |
|---|---|
| `let bandera = ref(true) in set bandera := 1 end` | `type-of: En set (valor asignado): se esperaba bool y se encontro int` |
| `deref(5)` | `type-of: En deref: se esperaba una referencia ref(T) y se encontro int` |
| `+(1, true)` | `type-of: En la primitiva +: se esperaba int y se encontro bool` |
| `if 1 then 2 else 3 end` | `type-of: En la prueba del if: se esperaba bool y se encontro int` |
| `atomic 1 onfail (m) "error" end` | `type-of: En atomic (manejador onfail): se esperaba int y se encontro string` |
| `abort(1)` | `type-of: En abort: se esperaba string y se encontro int` |

| Criterio del enunciado | Ubicación en el informe y evidencia |
|---|---|
| Scanner; gramática y AST | §2.1: tokens, comentarios y decisiones gramaticales; [árboles del informe de AST](informe-ast.md). |
| `unparse` | §2.2 y §3.5: reconstrucción con anotaciones y casos de ida y vuelta. |
| Primitivas numéricas; relacionales y booleanas; cadenas, conversión y `print` | §§2.12–2.14: aridad, casos límite, división por cero y representación interna de cadenas. |
| Condicionales y ciclo; ambientes y `let`; referencias; procedimientos, clausuras y `letrec` | §§2.3–2.11, §2.15 y §§3.1–3.2: alcance léxico, memoria, control y recursión mutua. |
| Apertura y confirmación; aborto y reversión; transacciones anidadas | §§2.19–2.23 y §§3.3–3.4: pruebas de confirmación, visibilidad de escrituras, descarte de celdas y traza de anidamiento. |
| Registros y acceso a campos | §§2.16–2.18: construcción por nombre, validación y acceso. El ejemplo 5 del anexo integra un registro con una transacción y devuelve `250`. |
| Chequeo de tipos | §§2.24–2.25 y §3.5: reglas, detección previa de errores y alcance de la implementación. |
| Calidad de ejemplos y pruebas | §3.6: baterías, resultados y mensajes esperados de casos mal tipados. |

## 4. Referencias

- Delgado Saavedra, C. A. (2026). *Proyecto final — Construcción del interpretador TxLang-UV*. Enunciado del curso, §§2–5 y anexos.
- Friedman, D. P., y Wand, M. (2008). *Essentials of Programming Languages* (3.ª ed.). MIT Press. §4.2 (referencias explícitas y separación entre ambiente y almacén), §4.3 (referencias implícitas y paso de parámetros) y §7.3 (chequeo de tipos).
- [Documentación del lenguaje `eopl` de Racket](https://docs.racket-lang.org/eopl/): `define-datatype`, `cases` y SLLGEN.
- Código del grupo: [módulos del intérprete](../src/), [batería general](../pruebas-txlang.rkt), [pruebas de registros](../pruebas-registros.rkt) y [ejemplos del anexo](../ejemplos-anexo.rkt).
