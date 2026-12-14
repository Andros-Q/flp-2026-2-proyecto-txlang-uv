# Informe de ASTs — TxLang-UV

**Curso:** Fundamentos de Interpretación y Compilación de Lenguajes
de Programación — Universidad del Valle, Sede Tuluá.

**Integrantes del grupo:**

| Nombre | Código | Correo institucional |
|--------|--------|----------------------|
| Andres Felipe Quiceno Gil | 2477362 | quiceno.andres@correounivalle.edu.co |
| Yonier Alejandro Vega Rojas | 2477056 | yonier.vega@correounivalle.edu.co |
| Jhon Fabricio Hurtado Marin | 2459472 | hurtado.jhoan@correounivalle.edu.co |
| Juan Esteban Aguirre Castañeda | 2459676 | juan.esteban.aguirre@correounivalle.edu.co |

---

## 1. Gramática considerada

El AST lo genera SLLGEN (`sllgen:make-define-datatypes`) a partir de la
especificación léxica y gramatical de `interprete-txlang.rkt`. Un programa es
una lista (posiblemente vacía) de declaraciones de registros seguida de una
expresión.

### 1.1 Especificación léxica

| Token | Forma | Tipo |
|-------|-------|------|
| `espacio`, `comentario` | espacios, `// ...` y `#| ... |#` | se omiten |
| `numero` | entero, con `-` opcional | number |
| `flotante` | `d+.d+`, con `-` opcional | number |
| `identificador` | letra seguida de letras, dígitos, `-`, `_` o `?` | symbol |
| `caracter` | `'c'` | string |
| `cadena` | `"..."` | string |

Los literales `caracter` y `cadena` se guardan en el AST **con sus comillas**;
el evaluador se las quita (`quitar-comillas`) al evaluarlos.

### 1.2 Especificación gramatical (BNF con el nombre del constructor)

```bnf
<programa>      ::= {<decl-registro>}* <expresion>
                    un-programa(decls, exp)

<decl-registro> ::= record <identificador> "{" {<campo-register>}*(,) "}"
                    decl-program(nombre, campos)
<campo-register>::= <identificador> ":" <tipo>
                    un-campo(id, tipo)

<tipo> ::= int                                  type-int()
       ::= float                                type-float()
       ::= bool                                 type-bool()
       ::= string                               type-string()
       ::= char                                 type-char()
       ::= unit                                 type-unit()
       ::= ref "(" <tipo> ")"                   type-ref(tipo)
       ::= "(" {<tipo>}*(,) "->" <tipo> ")"     type-tipo(tipos-args, tipo-res)
       ::= <identificador>                      type-identificador(nombre)

<expresion> ::= <numero>                        int-exp(n)
            ::= <flotante>                      float-exp(n)
            ::= <cadena>                        string-exp(s)
            ::= <caracter>                      char-exp(s)
            ::= true                            true-exp()
            ::= false                           false-exp()
            ::= unit                            unit-exp()
            ::= <identificador>                 identificador-exp(id)
            ::= let {<ligadura>}*(,) in <expresion> end
                                                let-exp(ligaduras, cuerpo)
            ::= ref "(" <expresion> ")"         ref-exp(exp)
            ::= deref "(" <expresion> ")"       deref-exp(exp)
            ::= set <expresion> ":=" <expresion>
                                                set-exp(izquierda, derecha)
            ::= begin <expresion> {";" <expresion>}* end
                                                begin-exp(primera, resto)
            ::= if <expresion> then <expresion>
                {elif <expresion> then <expresion>}* else <expresion> end
                                                if-exp(prueba, entonces, elifs, elif-cuerpos, sino)
            ::= while <expresion> do <expresion> end
                                                while-exp(condicion, cuerpo)
            ::= <primitiva> "(" {<expresion>}*(,) ")"
                                                prim-exp(prim, args)
            ::= proc "(" {<parametro>}*(,) ")" <expresion> end
                                                proc-exp(parametros, cuerpo)
            ::= apply <expresion> "(" {<expresion>}*(,) ")"
                                                apply-exp(operador, args)
            ::= letrec {<tipo> <identificador> "(" {<parametro>}*(,) ")" "=" <expresion>}*
                in <expresion> end
                                                letrec-exp(tipos, nombres, parametros, cuerpos, cuerpo)
            ::= atomic <expresion> onfail "(" <identificador> ")" <expresion> end
                                                atomic-exp(body, id, final-exp)
            ::= abort "(" <expresion> ")"       abort-exp(exp)
            ::= new <identificador> "{" {<ligadura>}*(,) "}"
                                                new-exp(nombre, campos)
            ::= field "(" <expresion> "," <identificador> ")"
                                                field-exp(registro, campo)

<ligadura>  ::= <identificador> "=" <expresion> ligadura-exp(id, exp)
<parametro> ::= <identificador> ":" <tipo>      un-parametro(id, tipo)

<primitiva> ::= + sum-prim | - minus-prim | * mult-prim | / div-prim | % mod-prim
            ::= > mayor-prim | < menor-prim | >= mayorigual-prim
            ::= <= menorigual-prim | == igual-prim | != no-es-igual-prim
            ::= and and-prim | or or-prim | not not-prim
            ::= concat concat-prim | length length-prim
            ::= to-string to-string-prim | to-number to-number-prim | print print-prim
```

**Convención de los diagramas.** Las listas (`ligaduras`, `args`, `resto`,
`campos`, etc.) se dibujan como un nodo con sus elementos como hijos. Los
ejemplos sin declaraciones de registros muestran el árbol desde la expresión;
el `un-programa` con lista de declaraciones vacía queda implícito. Los ejemplos
con registros sí dibujan `un-programa`.

---

## 2. Ejemplos de AST

### Cobertura por punto del proyecto

Cada punto del proyecto tiene al menos tres ejemplos propios (los ejemplos se
numeran por grupo: 1.x núcleo, 2.x almacén y control, 3.x procedimientos,
4.x registros, 5.x transacciones, 6.x tipos y 7.x primitivas).

| Punto del proyecto | Ejemplos |
|--------------------|----------|
| Literales (entero, flotante, cadena, carácter, booleanos, `unit`) | 1.4, 1.5, 2.3 |
| `let` e identificadores | 1.1, 1.6, 2.1 |
| Primitivas aritméticas | 1.1, 1.6, 2.2 |
| Primitivas relacionales y booleanas | 1.3, 7.1, 7.2 |
| `concat`, `length`, `to-string`, `to-number`, `print` | 7.3, 7.4, 7.5, 7.6 |
| Condicionales `if` / `elif` | 1.2, 2.4, 2.6 |
| Ciclo `while` | 2.2, 2.5, 2.7 |
| `begin` | 2.1, 2.3, 2.5 |
| `ref`, `deref`, `set` (almacén) | 2.1, 2.2, 2.8 |
| Procedimientos, `apply` y clausuras | 3.1, 3.6, 3.7 |
| `letrec` y recursión mutua | 3.2, 3.3, 3.5, 3.8 |
| Registros (`record`, `new`, `field`) | 4.1, 4.2, 4.3 |
| Transacciones `atomic` / `abort` | 5.1, 5.2, 5.3 |
| Transacciones anidadas | 5.3, 5.4, 5.5 |
| Tipos como parte del AST | 3.4, 6.1, 6.2, 6.3 |
| Traza de evaluación y estado del almacén | secciones 3 y 4 |

