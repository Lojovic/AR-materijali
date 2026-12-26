# Rešenja zadataka

## Zadatak 1 — Uprošćavanje formula

### a) `simplify`

Funkcija `simplify` radi gotovo isto kao u iskaznoj logici. Rekurzivno pojednostavljuje podformule, pa zatim primenjuje pravila za logičke konstante i veznike. Atomi ostaju nepromenjeni. Jedina novina su formule sa kvantifikatorima, koje se prosleđuju pomoćnoj funkciji `simplifyQuantifier`.

Na primer, za konjunkciju se najpre pojednostave obe strane, pa se uklanjaju suvišne konstante:

```haskell
simplify (And f g) = case (simplify f, simplify g) of
    (FALSE, _) -> FALSE
    (_, FALSE) -> FALSE
    (TRUE, g') -> g'
    (f', TRUE) -> f'
    (f', g') -> And f' g'
```

Ostali veznici obrađuju se na isti način kao na prethodnim časovima.

U obrascu `atom@(Atom _ _)` ime `atom` označava celu podformulu koju je obrazac prepoznao. Zato možemo da je vratimo bez ponovne konstrukcije:

```haskell
simplify atom@(Atom _ _) = atom
```

Slučajevi `Forall` i `Exists` delegiraju posao istoj funkciji, uz različit konstruktor:

```haskell
simplify (Forall var f) = simplifyQuantifier Forall var f
simplify (Exists var f) = simplifyQuantifier Exists var f
```


### b) `simplifyQuantifier`

Kvantifikator možemo izostaviti ako se promenljiva koju vezuje ne pojavljuje slobodno u njegovom telu. Zato `simplifyQuantifier` najpre pojednostavljuje telo, a zatim pomoću `freeVariables` proverava da li je kvantifikator i dalje potreban.

```haskell
simplifyQuantifier constructor var formula
    | Set.notMember var (freeVariables (simplify formula)) =
        simplify formula
    | otherwise =
        constructor var (simplify formula)
```

Na primer:

```text
∀x (P(y) /\ T)  ≡  ∀x P(y)  ≡  P(y)
```

Kada uklonimo `T`, vidimo da se `x` nigde ne pojavljuje u telu i možemo ukloniti i `∀x`. Ovo pravilo podrazumeva da je domen neprazan, kao što je uobičajeno u logici prvog reda.

U uslovu `Set.notMember var (freeVariables (simplify formula))` proveravamo **slobodna**, a ne sva pojavljivanja promenljive. Na primer, u `∀x ∃x P(x)` spoljašnje `x` se ne pojavljuje slobodno u telu `∃x P(x)`, jer ga vezuje unutrašnji kvantifikator. Spoljašnji `∀x` zato može da se ukloni.

Vredi primetiti i da se `simplify formula` u datom kodu poziva više puta. Rezultat bismo mogli jednom da sačuvamo u lokalnoj promenljivoj, ali to ne menja način rada funkcije.

## Zadatak 2 — Negaciona normalna forma

Funkcije `nnf` i `nnfNot` analogne su imenjacima iz iskazne logike. Obrada iskaznih veznika ostala je ista, pa je potrebno dodati slučajeve za kvantifikatore.

Negacija menja vrstu kvantifikatora:

```text
~∀x F  ≡  ∃x ~F
~∃x F  ≡  ∀x ~F
```

Zato su novi slučajevi u `nnfNot`:

```haskell
nnfNot (Forall var f) = Exists var (nnfNot f)
nnfNot (Exists var f) = Forall var (nnfNot f)
```

Kada kvantifikator nije pod negacijom, `nnf` ga samo zadržava i obrađuje njegovo telo.


## Zadatak 3 — Izvlačenje kvantifikatora

Da bismo prešli u preneks normalnu formu, kvantifikatore treba da premestimo ispred konjunkcija i disjunkcija. Problem nastaje ako bi premeštanjem neka slobodna promenljiva slučajno postala vezana.

Na primer, iz

```text
(∀x P(x)) /\ Q(x)
```

ne smemo neposredno izvesti `∀x (P(x) /\ Q(x))`: u polaznoj formuli `x` u `Q(x)` je slobodna, a u novoj bi bila vezana. Zato prvo preimenujemo vezanu promenljivu:

```text
(∀x P(x)) /\ Q(x)
≡ (∀u P(u)) /\ Q(x)
≡ ∀u (P(u) /\ Q(x))
```

### a) `freshVariableForFormulas`

