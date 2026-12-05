# Rešenja zadataka

## Zadatak 1

Funkcija `simplify` pojednostavljuje iskaznu formulu primenom logičkih jednakosti koje uključuju konstante `TRUE` i `FALSE`. Cilj je da se konstante uklone iz složenih formula kad god je to moguće, uz očuvanje logičke ekvivalencije.

Na primer, koristimo jednakosti:

```text
~T = F                     ~F = T
A /\ T = A                 A /\ F = F
A \/ T = T                 A \/ F = A
T => A = A                 F => A = T
A => T = T                 A => F = ~A
T <=> A = A                F <=> A = ~A
```

Konstante i promenljive vraćaju se nepromenjene. Kod složenih formula najpre se rekurzivno pojednostavljuju podformule, a zatim se na dobijeni rezultat primenjuju odgovarajuća pravila.

Za negaciju koristimo:

```haskell
simplify (Not f) = case (simplify f) of
    TRUE -> FALSE
    FALSE -> TRUE
    f' -> Not f'
```

Dakle, najpre pojednostavljujemo `f`. Ako dobijemo konstantu, možemo odmah izračunati njenu negaciju. U suprotnom zadržavamo negaciju pojednostavljene podformule.

Slično, za konjunkciju važi:

```haskell
simplify (And f g) = case (simplify f, simplify g) of
    (FALSE, _) -> FALSE
    (_, FALSE) -> FALSE
    (TRUE, g') -> g'
    (f', TRUE) -> f'
    (f', g') -> And f' g'
```

Ako je bilo koja podformula netačna, cela konjunkcija je netačna. Ako je jedna podformula tačna, rezultat je druga podformula. U preostalom slučaju zadržavamo konjunkciju.

Za disjunkciju važe dualna pravila: dovoljno je da jedan operand bude `TRUE` da rezultat bude `TRUE`, dok se operand `FALSE` može izostaviti. Implikacija i ekvivalencija se uprošćavaju analogno.

Bitna napomena je da kod ekvivalencije sa `FALSE` sa leve strane imamo:

```haskell
(FALSE, g') -> simplify (Not g')
```

Ovde je poziv `simplify` potreban kako bi se izbeglo da u slučaju kada `Not g'` vrati `FALSE`, rezultat bude `Not FALSE`.


## Zadatak 2

**Negaciona normalna forma (NNF)** je oblik iskazne formule u kome se koriste samo konjunkcija, disjunkcija i negacije neposredno ispred iskaznih promenljivih.

Na primer:

```text
(p0 /\ ~p1) \/ (~p2 /\ p3)
```

jeste u NNF-u, dok formule `~(p0 /\ p1)` i `p0 => p1` nisu.

### Prevođenje u NNF

Ideja je da uklonimo implikacije i ekvivalencije, a zatim da sve negacije potisnemo do iskaznih slova. Koristimo sledeće jednakosti:

```text
A => B          = ~A \/ B
A <=> B         = (~A \/ B) /\ (A \/ ~B)
~~A             = A
~(A /\ B)       = ~A \/ ~B
~(A \/ B)       = ~A /\ ~B
~(A => B)       = A /\ ~B
~(A <=> B)      = (A \/ B) /\ (~A \/ ~B)
```

Definišemo dve međusobno rekurzivne funkcije:

```haskell
nnf    :: Formula -> Formula
nnfNot :: Formula -> Formula
```

Funkcija `nnf f` vraća NNF formule `f`, dok `nnfNot f` vraća NNF **negacije** formule `f`. Ovakva podela omogućava da se negacija obrađuje direktno, bez stalnog konstruisanja formula oblika `Not (...)`.

Na primer, kod implikacije koristimo:

```haskell
nnf (Imp f g) = Or (nnfNot f) (nnf g)
```

jer važi `f => g = ~f \/ g`. Sa druge strane:

```haskell
nnfNot (Imp f g) = And (nnf f) (nnfNot g)
```

jer je `~(f => g) = f /\ ~g`.

Za konjunkciju i disjunkciju funkcija `nnf` samo rekurzivno obrađuje podformule:

```haskell
nnf (And f g) = And (nnf f) (nnf g)
nnf (Or f g) = Or (nnf f) (nnf g)
```

Dok `nnfNot` primenjuje De Morganova pravila:

```haskell
nnfNot (And f g) = Or (nnfNot f) (nnfNot g)
nnfNot (Or f g) = And (nnfNot f) (nnfNot g)
```