### 2.1 Núcleo: literales, `let`, primitivas y condicionales

#### Ejemplo 1.1 — `let` con dos ligaduras

**Expresión concreta:**

```scheme
let a = 1, b = 2 in +(a, b) end
```

**AST:**

```mermaid
graph TD
  A["let-exp"]
  A --> L["ligaduras"]
  L --> L1["ligadura-exp"]
  L1 --> L1a["id: a"]
  L1 --> L1b["int-exp 1"]
  L --> L2["ligadura-exp"]
  L2 --> L2a["id: b"]
  L2 --> L2b["int-exp 2"]
  A --> B["cuerpo: prim-exp"]
  B --> P["sum-prim"]
  B --> R["args"]
  R --> V1["identificador-exp a"]
  R --> V2["identificador-exp b"]
```

**Explicación:** `let-exp` guarda una lista de `ligadura-exp` (identificador y
expresión) y el cuerpo. El cuerpo es un `prim-exp` con la primitiva `sum-prim` y
una lista de dos `identificador-exp`. Las dos ligaduras se evalúan en el
ambiente externo y solo se ven dentro del cuerpo.

---

#### Ejemplo 1.2 — `if` con `elif`

**Expresión concreta:**

```scheme
if false then 1 elif true then 2 else 3 end
```

**AST:**

```mermaid
graph TD
  A["if-exp"]
  A --> T["prueba: false-exp"]
  A --> TH["entonces: int-exp 1"]
  A --> EL["elifs"]
  EL --> EL1["true-exp"]
  A --> EC["elif-cuerpos"]
  EC --> EC1["int-exp 2"]
  A --> S["sino: int-exp 3"]
```

**Explicación:** un único `if-exp` agrupa la prueba, la rama `entonces`, dos
listas paralelas para los `elif` (`elifs` con las pruebas y `elif-cuerpos` con
sus cuerpos, en el mismo orden) y la rama `sino`. Varios `elif` no anidan nodos
`if-exp`: solo alargan las dos listas.

---

#### Ejemplo 1.3 — primitivas anidadas

**Expresión concreta:**

```scheme
and(<(1, 2), not(false))
```

**AST:**

```mermaid
graph TD
  A["prim-exp"]
  A --> P["and-prim"]
  A --> R["args"]
  R --> B1["prim-exp"]
  B1 --> P1["menor-prim"]
  B1 --> R1["args"]
  R1 --> N1["int-exp 1"]
  R1 --> N2["int-exp 2"]
  R --> B2["prim-exp"]
  B2 --> P2["not-prim"]
  B2 --> R2["args"]
  R2 --> F["false-exp"]
```

**Explicación:** cada aplicación de primitiva es un `prim-exp` con la primitiva
y la lista de argumentos. Aquí los dos argumentos de `and` son a su vez
`prim-exp`; el segundo (`not`) tiene un solo argumento.

---

#### Ejemplo 1.4 — literales entero, flotante y cadena

**Expresión concreta:**

```scheme
begin 42; -2.5; "hola" end
```

**AST:**

```mermaid
graph TD
  A["begin-exp"]
  A --> P["primera: int-exp 42"]
  A --> R["resto"]
  R --> R1["float-exp -2.5"]
  R --> R2["string-exp hola"]
```

**Explicación:** cada clase de literal tiene su propio constructor: `int-exp`
para `numero`, `float-exp` para `flotante` (el signo `-` forma parte del token)
y `string-exp` para `cadena`. El `begin` solo sirve aquí para mostrar los tres
literales en un mismo árbol. La cadena conserva sus comillas en el AST.

---

#### Ejemplo 1.5 — literales carácter, booleanos y `unit`

**Expresión concreta:**

```scheme
begin 'a'; true; false; unit end
```

**AST:**

```mermaid
graph TD
  A["begin-exp"]
  A --> P["primera: char-exp a"]
  A --> R["resto"]
  R --> R1["true-exp"]
  R --> R2["false-exp"]
  R --> R3["unit-exp"]
```

**Explicación:** `char-exp` guarda el carácter (con sus comillas simples, que el
evaluador quita). `true-exp`, `false-exp` y `unit-exp` no tienen campos: son
palabras reservadas, no identificadores.

---

#### Ejemplo 1.6 — `let` anidado

**Expresión concreta:**

```scheme
let x = 5 in let y = 7 in *(x, y) end end
```

**AST:**

```mermaid
graph TD
  A["let-exp"]
  A --> L["ligaduras"]
  L --> L1["ligadura-exp"]
  L1 --> L1a["id: x"]
  L1 --> L1b["int-exp 5"]
  A --> B["cuerpo: let-exp"]
  B --> BL["ligaduras"]
  BL --> BL1["ligadura-exp"]
  BL1 --> BL1a["id: y"]
  BL1 --> BL1b["int-exp 7"]
  B --> BB["cuerpo: prim-exp"]
  BB --> BBP["mult-prim"]
  BB --> BBA["args"]
  BBA --> BBX["identificador-exp x"]
  BBA --> BBY["identificador-exp y"]
```

**Explicación:** el cuerpo del `let` externo es otro `let-exp`. Por eso `x` es
visible en el `prim-exp` más interno, que usa `mult-prim` sobre dos
`identificador-exp`.

---

### 2.2 Almacén y control de flujo

#### Ejemplo 2.1 — `ref`, `set`, `deref` y `begin`

**Expresión concreta:**

```scheme
let c = ref(0) in begin set c := 5; deref(c) end end
```

**AST:**

```mermaid
graph TD
  A["let-exp"]
  A --> L["ligaduras"]
  L --> L1["ligadura-exp"]
  L1 --> L1a["id: c"]
  L1 --> L1b["ref-exp"]
  L1b --> L1c["int-exp 0"]
  A --> B["cuerpo: begin-exp"]
  B --> S["primera: set-exp"]
  S --> SI["izquierda: identificador-exp c"]
  S --> SD["derecha: int-exp 5"]
  B --> R["resto"]
  R --> D["deref-exp"]
  D --> DC["identificador-exp c"]
```

**Explicación:** `c` se liga a un `ref-exp` que envuelve el valor inicial. El
`begin-exp` separa la primera expresión (`set-exp`) del resto (lista con un
`deref-exp`). El `set-exp` recibe dos expresiones; el lado izquierdo es una
expresión que debe evaluar a una referencia.

---

#### Ejemplo 2.2 — `while`

**Expresión concreta:**

