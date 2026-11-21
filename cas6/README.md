# Rešenja zadataka

## Zadatak 1 — Predstavljanje iskaznih formula

Iskazne formule predstavljamo pomoću algebarskog tipa podataka `Formula`. Svaki konstruktor odgovara jednom pravilu za formiranje formule: logičkoj konstanti, iskaznom slovu ili logičkom vezniku.

```haskell
data Formula =
      TRUE
    | FALSE
    | Var Int
    | Not Formula
    | And Formula Formula
    | Or Formula Formula
    | Imp Formula Formula
    | Iff Formula Formula
    deriving (Eq)
```

Konstruktori `TRUE` i `FALSE` predstavljaju logičke konstante, a `Var n` predstavlja iskazno slovo `p_n`. U zadatku se podrazumeva da su indeksi iskaznih slova nenegativni; sam tip `Int` to ne proverava, pa o tome vodimo računa prilikom konstrukcije formula. Konstruktor `Not` ima jedan argument, dok `And`, `Or`, `Imp` i `Iff` imaju po dva argumenta, koji su i sami formule.

Na primer, formulu `¬(p0 ∧ p1) ∨ ⊥` predstavljamo kao:

```haskell
Or (Not (And (Var 0) (Var 1))) FALSE
```

Sa `deriving (Eq)` automatski dobijamo mogućnost poređenja dve formule po njihovoj strukturi što će nam kasnije biti od koristi.

Za čitljiv ispis definišemo instancu klase `Show`:

```haskell
instance Show Formula where
    show TRUE = "T"
    show FALSE = "F"
    show (Var n) = "p" ++ show n
    show (Not f) = "~" ++ show f
    show (And f g) = "(" ++ show f ++ " & " ++ show g ++ ")"
    show (Or f g) = "(" ++ show f ++ " | " ++ show g ++ ")"
    show (Imp f g) = "(" ++ show f ++ " -> " ++ show g ++ ")"
    show (Iff f g) = "(" ++ show f ++ " <-> " ++ show g ++ ")"
```

Zagrade oko binarnih veznika čuvaju strukturu formule, pa ne moramo da se oslanjamo na pravila prioriteta veznika.

Na primer:

```haskell
show (Or (Not (And (Var 0) (Var 1))) FALSE)
```

vraća:

```text
(~(p0 & p1) | F)
```

## Zadatak 2 — Složenost iskazne formule

Složenost formule definišemo kao broj pojavljivanja logičkih veznika. Konstante i iskazna slova nemaju veznike, pa im je složenost nula. Negacija povećava složenost svoje podformule za jedan, a svaki binarni veznik povećava zbir složenosti obe podformule za jedan.

```haskell
complexity :: Formula -> Int

complexity TRUE = 0
complexity FALSE = 0
complexity (Var _) = 0
complexity (Not f) = 1 + complexity f
complexity (And f g) = 1 + complexity f + complexity g
complexity (Or f g) = 1 + complexity f + complexity g
complexity (Imp f g) = 1 + complexity f + complexity g
complexity (Iff f g) = 1 + complexity f + complexity g
```

Ovo je primer strukturne rekurzije koja će se često provlačiti kroz zadatke: rezultat za složenu formulu izračunavamo na osnovu rezultata za njene neposredne podformule.

Na primer, za `¬(p0 ∧ p1) ∨ ⊥` imamo tri veznika: negaciju, konjunkciju i disjunkciju, pa je složenost `3`. 

## Zadatak 3 — Zamena podformula

Funkcija `substitute` prima formulu u kojoj vršimo zamenu, podformulu koju tražimo i formulu kojom je menjamo:

```haskell
substitute :: Formula -> Formula -> Formula -> Formula
substitute f what with
    | f == what = with

substitute TRUE _ _ = TRUE
substitute FALSE _ _ = FALSE
substitute (Var n) _ _ = Var n
substitute (Not f) what with = Not (substitute f what with)
substitute (And f g) what with = And (substitute f what with) (substitute g what with)
substitute (Or f g) what with = Or (substitute f what with) (substitute g what with)
substitute (Imp f g) what with = Imp (substitute f what with) (substitute g what with)
substitute (Iff f g) what with = Iff (substitute f what with) (substitute g what with)
```

Najpre proveravamo da li je cela trenutno posmatrana formula jednaka podformuli `what`. Ako jeste, vraćamo `with` i ne nastavljamo pretragu unutar te podformule. U suprotnom, ako smo došli do konstante ili iskaznog slova, vraćamo ih nepromenjene. Kod složenih formula rekurzivno vršimo zamenu u njihovim podformulama i zatim ponovo formiramo odgovarajući veznik.

Na primer, u izrazu `(p0 ∧ p1) ∨ ¬p0` želimo da sva pojavljivanja `p0` zamenimo formulom `p2 ∨ p3`:

```haskell
let f = Or (And (Var 0) (Var 1)) (Not (Var 0))
substitute f (Var 0) (Or (Var 2) (Var 3))
```

Rezultat je:

```text
((p2 | p3) & p1) | ~(p2 | p3)
```