Kod dvostruke negacije dovoljno je da se vratimo na `nnf`:

```haskell
nnfNot (Not f) = nnf f
```

Za ekvivalenciju koristimo rastavljanje na dve implikacije:

```text
A <=> B = (~A \/ B) /\ (A \/ ~B)
```

Zato je odgovarajući slučaj:

```haskell
nnf (Iff f g) =
    And
        (Or (nnfNot f) (nnf g))
        (Or (nnf f) (nnfNot g))
```

Slično, u slučaju `nnfNot (Iff f g)` koristimo jednakost:

```text
~(A <=> B) = (A \/ B) /\ (~A \/ ~B)
```

Pa je odgovarajući slučaj:

```haskell
nnfNot (Iff f g) =
    And
        (Or (nnf f) (nnf g))
        (Or (nnfNot f) (nnfNot g))
```


## Zadatak 3

**Konjunktivna normalna forma (KNF)** je konjunkcija klauza, pri čemu je klauza disjunkcija literala, a literal je iskazno slovo ili njegova negacija.

Na primer:

```text
(p0 \/ ~p1) /\ (p2 \/ p3) /\ ~p0
```

je formula u KNF-u. 

### a) Predstavljanje literala, klauza i KNF-a

Literal je predstavljen tipom:

```haskell
data Literal = Literal Bool String
```

Prvi argument određuje polaritet (`True` za pozitivan, `False` za negativan literal), a drugi ime iskaznog slova. Na primer:

```haskell
Literal True "p0"   -- p0
Literal False "p1"  -- ~p1
```

Instanca `Show` proverava polaritet i, ako je literal negativan, dodaje znak `~` ispred imena.

Klauzu predstavljamo listom literala, a KNF listom klauza:

```haskell
type Clause = [Literal]
type NormalForm = [Clause]
```

Tako, na primer, KNF:

```text
(p0 \/ ~p1) /\ p2
```

predstavljamo kao:

```haskell
[ [Literal True "p0", Literal False "p1"]
, [Literal True "p2"]
]
```

Ovaj zapis ima dva važna granična slučaja:

```haskell
[]    -- T: prazna konjunkcija klauza
[[]]  -- F: KNF koja sadrži praznu klauzu
```

Prazna konjunkcija je tačna, jer nema uslova koje treba zadovoljiti. Prazna klauza je netačna, jer u njoj nema literala koji bi mogao biti tačan i time zadovoljio njen uslov.

Funkcija:

```haskell
atomName n = "p" ++ show n
```

pretvara indeks iskaznog slova u njegovo ime, na primer `atomName 3 = "p3"`.

### b) Disjunkcija dve KNF formule

Za razliku od konjunkcije, koja se jednostavno dobija spajanjem lista klauza, disjunkcija dve KNF formule zahteva **distributivnost**.

Na primer:

```text
F = p0 /\ p1
G = p2 /\ p3
```

Želimo KNF za `F \/ G`, odnosno:

```text
(p0 /\ p1) \/ (p2 /\ p3)
```

Primenom distributivnog zakona `(A /\ B) \/ C = (A \/ C) /\ (B \/ C)` dobijamo:

```text
(p0 \/ p2) /\ (p0 \/ p3) /\ (p1 \/ p2) /\ (p1 \/ p3)
```

Uopšteno, ako je jedna KNF konjunkcija klauza `C1, ..., Cm`, a druga konjunkcija `D1, ..., Dn`, rezultat sadrži sve klauze `Ci \/ Dj`.

To radi funkcija:

```haskell
cross left right = [a ++ b | a <- left, b <- right]
```

List comprehension prolazi kroz sve parove klauza. Izraz `a ++ b` predstavlja njihovu disjunkciju, jer su literali obe klauze samo spojeni u jednu listu. Ako leva formula ima `m`, a desna `n` klauza, rezultat sadrži `m * n` klauza.


### c) Prevođenje formule iz NNF-a u KNF

Funkcija:

```haskell
cnfFromNnf :: Formula -> NormalForm
```

polazi od formule koja je već u NNF-u i rekurzivno je pretvara u KNF.

Za konstante, iskazna slova i negirana iskazna slova koristimo:

```haskell
cnfFromNnf TRUE = []
cnfFromNnf FALSE = [[]]
cnfFromNnf (Var n) = [[Literal True (atomName n)]]
cnfFromNnf (Not (Var n)) = [[Literal False (atomName n)]]
```

Za konjunkciju samo spajamo liste klauza:

```haskell
cnfFromNnf (And f g) = cnfFromNnf f ++ cnfFromNnf g
```

Pošto je KNF konjunkcija klauza, spajanje dve liste upravo odgovara konjunkciji dve KNF formule.

Za disjunkciju koristimo prethodno objašnjenu funkciju `cross`:

```haskell
cnfFromNnf (Or f g) = cross (cnfFromNnf f) (cnfFromNnf g)
```

Na primer:

```text
p0 \/ (~p1 /\ p2)
= (p0 \/ ~p1) /\ (p0 \/ p2)
```

Poslednji slučaj rekurzije dodatno poziva `nnf` ako prosleđena formula ipak nije u NNF-u.

### d) Prevođenje proizvoljne formule u KNF

Pošto `cnfFromNnf` radi sa NNF-om, za proizvoljnu formulu treba povezati tri koraka:

1. Uprostiti formulu pomoću `simplify`.
2. Prevesti rezultat u NNF pomoću `nnf`.
3. Prevesti NNF u KNF pomoću `cnfFromNnf`.

U Haskell-u je to zapisano kompozicijom funkcija:

```haskell
cnf = cnfFromNnf . nnf . simplify
```

Kompozicija se izvršava zdesna nalevo. Prema tome, za ulaz `f` izračunava se `cnfFromNnf (nnf (simplify f))`.

U primeru iz zadatka imamo:

```text
(p0 \/ F) => (p1 /\ p2)
```

Uprošćavanjem dobijamo:

```text
p0 => (p1 /\ p2)
```

Uklanjanjem implikacije:

```text
~p0 \/ (p1 /\ p2)
```

Primenom distributivnosti:

```text
(~p0 \/ p1) /\ (~p0 \/ p2)
```

Treba napomenuti da opisani način svođenja na KNF može dovesti do **eksponencijalnog povećanja broja klauza**. 

## Zadatak 4

**Tseitinova transformacija** omogućava da izgradimo KNF čija je veličina linearna u odnosu na veličinu polazne formule, uz uvođenje novih pomoćnih iskaznih slova.

Za razliku od prethodne transformacije, dobijena KNF nije logički ekvivalentna polaznoj formuli, jer sadrži i dodatne promenljive. Umesto toga, formule su **ekvizadovoljive**: polazna formula je zadovoljiva ako i samo ako je zadovoljiva dobijena KNF. Preciznije, svaka valuacija polaznih promenljivih koja zadovoljava formulu može se proširiti vrednostima pomoćnih promenljivih tako da zadovolji KNF, a svaka valuacija koja zadovoljava KNF zadovoljava i polaznu formulu kada se ograniči na njene prvobitne promenljive.

### Ideja transformacije

Posmatrajmo formulu:

```text
(p0 /\ p1) \/ p2
```

Možemo uvesti novo iskazno slovo `s1` koje predstavlja podformulu `p0 /\ p1`, a zatim `s2` koje predstavlja celu formulu:

```text
s1 <=> (p0 /\ p1)
s2 <=> (s1 \/ p2)
```

Na kraju zahtevamo da `s2` bude tačno. Tako smo dobili jednostavnije lokalne veze između pomoćnih promenljivih i podformula, koje možemo pretvoriti u mali broj klauza.

Za konjunkciju `s <=> (a /\ b)` koristimo:

```text
(~s \/ a) /\ (~s \/ b) /\ (s \/ ~a \/ ~b)
```

Za disjunkciju `s <=> (a \/ b)` koristimo:

```text
(s \/ ~a) /\ (s \/ ~b) /\ (~s \/ a \/ b)
```

Za implikaciju `s <=> (a => b)` koristimo:

```text
(s \/ a) /\ (s \/ ~b) /\ (~s \/ ~a \/ b)
```

Za ekvivalenciju `s <=> (a <=> b)` koristimo:

```text
(s \/ a \/ b)
/\ (s \/ ~a \/ ~b)
/\ (~s \/ ~a \/ b)
/\ (~s \/ a \/ ~b)
```

Svaki od ovih skupova klauza garantuje da pomoćno slovo ima istu istinitosnu vrednost kao podformula koju predstavlja.

### a) Pomoćne funkcije

Funkcija:

```haskell
negateLiteral (Literal pol name) = Literal (not pol) name
```

menja polaritet literala, bez promene imena. Na primer, `p0` postaje `~p0`, a `~p1` postaje `p1`.

Funkcija:

```haskell
freshSubstitution n = (Literal True ("s" ++ show n), n + 1)
```

formira novo pomoćno iskazno slovo `sn` i vraća novi brojač. Na primer:

```text
freshSubstitution 5 = (s5, 6)
```

Brojač obezbeđuje da različite složene podformule dobiju različita pomoćna slova.

### b) Tseitinova transformacija binarnog veznika

Funkcija:

```haskell
tseitinBinary
    :: Formula
    -> Formula
    -> Int
    -> (Literal -> Literal -> Literal -> NormalForm)
    -> (Literal, Int, NormalForm)
```

prima dve podformule `f` i `g`, brojač za sledeće pomoćno slovo i funkciju `makeClauses` koja konstruiše klauze za konkretan binarni veznik.

Postupak ima sledeće korake:

1. Rekurzivno transformišemo levu podformulu `f` i dobijamo literal koji je predstavlja `left`, novi brojač i klauze `clausesLeft`.
2. Transformišemo desnu podformulu `g`, koristeći brojač dobijen nakon leve podformule.
3. Funkcijom `freshSubstitution` uvodimo novo pomoćno slovo `substitution` za celu binarnu podformulu.
4. Funkcijom `makeClauses substitution left right` formiramo klauze koje izražavaju vezu između novog slova i operanada posmatranog binarnog veznika.
5. Spajamo klauze leve i desne podformule sa novim klauzama i vraćamo trojku `(substitution, nextCount, newClauses)`.

Važno je da se za desnu podformulu koristi ažurirani brojač, pošto se tako sprečava da dve različite podformule dobiju isto ime pomoćne promenljive.

Argument `makeClauses` omogućava da isti postupak upotrebimo za `And`, `Or`, `Imp` i `Iff`: razlikuju se samo klauze koje opisuju konkretan veznik.

### c) Rekurzivna transformacija

Funkcija:

```haskell
tseitinRec :: Formula -> Int -> (Literal, Int, NormalForm)
```

rekurzivno obrađuje celu formulu. Vraća literal koji predstavlja formulu, naredni slobodan broj pomoćne promenljive i generisane klauze.

Za iskazno slovo nije potrebno uvoditi novo pomoćno slovo:

```haskell
tseitinRec (Var n) count = (Literal True (atomName n), count, [])
```

Koristimo postojeći literal, brojač ostaje nepromenjen, a nove klauze nisu potrebne.

Za logičke konstante uvodi se pomoćno slovo, uz jediničnu klauzu koja ga primorava da ima odgovarajuću vrednost:

```haskell
tseitinRec TRUE count =
    let (substitution, nextCount) = freshSubstitution count
    in (substitution, nextCount, [[substitution]])

tseitinRec FALSE count =
    let (substitution, nextCount) = freshSubstitution count
    in (substitution, nextCount, [[negateLiteral substitution]])
```

Za negaciju ne uvodimo novo pomoćno slovo: dovoljno je da promenimo polaritet literala koji predstavlja unutrašnju podformulu, pri čemu zadržavamo klauze koje opisuju unutrašnju podformulu.

```haskell
tseitinRec (Not f) count =
    let (substitution, nextCount, clauses) = tseitinRec f count
    in (negateLiteral substitution, nextCount, clauses)
```

Za svaki binarni veznik pozivamo `tseitinBinary` i prosleđujemo odgovarajuću funkciju za generisanje klauza. Na primer, za konjunkciju:

```haskell
tseitinRec (And f g) count =
    tseitinBinary f g count $ \substitution left right ->
        [ [negateLiteral substitution, left]
        , [negateLiteral substitution, right]
        , [substitution, negateLiteral left, negateLiteral right]
        ]
```

što je upravo kodiranje ekvivalencije `s <=> (a /\ b)`. Analogno se obrađuju disjunkcija, implikacija i ekvivalencija.

### d) Formiranje konačne KNF

Funkcija:

```haskell
tseitin f = clauses ++ [[substitution]]
    where (substitution, _, clauses) = tseitinRec f 1
```

najpre rekurzivno transformiše celu formulu. Međutim, same generisane ekvivalencije nisu dovoljne: one samo govore da pomoćna slova odgovaraju podformulama, ali **ne zahtevaju da je polazna formula tačna**.

Zato na kraj dodajemo jediničnu klauzu:

```text
substitution
```

koja zahteva da literal koji predstavlja celu formulu bude tačan. Tek tada dobijena KNF predstavlja uslov zadovoljivosti polazne formule.