```scheme
let i = ref(0) in while <(deref(i), 3) do set i := +(deref(i), 1) end end
```

**AST:**

```mermaid
graph TD
  A["let-exp"]
  A --> L["ligadura-exp"]
  L --> La["id: i"]
  L --> Lb["ref-exp"]
  Lb --> Lc["int-exp 0"]
  A --> W["cuerpo: while-exp"]
  W --> C["condicion: prim-exp"]
  C --> CP["menor-prim"]
  C --> CA["args"]
  CA --> CD["deref-exp"]
  CD --> CI["identificador-exp i"]
  CA --> C3["int-exp 3"]
  W --> S["cuerpo: set-exp"]
  S --> SI["izquierda: identificador-exp i"]
  S --> SD["derecha: prim-exp"]
  SD --> SP["sum-prim"]
  SD --> SA["args"]
  SA --> SDD["deref-exp"]
  SDD --> SDI["identificador-exp i"]
  SA --> S1["int-exp 1"]
```

**Explicación:** `while-exp` tiene dos hijos: la condición (un `prim-exp`
relacional) y el cuerpo (un `set-exp`). El contador es un `ref-exp`, por eso
tanto la condición como el incremento pasan por `deref-exp`.

---

#### Ejemplo 2.3 — secuencia con `begin`

**Expresión concreta:**

```scheme
begin 1; 2; 3 end
```

**AST:**

```mermaid
graph TD
  A["begin-exp"]
  A --> P["primera: int-exp 1"]
  A --> R["resto"]
  R --> R1["int-exp 2"]
  R --> R2["int-exp 3"]
```

**Explicación:** `begin-exp` distingue la primera expresión del resto (una
lista). El valor del bloque es el de la última expresión.

---

#### Ejemplo 2.4 — `if` con varios `elif`

**Expresión concreta:**

```scheme
if false then 1 elif false then 2 elif true then 3 else 4 end
```

**AST:**

```mermaid
graph TD
  A["if-exp"]
  A --> T["prueba: false-exp"]
  A --> TH["entonces: int-exp 1"]
  A --> EL["elifs"]
  EL --> EL1["false-exp"]
  EL --> EL2["true-exp"]
  A --> EC["elif-cuerpos"]
  EC --> EC1["int-exp 2"]
  EC --> EC2["int-exp 3"]
  A --> S["sino: int-exp 4"]
```

**Explicación:** con dos `elif` las listas `elifs` y `elif-cuerpos` tienen dos
elementos cada una, emparejados por posición (la prueba 1 con el cuerpo 1). No
se crean `if-exp` anidados.

---

#### Ejemplo 2.5 — `while` con cuerpo `begin`

**Expresión concreta:**

```scheme
while false do begin 1; 2 end end
```

**AST:**

```mermaid
graph TD
  A["while-exp"]
  A --> C["condicion: false-exp"]
  A --> B["cuerpo: begin-exp"]
  B --> BP["primera: int-exp 1"]
  B --> BR["resto"]
  BR --> BR1["int-exp 2"]
```

**Explicación:** el cuerpo del `while` es una sola expresión; para ejecutar
varias se usa un `begin-exp`, que aquí cuelga del segundo hijo de `while-exp`.

---

#### Ejemplo 2.6 — `if` anidado

**Expresión concreta:**

```scheme
if true then if false then 1 else 2 end else 3 end
```

**AST:**

```mermaid
graph TD
  A["if-exp"]
  A --> T["prueba: true-exp"]
  A --> TH["entonces: if-exp"]
  TH --> TT["prueba: false-exp"]
  TH --> TE["entonces: int-exp 1"]
  TH --> TL["elifs: vacia"]
  TH --> TC["elif-cuerpos: vacia"]
  TH --> TS["sino: int-exp 2"]
  A --> EL["elifs: vacia"]
  A --> EC["elif-cuerpos: vacia"]
  A --> S["sino: int-exp 3"]
```

**Explicación:** un `if-exp` puede aparecer en cualquiera de sus ramas. Aquí el
interno es la rama `entonces` del externo; como ninguno tiene `elif`, sus dos
listas quedan vacías. El `end` de cada `if` permite saber a cuál pertenece el
`else`.

---

#### Ejemplo 2.7 — `while` anidado

**Expresión concreta:**

```scheme
while true do while false do 1 end end
```

**AST:**

```mermaid
graph TD
  A["while-exp"]
  A --> C["condicion: true-exp"]
  A --> B["cuerpo: while-exp"]
  B --> BC["condicion: false-exp"]
  B --> BB["cuerpo: int-exp 1"]
```

**Explicación:** el cuerpo de un `while-exp` es una expresión cualquiera, así
que puede ser otro `while-exp`. El interno tiene su propia condición y cuerpo.

---

#### Ejemplo 2.8 — referencia a una referencia

**Expresión concreta:**

```scheme
let r = ref(ref(1)) in deref(deref(r)) end
```

**AST:**

```mermaid
graph TD
  A["let-exp"]
  A --> L["ligadura-exp"]
  L --> Li["id: r"]
  L --> R1["ref-exp"]
  R1 --> R2["ref-exp"]
  R2 --> R3["int-exp 1"]
  A --> B["cuerpo: deref-exp"]
  B --> B2["deref-exp"]
  B2 --> B3["identificador-exp r"]
```

**Explicación:** `ref-exp` y `deref-exp` envuelven una sola expresión y se
pueden anidar. Aquí `r` guarda una referencia cuyo contenido es otra
referencia; hacen falta dos `deref-exp` para llegar al entero 1.

---

### 2.3 Procedimientos, recursión y tipos

#### Ejemplo 3.1 — `proc` y `apply`

**Expresión concreta:**

```scheme
let f = proc (x: int) +(x, 1) end in apply f(41) end
```

**AST:**

```mermaid
graph TD
  A["let-exp"]
  A --> L["ligadura-exp"]
  L --> La["id: f"]
  L --> P["proc-exp"]
  P --> PP["parametros"]
  PP --> PU["un-parametro"]
  PU --> PUi["id: x"]
  PU --> PUt["type-int"]
  P --> PB["cuerpo: prim-exp"]
  PB --> PBP["sum-prim"]
  PB --> PBA["args"]
  PBA --> PBX["identificador-exp x"]
  PBA --> PB1["int-exp 1"]
  A --> AP["cuerpo: apply-exp"]
  AP --> AO["operador: identificador-exp f"]
  AP --> AA["args"]
  AA --> A41["int-exp 41"]
```

**Explicación:** `proc-exp` guarda la lista de `un-parametro` (nombre y tipo
declarado) y el cuerpo. `apply-exp` tiene el operador (una expresión) y la
lista de argumentos. Al evaluar, `proc-exp` produce una clausura con el
ambiente donde se creó.

---

#### Ejemplo 3.2 — `letrec` con una función

**Expresión concreta:**

```scheme
letrec int cuenta (n: int) =
  if ==(n, 0) then 0 else apply cuenta(-(n, 1)) end
in apply cuenta(3) end
```