Ova funkcija pronalazi ime koje nije upotrebljeno ni u jednoj od dve formule. Pomoću `allVariables` prikuplja sva imena, uključujući i vezane promenljive, pa bira prvo slobodno među `u1`, `u2`, ... . Novo ime koristimo kada je potrebno preimenovati promenljivu pre izvlačenja kvantifikatora. Implementacija je analogna funkciji `freshVariable` sa prethodnog časa.

U implementaciji:

```haskell
usedVariables = Set.union (allVariables formula1) (allVariables formula2)
```

najpre formiramo skup svih već iskorišćenih imena. List comprehension zatim generiše kandidate `"u" ++ show num` za `num` iz beskonačne liste `[1..]`, a `head` uzima prvog koji nije u skupu. Pošto svaka konačna formula koristi konačno mnogo imena, uvek će se naći slobodan kandidat.

### b) `pullFromLeft` i `pullFromRight`

`pullFromLeft` izvlači kvantifikator kada je kvantifikovana podformula levo od veznika, a `pullFromRight` kada je desno. Obe funkcije dobijaju konstruktor kvantifikatora, konstruktor binarnog veznika, vezanu promenljivu i dve podformule.

U `pullFromLeft` se proverava da li se ime vezane promenljive javlja i u desnoj formuli:

```haskell
Set.member var (allVariables right)
```

Ako se javlja, uvodi se sveže ime i promenljiva se preimenuje pomoću `substituteFormula` sa prethodnog časa. Nakon toga kvantifikator može bezbedno da se izvuče. `pullFromRight` radi simetrično.

Pogledajmo samu granu `pullFromLeft`:

```haskell
pullFromLeft quantifier operator var left right
    | Set.member var (allVariables right) =
        quantifier fresh (pullQuantifiers (operator renamed right))
    | otherwise =
        quantifier var (pullQuantifiers (operator left right))
  where
    fresh = freshVariableForFormulas left right
    renamed = substituteFormula left var (Variable fresh)
```

Argument `left` nije cela kvantifikovana formula nego **njeno telo**: ako je leva podformula `Forall "x" (Atom "P" [...])`, u `left` stiže samo `Atom "P" [...]`. Prvo se proverava da li bi izvlačenje promenljive `var` uticalo na drugu stranu. Ako bi uticalo, `renamed` menja vezana pojavljivanja starog imena u levom telu, a novi kvantifikator koristi `fresh`. U suprotnom ime ostaje isto.

U oba slučaja nad kombinacijom `operator left right` (ili `operator renamed right`) pozivamo `pullQuantifiers`. Time ne prestajemo nakon jednog izvučenog kvantifikatora: postupak može da nastavi da izvlači i kvantifikatore koji su se nalazili dublje. Kod `pullFromRight` isti koraci važe, samo kvantifikator dolazi sa desne strane.


### c) `pullBinary`

`pullBinary` bira koju od prethodne dve funkcije treba pozvati. Najpre proverava da li leva podformula počinje kvantifikatorom; ako ne, proverava desnu. Kada nijedna nema vodeći kvantifikator, vraća običnu primenu prosleđenog veznika.

Na taj način ne pišemo odvojeno postupak za svaku kombinaciju `And`, `Or`, `Forall` i `Exists`.

U obrascima funkcije `pullBinary` vidi se kako se odluka donosi:

```haskell
pullBinary operator (Forall var f) g = pullFromLeft Forall operator var f g
pullBinary operator (Exists var f) g = pullFromLeft Exists operator var f g
pullBinary operator f (Forall var g) = pullFromRight Forall operator var f g
pullBinary operator f (Exists var g) = pullFromRight Exists operator var f g
pullBinary operator f g = operator f g
```

Redosled obrazaca je značajan. Ako obe strane počinju kvantifikatorima, prvo se izvlači levi. Pri ponovnom pozivu `pullQuantifiers` u telu, dolazi se i do desnog. Poslednji slučaj je završetak rekurzije za taj binarni izraz: kada nema vodećih kvantifikatora, samo sastavljamo podformule veznikom koji je prosleđen kao argument.

## Zadatak 4 — Kombinovanje kvantifikatora

U nekim slučajevima dva kvantifikatora možemo spojiti u jedan. Na primer:

```text
(∀x P(x)) /\ (∀y Q(y))  ≡  ∀u (P(u) /\ Q(u))
(∃x P(x)) \/ (∃y Q(y))  ≡  ∃u (P(u) \/ Q(u))
```

Ovo važi **samo** za dva univerzalna kvantifikatora pod konjunkcijom i za dva egzistencijalna pod disjunkcijom; u preostala dva slučaja bismo dobili formulu koja nije ekvivalentna polaznoj. Vodimo računa da biramo novo ime vezane promenljive ako bi korišćenje postojećeg moglo da promeni značenje formule.