Zamena se vrši istovremeno u smislu da se tek umetnuta formula ne obrađuje ponovo. Ako se `what` nalazi i unutar `with`, ne pokušavamo ponovo da je zamenimo u umetnutom izrazu. Za poređenje formula koristimo automatski izvedenu instancu `Eq`, pa se poredi struktura formula, a ne njihova logička ekvivalentnost.

## Zadatak 4 — Izračunavanje istinitosne vrednosti

Valuaciju predstavljamo mapom koja iskaznim slovima dodeljuje istinitosne vrednosti:

```haskell
type Valuation = Map.Map Int Bool
```

Ključ mape je indeks iskaznog slova, a odgovarajuća vrednost je `True` ili `False`. Na primer:

```haskell
Map.fromList [(0, True), (1, False)]
```

predstavlja valuaciju u kojoj je `p0` tačno, a `p1` netačno.

Istinitosnu vrednost formule izračunavamo rekurzivno, prema značenju logičkih veznika:

```haskell
evaluate :: Formula -> Valuation -> Bool
evaluate TRUE _ = True
evaluate FALSE _ = False
evaluate (Var n) v
    | fromMaybe False (Map.lookup n v) = True
    | otherwise = False

evaluate (Not f) v = not $ evaluate f v
evaluate (And f g) v = evaluate f v && evaluate g v
evaluate (Or f g) v = evaluate f v || evaluate g v
evaluate (Imp f g) v = not $ evaluate f v || evaluate g v
evaluate (Iff f g) v = evaluate f v == evaluate g v
```

Za konstante odmah vraćamo odgovarajuće vrednosti. Za iskazno slovo `Var n` tražimo indeks `n` u mapi pomoću `Map.lookup`. Pošto `lookup` vraća vrednost tipa `Maybe Bool`, koristimo `fromMaybe False` kako bismo, u slučaju da iskazno slovo nije navedeno u valuaciji, podrazumevali vrednost `False`.

Negaciju računamo pomoću `not`, konjunkciju pomoću `&&`, a disjunkciju pomoću `||`. Implikacija `A -> B` ekvivalentna je izrazu `¬A ∨ B`, pa je implementirana kao `not (evaluate f v) || evaluate g v`. Ekvivalencija je tačna upravo kada njene dve podformule imaju istu istinitosnu vrednost, što proveravamo operatorom `==`.

Na primer:

```haskell
let f = Or (And (Var 0) (Var 1)) (Not (Var 0))
let v = Map.fromList [(0, True), (1, True)]
evaluate f v
```

vraća `True`, jer je pri ovoj valuaciji `p0 ∧ p1` tačno.

## Zadatak 5 — Generisanje valuacija

### a) Skup iskaznih slova

Skup iskaznih slova predstavljamo tipom:

```haskell
type AtomSet = Set.Set Int
```

Koristimo `Set` zato što nas zanimaju različita iskazna slova, bez obzira na to koliko se puta pojavljuju u formuli.

```haskell
atoms :: Formula -> AtomSet
atoms TRUE = Set.empty
atoms FALSE = Set.empty
atoms (Var n) = Set.singleton n
atoms (Not f) = atoms f
atoms (And f g) = Set.union (atoms f) (atoms g)
atoms (Or f g) = Set.union (atoms f) (atoms g)
atoms (Imp f g) = Set.union (atoms f) (atoms g)
atoms (Iff f g) = Set.union (atoms f) (atoms g)
```

Konstante ne sadrže iskazna slova, pa za njih vraćamo prazan skup. Za `Var n` vraćamo skup koji sadrži samo `n`. Negacija ima ista iskazna slova kao njena podformula, a kod binarnih veznika uzimamo uniju skupova iskaznih slova leve i desne podformule.

Na primer, za formulu `(p0 ∧ p1) ∨ ¬p0` dobijamo skup `{0, 1}`. Iskazno slovo `p0` pojavljuje se dva puta, ali se u skupu nalazi samo jednom.

### b) Početna valuacija

Početnu valuaciju formiramo tako što svim iskaznim slovima iz formule dodelimo `False`:

```haskell
initialValuation :: Formula -> Valuation
initialValuation f = Map.fromList [(a, False) | a <- Set.toAscList (atoms f)]
```

Funkcija `Set.toAscList` vraća indekse iskaznih slova u rastućem redosledu. List comprehension formira parove `(indeks, False)`, a `Map.fromList` od njih konstruiše mapu.

Za formulu čija su iskazna slova `p0` i `p1` dobijamo:

```text
fromList [(0,False),(1,False)]
```

### c) Naredna valuacija

Valuacije generišemo u redosledu koji odgovara binarnom brojanju, pri čemu iskazno slovo sa najmanjim indeksom posmatramo kao bit najmanje težine.

```haskell
next :: Valuation -> Maybe Valuation
next v = helper (Map.keys v) v
    where
        helper [] v = Nothing
        helper (x:xs) v
            | v Map.! x = helper xs (Map.insert x False v)
            | otherwise = Just (Map.insert x True v)
```