**AST:**

```mermaid
graph TD
  A["letrec-exp"]
  A --> T["tipos"]
  T --> T1["type-int"]
  A --> N["nombres: cuenta"]
  A --> P["parametros"]
  P --> P1["lista de parametros"]
  P1 --> P1a["un-parametro: n, type-int"]
  A --> C["cuerpos"]
  C --> IF["if-exp"]
  IF --> IT["prueba: prim-exp"]
  IT --> ITP["igual-prim"]
  IT --> ITA["args"]
  ITA --> ITn["identificador-exp n"]
  ITA --> IT0["int-exp 0"]
  IF --> IE["entonces: int-exp 0"]
  IF --> IL["elifs: vacia"]
  IF --> IC["elif-cuerpos: vacia"]
  IF --> IS["sino: apply-exp"]
  IS --> ISO["operador: identificador-exp cuenta"]
  IS --> ISA["args"]
  ISA --> ISM["prim-exp"]
  ISM --> ISMP["minus-prim"]
  ISM --> ISMA["args"]
  ISMA --> ISMn["identificador-exp n"]
  ISMA --> ISM1["int-exp 1"]
  A --> B["cuerpo: apply-exp"]
  B --> BO["operador: identificador-exp cuenta"]
  B --> BA["args"]
  BA --> B3["int-exp 3"]
```

**Explicación:** `letrec-exp` guarda cinco listas paralelas (tipos de retorno,
nombres, parámetros, cuerpos) y el cuerpo del `letrec`. `parametros` es una
lista de listas: una por función. La llamada recursiva es un `apply-exp` dentro
de la rama `sino`; como no hay `elif`, las dos listas de `elif` quedan vacías.

---

#### Ejemplo 3.3 — `letrec` con dos funciones

**Expresión concreta:**

```scheme
letrec bool par (n: int) = true
       bool impar (n: int) = apply par(n)
in apply impar(1) end
```

**AST:**

```mermaid
graph TD
  A["letrec-exp"]
  A --> T["tipos"]
  T --> T1["type-bool"]
  T --> T2["type-bool"]
  A --> N["nombres: par, impar"]
  A --> P["parametros"]
  P --> P1["un-parametro: n, type-int"]
  P --> P2["un-parametro: n, type-int"]
  A --> C["cuerpos"]
  C --> C1["true-exp"]
  C --> C2["apply-exp"]
  C2 --> C2o["operador: identificador-exp par"]
  C2 --> C2a["args"]
  C2a --> C2n["identificador-exp n"]
  A --> B["cuerpo: apply-exp"]
  B --> Bo["operador: identificador-exp impar"]
  B --> Ba["args"]
  Ba --> B1["int-exp 1"]
```

**Explicación:** al declarar dos funciones, cada una de las listas paralelas
tiene dos elementos, en el mismo orden (`par` en la posición 1 e `impar` en la
2). La segunda función puede mencionar a la primera porque el evaluador crea
un solo ambiente recursivo para todas.

---

#### Ejemplo 3.4 — tipos compuestos en los parámetros

**Expresión concreta:**

```scheme
proc (r: ref(int), g: (int, bool -> unit)) r end
```

**AST:**

```mermaid
graph TD
  A["proc-exp"]
  A --> P["parametros"]
  P --> P1["un-parametro"]
  P1 --> P1i["id: r"]
  P1 --> P1t["type-ref"]
  P1t --> P1ti["type-int"]
  P --> P2["un-parametro"]
  P2 --> P2i["id: g"]
  P2 --> P2t["type-tipo"]
  P2t --> P2a["tipos-args"]
  P2a --> P2a1["type-int"]
  P2a --> P2a2["type-bool"]
  P2t --> P2r["tipo-res: type-unit"]
  A --> B["cuerpo: identificador-exp r"]
```

**Explicación:** los tipos también son AST. `ref(int)` es un `type-ref` que
envuelve a `type-int`, y el tipo de procedimiento `(int, bool -> unit)` es un
`type-tipo` con la lista de tipos de los argumentos y el tipo de retorno.

---

#### Ejemplo 3.5 — recursión mutua (`par` / `impar`)

**Expresión concreta:**

```scheme
letrec bool par (n: int) = if ==(n, 0) then true else apply impar(-(n, 1)) end
       bool impar (n: int) = if ==(n, 0) then false else apply par(-(n, 1)) end
in apply par(10) end
```

**AST:**

```mermaid
graph TD
  A["letrec-exp"]
  A --> T["tipos"]
  T --> T1["type-bool"]
  T --> T2["type-bool"]
  A --> N["nombres: par, impar"]
  A --> P["parametros"]
  P --> P1["un-parametro: n, type-int"]
  P --> P2["un-parametro: n, type-int"]
  A --> C["cuerpos"]
  C --> I1["if-exp"]
  I1 --> I1t["prueba: prim-exp igual-prim con n y int-exp 0"]
  I1 --> I1e["entonces: true-exp"]
  I1 --> I1l["elifs y elif-cuerpos: vacias"]
  I1 --> I1s["sino: apply-exp"]
  I1s --> I1so["operador: identificador-exp impar"]
  I1s --> I1sa["args: prim-exp minus-prim con n y int-exp 1"]
  C --> I2["if-exp"]
  I2 --> I2t["prueba: prim-exp igual-prim con n y int-exp 0"]
  I2 --> I2e["entonces: false-exp"]
  I2 --> I2l["elifs y elif-cuerpos: vacias"]
  I2 --> I2s["sino: apply-exp"]
  I2s --> I2so["operador: identificador-exp par"]
  I2s --> I2sa["args: prim-exp minus-prim con n y int-exp 1"]
  A --> B["cuerpo: apply-exp"]
  B --> Bo["operador: identificador-exp par"]
  B --> Ba["args: int-exp 10"]
```

**Explicación:** `letrec-exp` guarda las dos funciones en listas paralelas
(`tipos`, `nombres`, `parametros`, `cuerpos`). Cada cuerpo es un `if-exp` cuya
rama `sino` llama a la otra función con un `apply-exp`: `par` menciona a
`impar` y viceversa. Esto funciona porque el evaluador construye un único
`ambiente-recursivo` con ambos nombres. Para no repetir subárboles idénticos,
las pruebas y los argumentos `-(n, 1)` se resumen en una sola caja, con la
misma estructura que en el ejemplo 3.2.

---

#### Ejemplo 3.6 — aplicar un `proc` directamente

**Expresión concreta:**

```scheme
apply proc (x: int) *(x, 2) end (21)
```

**AST:**

```mermaid
graph TD
  A["apply-exp"]
  A --> O["operador: proc-exp"]
  O --> OP["parametros"]
  OP --> OPU["un-parametro: x, type-int"]
  O --> OB["cuerpo: prim-exp"]
  OB --> OBP["mult-prim"]
  OB --> OBA["args"]
  OBA --> OBX["identificador-exp x"]
  OBA --> OB2["int-exp 2"]
  A --> R["args"]
  R --> R1["int-exp 21"]
```