### a) `mergeQuantifiers`

Funkcija dobija konstruktor kvantifikatora, veznik, imena obe vezane promenljive i tela formula. Ako su imena jednaka, koristi to ime. U suprotnom nalazi sveže ime i pomoću `substituteFormula` preimenuje promenljive u oba tela. Zatim spaja tela i nad njima postavlja jedan kvantifikator.

Tako se, na primer, `∀x P(x) /\ ∀y Q(y)` može pretvoriti u `∀u1 (P(u1) /\ Q(u1))`.

U kodu su važna dva slučaja:

```haskell
mergeQuantifiers quantifier operator varLeft left varRight right
    | varLeft == varRight =
        quantifier varLeft (pullQuantifiers (operator left right))
    | otherwise =
        quantifier fresh (pullQuantifiers (operator leftRenamed rightRenamed))
```

Ako oba kvantifikatora već koriste isto ime, možemo direktno spojiti njihova tela. Ako koriste različita imena, biramo `fresh`, pa oba tela menjamo pomoću `substituteFormula`:

```haskell
leftRenamed  = substituteFormula left varLeft (Variable fresh)
rightRenamed = substituteFormula right varRight (Variable fresh)
```

Na primer, `P(x)` i `Q(y)` postaju `P(u1)` i `Q(u1)`. Tek posle toga primenjujemo `operator`, odnosno `And` ili `Or`. Poziv `pullQuantifiers` nad dobijenim telom omogućava da se spoje i sledeći kvantifikatori u nizu.

### b) `pullQuantifiers`

Funkcija prvo prepoznaje upravo ova dva slučaja spajanja:

```haskell
pullQuantifiers (And (Forall var1 f1) (Forall var2 f2)) =
    mergeQuantifiers Forall And var1 f1 var2 f2

pullQuantifiers (Or (Exists var1 f1) (Exists var2 f2)) =
    mergeQuantifiers Exists Or var1 f1 var2 f2
```

Za ostale konjunkcije i disjunkcije poziva `prenex` nad podformulama, a zatim `pullBinary` da izvuče kvantifikatore pojedinačno.

To odgovara ovim granama:

```haskell
pullQuantifiers (And f g) = pullBinary And (prenex f) (prenex g)
pullQuantifiers (Or f g)  = pullBinary Or  (prenex f) (prenex g)
```

Ovde je korisno razlikovati dve uloge: `prenex` najpre sređuje unutrašnjost leve i desne podformule, a `pullBinary` pokušava da njihove vodeće kvantifikatore izvuče iznad trenutnog veznika. Posebni obrasci za `And (Forall ...) (Forall ...)` i `Or (Exists ...) (Exists ...)` stoje **pre** opštijih obrazaca, pa Haskell prvo pokušava spajanje kvantifikatora, a tek onda njihovo pojedinačno izvlačenje.

Na primeru:

```text
(∀x ∀y P(x, y)) /\ (∀a ∀b Q(a, b))
```

mogu se spojiti najpre dva spoljašnja, a potom dva unutrašnja univerzalna kvantifikatora. Rezultat je, do preimenovanja vezanih promenljivih:

```text
∀u ∀v (P(u, v) /\ Q(u, v))
```

Umesto četiri kvantifikatora imamo dva.

## Zadatak 5 — Preneks normalna forma

Formula je u **preneks normalnoj formi** kada su svi kvantifikatori na početku, a iza njih je formula bez kvantifikatora, koju nazivamo *matricom*. Na primer:

```text
∀x ∃y (P(x) /\ Q(x, y))
```

### a) `prenex`

Funkcija pretpostavlja da je ulaz već u NNF-u. Atome i negirane atome ostavlja nepromenjenim, pod kvantifikatorima rekurzivno obrađuje telo, a za `And` i `Or` koristi `pullQuantifiers`.

Dakle, sama `prenex` ne uklanja implikacije i ekvivalencije, to mora biti urađeno ranije.

Za konjunkciju i disjunkciju implementacija izgleda ovako:

```haskell
prenex formula@(And f g) = pullQuantifiers formula
prenex formula@(Or f g) = pullQuantifiers formula
```

Obrazac `formula@(And f g)` omogućava da prepoznamo konstruktor `And`, ali da funkciji `pullQuantifiers` prosledimo **celu** formulu. Njeni obrasci zatim prepoznaju da li je moguće spajanje, a ako nije, izvlače kvantifikatore jedan po jedan.

Kod `Forall var f` i `Exists var f` konstruktor ostaje spolja, a `prenex` se poziva nad telom. 