Funkcija `Map.keys` daje ključeve u rastućem redosledu. Pomoćna funkcija `helper` prolazi kroz indekse počevši od najmanjeg. Ako je trenutno iskazno slovo `True`, postavljamo ga na `False` i prenosimo jedinicu na sledeće iskazno slovo, kao pri binarnom sabiranju. Ako je `False`, postavljamo ga na `True` i završavamo, jer je naredna valuacija pronađena.

Ako su sve vrednosti bile `True`, prenos prolazi kroz sva iskazna slova i `helper` dolazi do prazne liste. Tada vraćamo `Nothing`, što označava da naredna valuacija ne postoji.

Na primer, za `p0`, `p1` i `p2` redosled je:

```text
p0 p1 p2
 0  0  0
 1  0  0
 0  1  0
 1  1  0
 0  0  1
 1  0  1
 0  1  1
 1  1  1
```

U implementaciji koristimo operator `Map.!`, koji pristupa vrednosti preko ključa; to je bezbedno zato što `helper` prolazi isključivo kroz ključeve dobijene iz iste mape.

### d) Sve valuacije

```haskell
allValuations :: Formula -> [Valuation]
allValuations f = generate f (initialValuation f)
    where
        generate f v = v : case (next v) of
                        Nothing -> []
                        Just v' -> generate f v'
```

Najpre formiramo početnu valuaciju, a zatim rekurzivno pozivamo `next` dok postoje naredne valuacije. Operator `:` dodaje trenutnu valuaciju na početak liste, a kada `next` vrati `Nothing`, generisanje se završava.

## Zadatak 6 — Zadovoljivost i istinitosna tablica

### a) Provera zadovoljivosti

Formula je zadovoljiva ako postoji bar jedna valuacija u kojoj ima vrednost `True`. Pošto u prethodnom zadatku već imamo funkciju koja generiše sve valuacije, dovoljno je da ih ispitujemo jednu po jednu.

```haskell
isSatisfiable :: Formula -> Maybe Valuation
isSatisfiable f = checkSat f (allValuations f)
    where
        checkSat f [] = Nothing
        checkSat f (v:vs) = if (evaluate f v) then (Just v) else (checkSat f vs)
```

Pomoćna funkcija `checkSat` prolazi kroz listu valuacija. Ako naiđe na valuaciju `v` za koju je `evaluate f v` tačno, vraća `Just v`. Ako trenutna valuacija ne zadovoljava formulu, nastavlja se pretraga. Ako ispitamo sve valuacije i nijedna ne zadovoljava formulu, vraćamo `Nothing`.

Na primer, formula `p0 ∧ ¬p0` nije zadovoljiva:

```haskell
let unsat = And (Var 0) (Not (Var 0))
isSatisfiable unsat
```

Rezultat je:

```text
Nothing
```

Za formulu `(p0 ∧ p1) ∨ ¬p0` funkcija vraća `Just` sa prvom pronađenom zadovoljavajućom valuacijom. U našem redosledu to je valuacija `p0 = False`, `p1 = False`.

Ovakvo ispitivanje zadovoljivosti zasniva se na potpunom nabrajanju valuacija. Metod je jednostavan, ali u najgorem slučaju zahteva ispitivanje `2^n` mogućnosti, pa nije efikasan za formule sa velikim brojem iskaznih slova. Kasnije ćemo za rešavanje SAT problema koristiti u proseku znatno efikasnije algoritme.

### b) Istinitosna tablica

Istinitosna tablica za svaku valuaciju prikazuje vrednosti iskaznih slova i vrednost cele formule.

```haskell
table :: Formula -> String
table f = unlines (header : map printRow (allValuations f))
    where
        as = Set.toAscList (atoms f)

        header = unwords ["p" ++ show a | a <- as] ++ " | " ++ show f

        printRow v = unwords [if value then "1 " else "0 " | (_, value) <- Map.toAscList v]
                     ++ " | " ++ (if evaluate f v then "1" else "0")
```

Najpre pomoću `atoms` određujemo iskazna slova koja treba prikazati. Funkcija `header` formira zaglavlje sa nazivima iskaznih slova i tekstualnim zapisom formule koristeći funkciju `unwords` koja listu stringova spaja u jedan string. Za svaku valuaciju funkcija `printRow` ispisuje `1` za `True`, odnosno `0` za `False`, a zatim dodaje vrednost cele formule dobijenu pozivom `evaluate`.

Mapiranjem `printRow` na listu svih valuacija formiramo redove tablice, dok ih `unlines` spaja u jedan string tako što dodaje novi red nakon svakog elementa liste.

Za formulu:

```text
((p0 & p1) | ~p0)
```

dobijamo tablicu koja izgleda ovako:

```text
p0 p1 | ((p0 & p1) | ~p0)
 0  0 | 1
 1  0 | 0
 0  1 | 1
 1  1 | 1
```

Pošto je rezultat funkcije `table` string, u programu ga ispisujemo pomoću `putStr`, a ne `print`, kako bi se novi redovi prikazali pravilno.