**Explicación:** el operador de un `apply-exp` es una expresión cualquiera, no
solo un identificador. Aquí es un `proc-exp` creado en el mismo lugar donde se
aplica: la clausura se crea y se invoca de inmediato.

---

#### Ejemplo 3.7 — procedimiento que devuelve un procedimiento

**Expresión concreta:**

```scheme
proc (x: int) proc (y: int) +(x, y) end end
```

**AST:**

```mermaid
graph TD
  A["proc-exp"]
  A --> P["parametros"]
  P --> P1["un-parametro: x, type-int"]
  A --> B["cuerpo: proc-exp"]
  B --> BP["parametros"]
  BP --> BP1["un-parametro: y, type-int"]
  B --> BB["cuerpo: prim-exp"]
  BB --> BBP["sum-prim"]
  BB --> BBA["args"]
  BBA --> BBX["identificador-exp x"]
  BBA --> BBY["identificador-exp y"]
```

**Explicación:** el cuerpo de un `proc-exp` es otro `proc-exp`. La clausura
interna usa `x`, que viene del ambiente de la externa, y `y`, su propio
parámetro.

---

#### Ejemplo 3.8 — `letrec` con tres funciones

**Expresión concreta:**

```scheme
letrec int a (n: int) = apply b(n)
       int b (n: int) = apply c(n)
       int c (n: int) = n
in apply a(1) end
```

**AST:**

```mermaid
graph TD
  A["letrec-exp"]
  A --> T["tipos: type-int, type-int, type-int"]
  A --> N["nombres: a, b, c"]
  A --> P["parametros"]
  P --> P1["un-parametro: n, type-int"]
  P --> P2["un-parametro: n, type-int"]
  P --> P3["un-parametro: n, type-int"]
  A --> C["cuerpos"]
  C --> C1["apply-exp"]
  C1 --> C1o["operador: identificador-exp b"]
  C1 --> C1a["args: identificador-exp n"]
  C --> C2["apply-exp"]
  C2 --> C2o["operador: identificador-exp c"]
  C2 --> C2a["args: identificador-exp n"]
  C --> C3["identificador-exp n"]
  A --> B["cuerpo: apply-exp"]
  B --> Bo["operador: identificador-exp a"]
  B --> Ba["args: int-exp 1"]
```

**Explicación:** cada lista paralela tiene tres elementos, uno por función, en
el orden de declaración. Cada cuerpo puede referirse a cualquier función del
mismo `letrec`: `a` llama a `b`, `b` a `c` y `c` devuelve su parámetro.

---

### 2.4 Registros

#### Ejemplo 4.1 — declaración y construcción

**Expresión concreta:**

```scheme
record Punto { x: int, y: int }
new Punto { x = 1, y = 2 }
```

**AST:**

```mermaid
graph TD
  PG["un-programa"]
  PG --> D["decls"]
  D --> RD["decl-program"]
  RD --> RN["nombre: Punto"]
  RD --> RC["campos"]
  RC --> C1["un-campo: x, type-int"]
  RC --> C2["un-campo: y, type-int"]
  PG --> N["exp: new-exp"]
  N --> NN["nombre: Punto"]
  N --> NC["campos"]
  NC --> L1["ligadura-exp"]
  L1 --> L1a["id: x"]
  L1 --> L1b["int-exp 1"]
  NC --> L2["ligadura-exp"]
  L2 --> L2a["id: y"]
  L2 --> L2b["int-exp 2"]
```

**Explicación:** el programa tiene una declaración (`decl-program`, con una
lista de `un-campo`: nombre y tipo) y una expresión. `new-exp` reutiliza
`ligadura-exp` para sus campos, de modo que el orden en que se escriben puede
ser distinto al de la declaración.

---

#### Ejemplo 4.2 — acceso a un campo

**Expresión concreta:**

```scheme
record Punto { x: int }
field(new Punto { x = 1 }, x)
```

**AST:**

```mermaid
graph TD
  PG["un-programa"]
  PG --> D["decls"]
  D --> RD["decl-program"]
  RD --> RN["nombre: Punto"]
  RD --> RC["campos"]
  RC --> C1["un-campo: x, type-int"]
  PG --> F["exp: field-exp"]
  F --> FR["registro: new-exp"]
  FR --> FRN["nombre: Punto"]
  FR --> FRC["campos"]
  FRC --> L1["ligadura-exp"]
  L1 --> L1a["id: x"]
  L1 --> L1b["int-exp 1"]
  F --> FC["campo: x"]
```

**Explicación:** `field-exp` tiene como primer hijo una expresión que debe
evaluar a un registro (aquí un `new-exp`) y como segundo el nombre del campo,
que es un símbolo y no una expresión.

---

#### Ejemplo 4.3 — mutar un campo por su celda

**Expresión concreta:**

```scheme
record Caja { valor: ref(int) }
let c = new Caja { valor = ref(1) } in set field(c, valor) := 2 end
```

**AST:**

```mermaid
graph TD
  PG["un-programa"]
  PG --> D["decls"]
  D --> RD["decl-program"]
  RD --> RN["nombre: Caja"]
  RD --> RC["campos"]
  RC --> C1["un-campo"]
  C1 --> C1i["id: valor"]
  C1 --> C1t["type-ref"]
  C1t --> C1ti["type-int"]
  PG --> L["exp: let-exp"]
  L --> LL["ligadura-exp"]
  LL --> LLi["id: c"]
  LL --> LLn["new-exp"]
  LLn --> LLnn["nombre: Caja"]
  LLn --> LLnc["ligadura-exp"]
  LLnc --> LLnci["id: valor"]
  LLnc --> LLncr["ref-exp"]
  LLncr --> LLncl["int-exp 1"]
  L --> S["cuerpo: set-exp"]
  S --> SF["izquierda: field-exp"]
  SF --> SFc["registro: identificador-exp c"]
  SF --> SFf["campo: valor"]
  S --> SD["derecha: int-exp 2"]
```

**Explicación:** el campo `valor` se declara como `ref(int)` y se inicializa con
un `ref-exp`. Como `set-exp` acepta cualquier expresión a la izquierda, un
`field-exp` puede ir ahí: el `set` escribe en la celda que guarda el campo, y
el registro en sí no cambia.

---

### 2.5 Transacciones

#### Ejemplo 5.1 — aborto atrapado por el manejador

**Expresión concreta:**

```scheme
atomic abort("boom") onfail (m) m end
```

**AST:**

```mermaid
graph TD
  A["atomic-exp"]
  A --> B["body: abort-exp"]
  B --> BS["string-exp boom"]
  A --> I["id: m"]
  A --> F["final-exp: identificador-exp m"]
```