### b) `prenexNormalForm`

Sve potrebne korake povezuje jedna definicija:

```haskell
prenexNormalForm = prenex . nnf . simplify
```

Najpre pojednostavljujemo formulu, zatim je prevodimo u NNF i na kraju izvlačimo kvantifikatore.

## Zadatak 6 — Skolemizacija

Skolemizacijom uklanjamo egzistencijalne kvantifikatore tako što za njihove promenljive uvodimo nove termove. Ako egzistencijalnom kvantifikatoru ne prethodi nijedan univerzalni, dovoljna je nova konstanta:

```text
∃y P(y)  ->  P(c)
```

Ako mu prethode univerzalni kvantifikatori, odgovarajući term mora zavisiti od njihovih promenljivih:

```text
∀x ∃y P(x, y)  ->  ∀x P(x, f(x))
```

Za razliku od prethodnih postupaka, skolemizacija čuva **ekvizadovoljivost**, ne nužno logičku ekvivalenciju. Novodobijena formula koristi proširenu signaturu, jer uvodimo simbole koji ranije nisu postojali.

### a) `freshFunctionSymbol`

Funkcija dobija arnost novog simbola i trenutnu signaturu. Redom isprobava imena `f1`, `f2`, ... i bira prvo koje nije zauzeto. Zatim taj simbol sa odgovarajućom arnošću upisuje u `functionArities` i vraća i njegovo ime i novu signaturu. Ovo je važno jer će možda biti potrebno uvesti više Skolemovih funkcija.

Konkretno, izraz:

```haskell
Map.insert symbol arity (functionArities signature)
```

pravi novu mapu funkcijskih simbola sa dodatim parom `(symbol, arity)`. Zapis `signature { functionArities = ... }` vraća novu `Signature` vrednost sa izmenjenim poljem. Originalna signatura se ne menja: novu eksplicitno prenosimo narednom rekurzivnom pozivu, kako se isto ime ne bi ponovo upotrebilo.

### b) `skolemWithUniversals`

Funkcija prolazi kroz kvantifikatorski prefiks i pamti skup univerzalnih promenljivih koje je već srela.

Kada naiđe na `Forall`, zadržava ga i dodaje odgovarajuću promenljivu u taj skup. Kada naiđe na `Exists`, uvodi nov funkcijski simbol čija je arnost jednaka broju zapamćenih univerzalnih promenljivih. Zatim pomoću `substituteFormula` menja egzistencijalnu promenljivu novim termom i uklanja njen kvantifikator.

To se najbolje vidi u tri obrasca funkcije:

```haskell
skolemWithUniversals (Forall var formula) signature universals =
    (Forall var transformed, newSignature)
  where
    (transformed, newSignature) =
        skolemWithUniversals formula signature (Set.insert var universals)

skolemWithUniversals (Exists var formula) signature universals =
    skolemWithUniversals substituted newSignature universals
  where
    (freshFunction, newSignature) =
        freshFunctionSymbol (Set.size universals) signature
    arguments = map Variable (Set.toList universals)
    substituted = substituteFormula formula var (Function freshFunction arguments)

skolemWithUniversals formula signature _ = (formula, signature)
```

U prvom slučaju rekurzija vraća **dve** vrednosti: transformisano telo i ažuriranu signaturu. Konstruktor `Forall` ponovo se stavlja oko tela, dok se potpis nove signature prosleđuje bez gubitka uvedenih simbola. U drugom slučaju ne rekonstruišemo `Exists`, nego nastavljamo rekurziju nad već zamenjenim telom. Zato egzistencijalni kvantifikator nestaje.

Poslednji slučaj se aktivira kada više nema vodećih kvantifikatora, odnosno kada stignemo do matrice. Tu nema šta da se skolemizuje, pa vraćamo formulu i signaturu nepromenjene.

Ako je `universals` prazan, `Set.size universals` je `0`, pa `freshFunctionSymbol` uvodi simbol arnosti nula, odnosno konstantu. Ako skup sadrži `x` i `z`, uvodimo binarni simbol, a `map Variable` pravi listu termova `[Variable "x", Variable "z"]` (redosled određuje `Set.toList`).

Suština te zamene u kodu je:

```haskell
arguments = map Variable (Set.toList universals)
substituted = substituteFormula formula var
    (Function freshFunction arguments)
```

Na primer, za

```text
∀x ∃y ∀z ∃w R(x, y, z, w)
```

prvo zamenjujemo `y` funkcijom od `x`, a zatim `w` funkcijom od `x` i `z`:

```text
∀x ∀z R(x, f(x), z, g(x, z))
```

U kodu funkcije dobijaju imena `f1`, `f2`, ... . Pošto se univerzalne promenljive čuvaju u skupu, njihov redosled među argumentima može biti drugačiji nego u zapisu početne formule; bitno je da su obuhvaćene sve potrebne promenljive.

### c) `skolem`

Funkcija samo pokreće prethodni postupak sa praznim skupom univerzalnih promenljivih:

```haskell
skolem formula signature =
    skolemWithUniversals formula signature Set.empty
```

Podrazumeva se da je formula već prevedena u preneks normalnu formu.

## Zadatak 7 — Konjunktivna normalna forma

Posle skolemizacije više nemamo egzistencijalne kvantifikatore. Preostaje da matricu prevedemo u KNF, a zatim je predstavimo kao listu klauza. Pravila distributivnosti su ista kao u iskaznoj logici; jedina razlika je što su sada literali atomi logike prvog reda ili njihove negacije.

### a) `distributeOr`

Funkcija distribuira disjunkciju preko konjunkcije:

```text
P(x) \/ (Q(x) /\ R(x))
≡ (P(x) \/ Q(x)) /\ (P(x) \/ R(x))
```

Ako je jedan operand `And`, rekurzivno raspodeljuje disjunkciju na obe njegove strane. U suprotnom konstruiše `Or`.

Kod prati upravo ta tri slučaja:

```haskell
distributeOr (And f g) h =
    And (distributeOr f h) (distributeOr g h)
distributeOr f (And g h) =
    And (distributeOr f g) (distributeOr f h)
distributeOr f g = Or f g
```

Prvi obrazac razdvaja konjunkciju na levoj strani, drugi na desnoj, a treći prekida rekurziju kada nema konjunkcije ni u jednom argumentau. Rekurzivni pozivi su potrebni zato što možemo da otkrijemo još neku ugnježdenu konjunkciju.

### b) `cnf`

Funkcija zadržava univerzalne kvantifikatore i obrađuje matricu. Atomi i negirani atomi ostaju isti, konjunkcije se obrađuju rekurzivno, a disjunkcije se prevode pomoću `distributeOr` nad rekurzivno svedenim KNF formama formula `f` i `g`.


### c) `toCNF`

Tipovi su definisani kao:

```haskell
type Clause = [Formula]
type CNF = [Clause]
```

Uprkos imenu, `toCNF` ne prevodi proizvoljnu formulu u KNF: to već radi `cnf`. Funkcija `toCNF` menja samo njen prikaz, iz vrednosti tipa `Formula` u listu klauza tipa `CNF`.

Ulaz je rezultat prethodnih koraka: formula je uprošćena, skolemizovana i u KNF, sa eventualnim univerzalnim prefiksom. Matrica je ili konstanta `TRUE`/`FALSE`, ili konjunkcija klauza bez konstanti. Klauza je literal ili disjunkcija literala, a literal je atom ili njegova negacija.

Univerzalni prefiks izostavljamo jer se u klauzalnom zapisu univerzalna kvantifikacija podrazumeva. Za formulu

```text
∀x ((P(x) \/ Q(f(x))) /\ (P(x) \/ R(x, f(x))))
```

rezultat odgovara klauzama:

```text
{P(x), Q(f(x))}
{P(x), R(x, f(x))}
```

Spoljašnja lista predstavlja konjunkciju, a svaka unutrašnja lista jednu disjunkciju literala. Zato `TRUE` predstavljamo kao `[]` (prazna konjunkcija je tačna), a `FALSE` kao `[[]]` (sadrži praznu, netačnu disjunkciju).

Implementacija razdvaja dva nivoa: `clauses` izdvaja klauze iz matrice, a `literals` izdvaja literale iz jedne klauze:

```haskell
toCNF :: Formula -> CNF
toCNF (Forall _ f) = toCNF f
toCNF formula = clauses formula
    where
        clauses TRUE = []
        clauses FALSE = [[]]
        clauses (And f g) = clauses f ++ clauses g
        clauses f = [literals f]

        literals (Or f g) = literals f ++ literals g
        literals atom@(Atom _ _) = [atom]
        literals literal@(Not (Atom _ _)) = [literal]

```

Kod konjunkcije spajamo dve liste klauza. Kada više nema konjunkcije, preostalu formulu posmatramo kao jednu klauzu, pa listu njenih literala obavijamo još jednom listom. Na primer, za `Or p (Or q r)` funkcija `literals` vraća `[p, q, r]`, a `clauses` vraća `[[p, q, r]]`, gde su `p`, `q` i `r` literali.