**Explicación:** `atomic-exp` tiene tres hijos: el cuerpo (`body`), el
identificador que recibirá el mensaje (`id`) y el manejador `onfail`
(`final-exp`). El cuerpo es un `abort-exp` cuyo argumento es una cadena. Al
evaluar, el aborto revierte el almacén y el manejador se evalúa con `m`
ligado a la cadena del aborto. (En el AST la cadena conserva las comillas.)

---

#### Ejemplo 5.2 — escritura dentro de una transacción

**Expresión concreta:**

```scheme
let x = ref(1) in atomic set x := 5 onfail (m) unit end end
```

**AST:**

```mermaid
graph TD
  A["let-exp"]
  A --> L["ligadura-exp"]
  L --> Li["id: x"]
  L --> Lr["ref-exp"]
  Lr --> Ln["int-exp 1"]
  A --> T["cuerpo: atomic-exp"]
  T --> TB["body: set-exp"]
  TB --> TBi["izquierda: identificador-exp x"]
  TB --> TBd["derecha: int-exp 5"]
  T --> TI["id: m"]
  T --> TF["final-exp: unit-exp"]
```

**Explicación:** el cuerpo de `atomic-exp` puede ser cualquier expresión, aquí
un `set-exp`. Como el cuerpo no aborta, la transacción se confirma y `x` queda
en 5; el manejador `unit-exp` no llega a evaluarse.

---

#### Ejemplo 5.3 — transacciones anidadas

**Expresión concreta:**

```scheme
atomic atomic abort("a") onfail (m) abort("b") end onfail (m2) m2 end
```

**AST:**

```mermaid
graph TD
  P["atomic-exp"]
  P --> PB["body: atomic-exp"]
  PB --> HB["body: abort-exp"]
  HB --> HBs["string-exp a"]
  PB --> HI["id: m"]
  PB --> HF["final-exp: abort-exp"]
  HF --> HFs["string-exp b"]
  P --> PI["id: m2"]
  P --> PF["final-exp: identificador-exp m2"]
```

**Explicación:** el cuerpo del `atomic-exp` externo es otro `atomic-exp`. La
hija aborta con `"a"` y su manejador aborta de nuevo con `"b"`; como ese segundo
aborto ocurre al evaluar el manejador, lo atrapa la transacción padre, cuyo
manejador devuelve `"b"` a través de `m2`.

---

#### Ejemplo 5.4 — el padre aborta después de que la hija confirmó

**Expresión concreta:**

```scheme
let b = ref(1) in
  atomic
    begin
      atomic set b := 9 onfail (m) unit end;
      abort("padre")
    end
  onfail (m) unit end
end
```

**AST:**

```mermaid
graph TD
  A["let-exp"]
  A --> L["ligadura-exp"]
  L --> Li["id: b"]
  L --> Lr["ref-exp"]
  Lr --> Ln["int-exp 1"]
  A --> P["cuerpo: atomic-exp (padre)"]
  P --> PB["body: begin-exp"]
  PB --> H["primera: atomic-exp (hija)"]
  H --> HB["body: set-exp"]
  HB --> HBi["izquierda: identificador-exp b"]
  HB --> HBd["derecha: int-exp 9"]
  H --> HI["id: m"]
  H --> HF["final-exp: unit-exp"]
  PB --> PR["resto"]
  PR --> AB["abort-exp"]
  AB --> ABs["string-exp padre"]
  P --> PI["id: m"]
  P --> PF["final-exp: unit-exp"]
```

**Explicación:** la transacción hija es la primera expresión del `begin-exp`
que forma el cuerpo de la padre. La hija termina sin abortar y confirma su
escritura, pero el `abort-exp` siguiente pertenece a la padre, que revierte
todo lo hecho en su bloque, incluida la escritura ya confirmada por la hija.
El resultado de `b` vuelve a ser 1.

---

#### Ejemplo 5.5 — la hija aborta y la padre sigue

**Expresión concreta:**

```scheme
atomic
  begin
    atomic abort("hija") onfail (m) unit end;
    1
  end
onfail (m) 0 end
```

**AST:**

```mermaid
graph TD
  P["atomic-exp (padre)"]
  P --> PB["body: begin-exp"]
  PB --> H["primera: atomic-exp (hija)"]
  H --> HB["body: abort-exp"]
  HB --> HBs["string-exp hija"]
  H --> HI["id: m"]
  H --> HF["final-exp: unit-exp"]
  PB --> PR["resto"]
  PR --> R1["int-exp 1"]
  P --> PI["id: m"]
  P --> PF["final-exp: int-exp 0"]
```

**Explicación:** el aborto ocurre dentro de la hija, y su manejador `unit-exp`
lo atrapa, por lo que solo se revierte la hija. El `begin-exp` del padre sigue
con `int-exp 1` y la padre confirma, de modo que el manejador `0` de la padre
no llega a evaluarse.

---

### 2.6 Tipos como parte del AST

Los tipos se escriben en parámetros, en los tipos de retorno de `letrec` y en
los campos de un `record`, y cada uno es un nodo del AST (`type-int`,
`type-ref`, `type-tipo`, `type-identificador`...). El ejemplo 3.4 ya ilustra
`type-ref` y `type-tipo`; los siguientes completan el catálogo.

#### Ejemplo 6.1 — los seis tipos básicos

**Expresión concreta:**

```scheme
proc (a: int, b: float, c: string, d: char, e: bool, u: unit) u end
```

**AST:**

```mermaid
graph TD
  A["proc-exp"]
  A --> P["parametros"]
  P --> P1["un-parametro: a, type-int"]
  P --> P2["un-parametro: b, type-float"]
  P --> P3["un-parametro: c, type-string"]
  P --> P4["un-parametro: d, type-char"]
  P --> P5["un-parametro: e, type-bool"]
  P --> P6["un-parametro: u, type-unit"]
  A --> B["cuerpo: identificador-exp u"]
```

**Explicación:** cada `un-parametro` guarda el nombre y un constructor de tipo
sin campos, uno por cada tipo básico del lenguaje.

---

#### Ejemplo 6.2 — tipo de registro y referencias anidadas

**Expresión concreta:**

```scheme
record Caja { valor: ref(int) }
proc (c: Caja, r: ref(ref(bool))) c end
```

**AST:**

```mermaid
graph TD
  PG["un-programa"]
  PG --> D["decls"]
  D --> RD["decl-program"]
  RD --> RN["nombre: Caja"]
  RD --> RC["campos"]
  RC --> C1["un-campo"]
  C1 --> C1i["id: valor"]
  C1 --> C1t["type-ref"]
  C1t --> C1ti["type-int"]
  PG --> E["exp: proc-exp"]
  E --> EP["parametros"]
  EP --> P1["un-parametro"]
  P1 --> P1i["id: c"]
  P1 --> P1t["type-identificador Caja"]
  EP --> P2["un-parametro"]
  P2 --> P2i["id: r"]
  P2 --> P2t["type-ref"]
  P2t --> P2t2["type-ref"]
  P2t2 --> P2t3["type-bool"]
  E --> EB["cuerpo: identificador-exp c"]
```

**Explicación:** el nombre de un registro usado como tipo es un
`type-identificador`; el chequeador lo resuelve contra los `decl-program`
declarados. `ref(ref(bool))` es un `type-ref` dentro de otro `type-ref`. El
campo `valor` de la declaración también usa un tipo (`type-ref`).

---

#### Ejemplo 6.3 — tipos de procedimiento anidados y sin argumentos

**Expresión concreta:**

```scheme
proc (h: (int -> (int -> bool)), k: ( -> int)) k end
```

**AST:**

```mermaid
graph TD
  A["proc-exp"]
  A --> P["parametros"]
  P --> P1["un-parametro"]
  P1 --> P1i["id: h"]
  P1 --> P1t["type-tipo"]
  P1t --> P1a["tipos-args"]
  P1a --> P1a1["type-int"]
  P1t --> P1r["tipo-res: type-tipo"]
  P1r --> P1ra["tipos-args"]
  P1ra --> P1ra1["type-int"]
  P1r --> P1rr["tipo-res: type-bool"]
  P --> P2["un-parametro"]
  P2 --> P2i["id: k"]
  P2 --> P2t["type-tipo"]
  P2t --> P2a["tipos-args: vacia"]
  P2t --> P2r["tipo-res: type-int"]
  A --> B["cuerpo: identificador-exp k"]
```

**Explicación:** `type-tipo` guarda la lista de tipos de los argumentos y el
tipo de retorno, que puede ser otro `type-tipo` (procedimiento que devuelve un
procedimiento). Un procedimiento sin argumentos tiene la lista `tipos-args`
vacía.

---

### 2.7 Primitivas relacionales, booleanas, de cadenas, conversión y salida

#### Ejemplo 7.1 — relacional sobre una operación aritmética

**Expresión concreta:**

```scheme
>=(+(1, 2), 3)
```

**AST:**

```mermaid
graph TD
  A["prim-exp"]
  A --> P["mayorigual-prim"]
  A --> R["args"]
  R --> S["prim-exp"]
  S --> SP["sum-prim"]
  S --> SA["args"]
  SA --> S1["int-exp 1"]
  SA --> S2["int-exp 2"]
  R --> T["int-exp 3"]
```

**Explicación:** el primer argumento de la relacional es una suma, es decir
otro `prim-exp`. La primitiva se escribe antes de los paréntesis y no es un
nodo de expresión, sino el campo `prim` de `prim-exp`.

---

#### Ejemplo 7.2 — booleanas sobre comparaciones

**Expresión concreta:**

```scheme
or(!=(1, 2), ==("a", "b"))
```

**AST:**

```mermaid
graph TD
  A["prim-exp"]
  A --> P["or-prim"]
  A --> R["args"]
  R --> D["prim-exp"]
  D --> DP["no-es-igual-prim"]
  D --> DA["args"]
  DA --> D1["int-exp 1"]
  DA --> D2["int-exp 2"]
  R --> E["prim-exp"]
  E --> EP["igual-prim"]
  E --> EA["args"]
  EA --> E1["string-exp a"]
  EA --> E2["string-exp b"]
```

**Explicación:** `or-prim` recibe dos `prim-exp` cuyas primitivas son
`no-es-igual-prim` e `igual-prim`. La igualdad puede aplicarse a enteros o a
cadenas; el AST es el mismo, y es el chequeador el que valida los tipos.

---

#### Ejemplo 7.3 — `concat`

**Expresión concreta:**

```scheme
concat("ho", "la")
```

**AST:**

```mermaid
graph TD
  A["prim-exp"]
  A --> P["concat-prim"]
  A --> R["args"]
  R --> R1["string-exp ho"]
  R --> R2["string-exp la"]
```

**Explicación:** `concat-prim` recibe dos argumentos de tipo cadena, ambos
`string-exp`.

---

#### Ejemplo 7.4 — `length` sobre una cadena construida

**Expresión concreta:**

```scheme
length(concat("a", "b"))
```

**AST:**

```mermaid
graph TD
  A["prim-exp"]
  A --> P["length-prim"]
  A --> R["args"]
  R --> C["prim-exp"]
  C --> CP["concat-prim"]
  C --> CA["args"]
  CA --> C1["string-exp a"]
  CA --> C2["string-exp b"]
```

**Explicación:** `length-prim` tiene un único argumento, que aquí es otro
`prim-exp` (`concat`). Las primitivas pueden anidarse porque sus argumentos son
expresiones cualesquiera.

---

#### Ejemplo 7.5 — conversiones `to-string` y `to-number`

**Expresión concreta:**

```scheme
to-number(to-string(5))
```

**AST:**

```mermaid
graph TD
  A["prim-exp"]
  A --> P["to-number-prim"]
  A --> R["args"]
  R --> S["prim-exp"]
  S --> SP["to-string-prim"]
  S --> SA["args"]
  SA --> S5["int-exp 5"]
```

**Explicación:** las dos conversiones son primitivas de un solo argumento.
`to-string` convierte el entero 5 en una cadena y `to-number` la convierte de
nuevo en número; en el AST son dos `prim-exp` encadenados.

---

#### Ejemplo 7.6 — `print`

**Expresión concreta:**

```scheme
begin print("hola"); 1 end
```

**AST:**

```mermaid
graph TD
  A["begin-exp"]
  A --> P["primera: prim-exp"]
  P --> PP["print-prim"]
  P --> PA["args"]
  PA --> PS["string-exp hola"]
  A --> R["resto"]
  R --> R1["int-exp 1"]
```

**Explicación:** `print` es una primitiva más (`print-prim`) y no una forma
sintáctica propia. Escribe la cadena en pantalla y devuelve `unit`; por eso se
usa como una expresión de efecto dentro de un `begin-exp`.

---

## 3. Traza de evaluación

Se evalúa un programa en el que una clausura recuerda el ambiente donde se
creó, no el ambiente donde se aplica. Las extensiones de ambiente son
`ambiente-extendido(nombres, valores, amb)`.

**Expresión a evaluar:**

```scheme
let n = 10 in
  let f = proc (x: int) +(x, n) end in
    let n = 99 in
      apply f(1)
    end
  end
end
```

**Ambiente inicial:** $\rho_0 = \text{empty-env}$ (el programa no tiene
identificadores libres).

**Pasos de la traza:**

1. $\text{value-of}(\texttt{let-exp}(\ldots n = 10 \ldots),\ \rho_0)$
2. $\quad \text{value-of}(\texttt{int-exp}\ 10,\ \rho_0) \rightarrow 10$
3. $\quad \rho_1 = \texttt{ambiente-extendido}((n),\ (10),\ \rho_0)$
4. $\quad \text{value-of}(\texttt{let-exp}(\ldots f = \texttt{proc-exp}(\ldots) \ldots),\ \rho_1)$
5. $\quad\quad \text{value-of}(\texttt{proc-exp}((x{:}\,\texttt{int}),\ {+}(x, n)),\ \rho_1) \rightarrow c = \langle (x),\ {+}(x, n),\ \rho_1 \rangle$
6. $\quad\quad \rho_2 = \texttt{ambiente-extendido}((f),\ (c),\ \rho_1)$
7. $\quad\quad \text{value-of}(\texttt{let-exp}(\ldots n = 99 \ldots),\ \rho_2)$
8. $\quad\quad\quad \text{value-of}(\texttt{int-exp}\ 99,\ \rho_2) \rightarrow 99$
9. $\quad\quad\quad \rho_3 = \texttt{ambiente-extendido}((n),\ (99),\ \rho_2)$
10. $\quad\quad\quad \text{value-of}(\texttt{apply-exp}(f, (1)),\ \rho_3)$
11. $\quad\quad\quad\quad \text{value-of}(f,\ \rho_3) \rightarrow c$
12. $\quad\quad\quad\quad \text{value-of}(1,\ \rho_3) \rightarrow 1$
13. $\quad\quad\quad\quad \rho_4 = \texttt{ambiente-extendido}((x),\ (1),\ \rho_1)$ (se extiende el ambiente de la clausura, $\rho_1$, no $\rho_3$)
14. $\quad\quad\quad\quad \text{value-of}({+}(x, n),\ \rho_4)$
15. $\quad\quad\quad\quad\quad \text{value-of}(x,\ \rho_4) \rightarrow 1,\quad \text{value-of}(n,\ \rho_4) \rightarrow 10$ (el `n` visible desde $\rho_4$ es el de $\rho_1$)
16. $\quad\quad\quad\quad\quad \rightarrow 1 + 10 = 11$
17. $\quad \rightarrow 11$

**Resultado final:** `11`.

**Diagrama de la cadena de ambientes** (flechas del ambiente que extiende hacia
el ambiente extendido; ambas cadenas terminan en el ambiente vacío):

```mermaid
graph LR
  E3["ρ3: n=99"] -->|extiende| E2["ρ2: f=clausura"]
  E2 -->|extiende| E1["ρ1: n=10"]
  E4["ρ4: x=1"] -->|extiende| E1
  E1 -->|extiende| E0["ρ0: empty-env"]
  classDef empty fill:#eee,stroke:#888,color:#555;
  class E0 empty;
```

**Explicación:** $\rho_3$ es el ambiente donde se aplica `f` y tiene `n = 99`,
pero la clausura guardó $\rho_1$, donde `n = 10`. Al aplicar, el evaluador
extiende $\rho_1$ con `x = 1` para obtener $\rho_4$, y por eso la suma da 11 y
no 100. Es alcance estático (léxico).

---

## 4. Estado del almacén en una transacción

El programa escribe una celda existente dentro de un `atomic`, crea una celda
nueva y aborta. Al revertir, la celda escrita recupera su valor anterior y la
creada dentro de la transacción desaparece.

**Programa:**

```text
let x = ref(1), y = ref(5) in
  begin
    atomic
      begin
        set x := 2;
        ref(7);
        abort("fallo")
      end
    onfail (m) 0 end;
    deref(x)
  end
end
```

Cada `ref(...)` reserva una ubicación en el almacén y devuelve la lista
`(referencia ubicacion)`. Por eso `x` queda ligada a `(referencia 0)` e `y` a
`(referencia 1)`.

```mermaid
graph TD
  L["let-exp"]
  L --> L1["ligadura-exp: x"]
  L1 --> L1r["ref-exp"]
  L1r --> L1n["int-exp 1"]
  L --> L2["ligadura-exp: y"]
  L2 --> L2r["ref-exp"]
  L2r --> L2n["int-exp 5"]
  L --> B["cuerpo: begin-exp"]
  B --> A["primera: atomic-exp"]
  A --> AB["body: begin-exp"]
  AB --> S1["primera: set-exp"]
  S1 --> S1i["izquierda: identificador-exp x"]
  S1 --> S1d["derecha: int-exp 2"]
  AB --> R1["resto"]
  R1 --> R1a["ref-exp"]
  R1a --> R1an["int-exp 7"]
  R1 --> R1b["abort-exp"]
  R1b --> R1bs["string-exp fallo"]
  A --> AI["id: m"]
  A --> AF["final-exp: int-exp 0"]
  B --> BR["resto"]
  BR --> D["deref-exp"]
  D --> Di["identificador-exp x"]
```
**Explicación:** el let-exp liga x e y a dos ref-exp; el cuerpo es un begin-exp cuya primera expresión es el atomic-exp (con body = begin-exp de tres expresiones: set-exp, ref-exp, abort-exp; id = m; final-exp = int-exp 0) y cuyo resto es el deref-exp final.

**Antes de entrar al bloque:**

```mermaid
graph LR
  subgraph almacen_0 [Almacén al entrar]
    c0["0: 1"]
    c1["1: 5"]
  end
```

**Dentro del bloque, con las escrituras hechas** (después de
`begin-transaction!`, `set x := 2` y `ref(7)`):

```mermaid
graph LR
  subgraph almacen_1 [Almacén dentro del bloque]
    d0["0: 2"]
    d1["1: 5"]
    d2["2: 7 (celda creada adentro)"]
  end
  subgraph diario [Registro de la transacción]
    r0["0 → 1 (valor anterior)"]
    r1["2 → creada en la transacción"]
  end
  classDef nuevo fill:#fff3cd,stroke:#b8860b;
  class d0,d2 nuevo;
```

**Después de revertir:**

```mermaid
graph LR
  subgraph almacen_2 [Almacén tras revertir]
    e0["0: 1"]
    e1["1: 5"]
  end
```

**Explicación:** `atomic-exp` llama a `begin-transaction!` y evalúa el cuerpo.
`set x := 2` modifica la ubicación 0, así que el registro guarda su valor
anterior (1); `ref(7)` crea la ubicación 2, que el registro anota como creada
dentro de la transacción. Al evaluarse `abort("fallo")` se lanza la señal
`(value-abort "fallo")`; el manejador de `atomic-exp` la atrapa y llama a
`rollback-transaction!`, que devuelve la ubicación 0 a 1 y elimina la 2. El
almacén queda idéntico al de antes de entrar (`0: 1`, `1: 5`). Después se
evalúa el manejador `onfail`, que devuelve `0`, y el `deref(x)` final lee 1,
que es el resultado del programa. Si el cuerpo termina sin abortar, se llama a
`commit-transaction!` y las escrituras se conservan; si ocurre cualquier otro
error (por ejemplo una división por cero), también se revierte y el error se
vuelve a lanzar.

---

## 5. Referencias

- Friedman, D. P., & Wand, M. *Essentials of Programming Languages*,
  3.ª ed., MIT Press, 2008. Secciones 2.5 (tipos de datos y ASTs),
  2.2 (ambientes), 3.2 a 3.4 (especificación del evaluador, `let`, `proc`,
  `letrec`) y 4.2 (referencias y almacén).

