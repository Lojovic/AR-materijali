import qualified Data.Map as Map
import Data.Map (Map)
import qualified Data.Set as Set
import Data.Set (Set)
import Data.Maybe (fromMaybe)

-- Čas 9

data Term = 
      Variable String
    | Function String [Term]
    deriving (Eq)

data Formula =
      TRUE 
    | FALSE
    | Atom String [Term]
    | Not Formula
    | And Formula Formula
    | Or Formula Formula
    | Imp Formula Formula
    | Iff Formula Formula
    | Forall String Formula
    | Exists String Formula

commaSeparated :: [String] -> String
commaSeparated [] = ""
commaSeparated [value] = value
commaSeparated (val : vals) = val ++ ", " ++ (commaSeparated vals)

instance Show Term where
    show (Variable name) = name
    show (Function symbol []) = symbol
    show (Function symbol args) = symbol ++ "(" ++ commaSeparated (map show args) ++ ")"

instance Show Formula where
    show TRUE = "T"
    show FALSE = "F"
    show (Atom symbol []) = symbol
    show (Atom symbol args) = symbol ++ "(" ++ commaSeparated (map show args) ++ ")"
    show (Not f) = "~" ++ show f
    show (And f g) = "(" ++ show f ++ " & " ++ show g ++ ")"
    show (Or f g) = "(" ++ show f ++ " | " ++ show g ++ ")"
    show (Imp f g) = "(" ++ show f ++ " -> " ++ show g ++ ")"
    show (Iff f g) = "(" ++ show f ++ " <-> " ++ show g ++ ")"
    show (Forall var f) = "A" ++ var ++ ". " ++ show f 
    show (Exists var f) = "E" ++ var ++ ". " ++ show f 

data Signature = Signature {
      functionArities :: Map String Int
    , relationArities :: Map String Int
}

type Domain = Set Int
type DomainFunction = [Int] -> Int
type DomainRelation = [Int] -> Bool 

data LStructure = LStructure {
      signature :: Signature
    , domain :: Domain
    , functions :: Map String DomainFunction
    , relations :: Map String DomainRelation
}

type Valuation = Map String Int

checkTermSignature :: Term -> Signature -> Bool
checkTermSignature (Variable _) _ = True 
checkTermSignature (Function symbol args) signature =
    Map.lookup symbol (functionArities signature) == Just (length args)
    && all (\term -> checkTermSignature term signature) args  

checkSignature :: Formula -> Signature -> Bool
checkSignature TRUE _ = True
checkSignature FALSE _ = True
checkSignature (Atom symbol args) signature = 
    Map.lookup symbol (relationArities signature) == Just (length args)
    && all (\term -> checkTermSignature term signature) args  
checkSignature (Not f) signature = checkSignature f signature
checkSignature (And f g) signature =
    checkSignature f signature && checkSignature g signature
checkSignature (Or f g) signature =
    checkSignature f signature && checkSignature g signature
checkSignature (Imp f g) signature =
    checkSignature f signature && checkSignature g signature
checkSignature (Iff f g) signature =
    checkSignature f signature && checkSignature g signature
checkSignature (Forall var f) signature = checkSignature f signature
checkSignature (Exists var f) signature = checkSignature f signature

evaluateTerm :: Term -> LStructure -> Valuation -> Int
evaluateTerm (Variable name) structure valuation =
    fromMaybe
    (error "Variable not in valuation")
    (Map.lookup name valuation)
evaluateTerm (Function symbol args) structure valuation =
    fromMaybe
    (error "Function not in structure")
    (Map.lookup symbol (functions structure)) $ argsList
    where
        argsList = map (\term -> evaluateTerm term structure valuation) args

evaluate :: Formula -> LStructure -> Valuation -> Bool
evaluate TRUE _ _ = True
evaluate FALSE _ _ = False
evaluate (Atom symbol args) structure valuation =
    fromMaybe
    (error "Relation not in structure")
    (Map.lookup symbol (relations structure)) $ argsList
    where
        argsList = map (\term -> evaluateTerm term structure valuation) args
evaluate (Not f) structure valuation = not $ evaluate f structure valuation
evaluate (And f g) structure valuation =
    evaluate f structure valuation && evaluate g structure valuation
evaluate (Or f g) structure valuation =
    evaluate f structure valuation || evaluate g structure valuation
evaluate (Imp f g) structure valuation =
    (not $ evaluate f structure valuation) || evaluate g structure valuation
evaluate (Iff f g) structure valuation =
    evaluate f structure valuation == evaluate g structure valuation
evaluate (Forall var f) structure valuation =
    all (\value -> evaluate f structure (Map.insert var value valuation))
        (Set.toList (domain structure))
evaluate (Exists var f) structure valuation =
    any (\value -> evaluate f structure (Map.insert var value valuation))
        (Set.toList (domain structure))

termVariables :: Term -> Set String
termVariables (Variable name) = Set.singleton name
termVariables (Function _ args) =
    Set.unions (map termVariables args)

allVariables :: Formula -> Set String
allVariables TRUE = Set.empty
allVariables FALSE = Set.empty
allVariables (Atom _ args) =
    Set.unions (map termVariables args)
allVariables (Not f) = allVariables f
allVariables (And f g) = 
    Set.union (allVariables f) (allVariables g)
allVariables (Or f g) = 
    Set.union (allVariables f) (allVariables g)
allVariables (Imp f g) = 
    Set.union (allVariables f) (allVariables g)
allVariables (Iff f g) = 
    Set.union (allVariables f) (allVariables g)
allVariables (Forall var f) = 
    Set.insert var (allVariables f)
allVariables (Exists var f) = 
    Set.insert var (allVariables f)

freeVariables :: Formula -> Set String
freeVariables TRUE = Set.empty
freeVariables FALSE = Set.empty
freeVariables (Atom _ args) =
    Set.unions (map termVariables args)
freeVariables (Not f) = freeVariables f
freeVariables (And f g) = 
    Set.union (freeVariables f) (freeVariables g)
freeVariables (Or f g) = 
    Set.union (freeVariables f) (freeVariables g)
freeVariables (Imp f g) = 
    Set.union (freeVariables f) (freeVariables g)
freeVariables (Iff f g) = 
    Set.union (freeVariables f) (freeVariables g)
freeVariables (Forall var f) = 
    Set.delete var (freeVariables f)
freeVariables (Exists var f) = 
    Set.delete var (freeVariables f)

containsTermVariable :: Term -> String -> Bool
containsTermVariable (Variable name) variable = name == variable
containsTermVariable term variable =
    Set.member variable (termVariables term)

containsVariable :: Formula -> String -> Bool -> Bool
containsVariable f variable allowBounded
    | allowBounded = Set.member variable (allVariables f)
    | otherwise = Set.member variable (freeVariables f)

freshVariable :: Formula -> Term -> String
freshVariable formula term =
    head [candidate |  num <- [1..]
                , let candidate = "u" ++ show num
                , Set.notMember candidate usedVariables]
    where
        usedVariables = Set.union (allVariables formula) (termVariables term)

substituteTerm :: Term -> String -> Term -> Term
substituteTerm var@(Variable name) variable replacement
    | name == variable = replacement
    | otherwise = var 
substituteTerm (Function symbol args) variable replacement =
    Function symbol (map (\term -> substituteTerm term variable replacement) args)

substituteQuantifier
    :: (String -> Formula -> Formula)
    -> Formula
    -> String
    -> Formula
    -> String
    -> Term
    -> Formula

substituteQuantifier constructor quantified bound formula variable replacement 
    | bound == variable = quantified
    | not (containsVariable formula variable False) = quantified
    | containsTermVariable replacement bound =
        constructor fresh (substituteFormula renamed variable replacement)
    | otherwise = constructor bound (substituteFormula formula variable replacement)
    where
        fresh = freshVariable quantified replacement
        renamed = substituteFormula formula bound (Variable fresh)

substituteFormula :: Formula -> String -> Term -> Formula
substituteFormula TRUE _ _ = TRUE
substituteFormula FALSE _ _ = FALSE

substituteFormula (Atom symbol args) variable replacement =
    Atom symbol (map (\term -> substituteTerm term variable replacement) args)
substituteFormula (Not f) variable replacement = Not (substituteFormula f variable replacement)
substituteFormula (And f g) variable replacement =
    And (substituteFormula f variable replacement) (substituteFormula g variable replacement)
substituteFormula (Or f g) variable replacement =
    Or (substituteFormula f variable replacement) (substituteFormula g variable replacement)
substituteFormula (Imp f g) variable replacement =
    Imp (substituteFormula f variable replacement) (substituteFormula g variable replacement)
substituteFormula (Iff f g) variable replacement =
    Iff (substituteFormula f variable replacement) (substituteFormula g variable replacement)
substituteFormula formula@(Forall var f) variable replacement =
    substituteQuantifier Forall formula var f variable replacement 
substituteFormula formula@(Exists var f) variable replacement =
    substituteQuantifier Exists formula var f variable replacement


-- Cas 10

simplify :: Formula -> Formula
simplify TRUE = TRUE
simplify FALSE = FALSE
simplify atom@(Atom _ _) = atom 
simplify (Not f) = case (simplify f) of
    TRUE -> FALSE
    FALSE -> TRUE
    f' -> Not f'
simplify (And f g) = case (simplify f, simplify g) of
    (FALSE, _) -> FALSE
    (_, FALSE) -> FALSE
    (TRUE, g') -> g'
    (f', TRUE) -> f'
    (f', g') -> And f' g'
simplify (Or f g) = case (simplify f, simplify g) of
    (TRUE, _) -> TRUE
    (_, TRUE) -> TRUE
    (FALSE, g') -> g'
    (f', FALSE) -> f'
    (f', g') -> Or f' g'
simplify (Imp f g) = case (simplify f, simplify g) of
    (TRUE, g') -> g'
    (_, TRUE) -> TRUE
    (FALSE, _) -> TRUE
    (f', FALSE) -> Not f'
    (f', g') -> Imp f' g'
simplify (Iff f g) = case (simplify f, simplify g) of
    (TRUE, g') -> g'
    (f', TRUE) -> f'
    (FALSE, g') -> simplify (Not g')
    (f', FALSE) -> Not f'
    (f', g') -> Iff f' g'
simplify (Forall var f) = simplifyQuantifier Forall var f
simplify (Exists var f) = simplifyQuantifier Exists var f

simplifyQuantifier
    :: (String -> Formula -> Formula)
    -> String -> Formula -> Formula

simplifyQuantifier constructor var formula 
    | Set.notMember var (freeVariables (simplify formula)) =
        simplify formula
    | otherwise =
        constructor var (simplify formula)

nnf :: Formula -> Formula
nnf TRUE = TRUE
nnf FALSE = FALSE
nnf atom@(Atom _ _) = atom
nnf (Not f) = nnfNot f
nnf (And f g) = And (nnf f) (nnf g)
nnf (Or f g) = Or (nnf f) (nnf g)
nnf (Imp f g) = Or (nnfNot f) (nnf g)
nnf (Iff f g) = 
    And
        (Or (nnfNot f) (nnf g))
        (Or (nnf f) (nnfNot g))
nnf (Forall var f) = Forall var (nnf f)
nnf (Exists var f) = Exists var (nnf f)

nnfNot :: Formula -> Formula
nnfNot TRUE = FALSE
nnfNot FALSE = TRUE
nnfNot atom@(Atom _ _) = Not atom
nnfNot (Not f) = nnf f
nnfNot (And f g) = Or (nnfNot f) (nnfNot g)
nnfNot (Or f g) = And (nnfNot f) (nnfNot g)
nnfNot (Imp f g) = And (nnf f) (nnfNot g)
nnfNot (Iff f g) = 
    And
        (Or (nnf f) (nnf g))
        (Or (nnfNot f) (nnfNot g))
nnfNot (Forall var f) = Exists var (nnfNot f)
nnfNot (Exists var f) = Forall var (nnfNot f)

freshVariableForFormulas :: Formula -> Formula -> String
freshVariableForFormulas formula1 formula2 =
    head [candidate |  num <- [1..]
                , let candidate = "u" ++ show num
                , Set.notMember candidate usedVariables]
    where
        usedVariables = Set.union (allVariables formula1) (allVariables formula2)

pullFromLeft
    :: (String -> Formula -> Formula)
    -> (Formula -> Formula -> Formula)
    -> String -> Formula -> Formula -> Formula

pullFromLeft quantifier operator var left right
    | Set.member var (allVariables right) =
        quantifier fresh (pullQuantifiers (operator renamed right))
    | otherwise =
        quantifier var (pullQuantifiers (operator left right))
    where
        fresh = freshVariableForFormulas left right 
        renamed = substituteFormula left var (Variable fresh)

pullFromRight
    :: (String -> Formula -> Formula)
    -> (Formula -> Formula -> Formula)
    -> String -> Formula -> Formula -> Formula

pullFromRight quantifier operator var left right 
    | Set.member var (allVariables left) =
        quantifier fresh (pullQuantifiers (operator left renamed))
    | otherwise =
        quantifier var (pullQuantifiers (operator left right))
    where
        fresh = freshVariableForFormulas left right 
        renamed = substituteFormula right var (Variable fresh)

pullBinary
    :: (Formula -> Formula -> Formula)
    -> Formula -> Formula -> Formula
pullBinary operator (Forall var f) g = pullFromLeft Forall operator var f g 
pullBinary operator (Exists var f) g = pullFromLeft Exists operator var f g 
pullBinary operator f (Forall var g) = pullFromRight Forall operator var f g 
pullBinary operator f (Exists var g) = pullFromRight Exists operator var f g 
pullBinary operator f g = operator f g 

mergeQuantifiers
    :: (String -> Formula -> Formula)
    -> (Formula -> Formula -> Formula)
    -> String -> Formula -> String -> Formula -> Formula

mergeQuantifiers quantifier operator varLeft left varRight right 
    | varLeft == varRight =
        quantifier varLeft (pullQuantifiers (operator left right))
    | otherwise =
        quantifier fresh (pullQuantifiers (operator leftRenamed rightRenamed))
    where
        fresh = freshVariableForFormulas left right
        leftRenamed = substituteFormula left varLeft (Variable fresh)
        rightRenamed = substituteFormula right varRight (Variable fresh)

pullQuantifiers :: Formula -> Formula
pullQuantifiers (And (Forall var1 f1)(Forall var2 f2)) =
    mergeQuantifiers Forall And var1 f1 var2 f2
pullQuantifiers (Or (Exists var1 f1)(Exists var2 f2)) =
    mergeQuantifiers Exists Or var1 f1 var2 f2
pullQuantifiers (And f g) = pullBinary And (prenex f) (prenex g)
pullQuantifiers (Or f g) = pullBinary Or (prenex f) (prenex g)
pullQuantifiers formula = formula

prenex :: Formula -> Formula
prenex TRUE = TRUE
prenex FALSE = FALSE
prenex atom@(Atom _ _) = atom
prenex (Not atom@(Atom _ _)) = Not atom
prenex formula@(And f g) = pullQuantifiers formula
prenex formula@(Or f g) = pullQuantifiers formula
prenex (Forall var f) = Forall var (prenex f)
prenex (Exists var f) = Exists var (prenex f)
prenex formula = formula

prenexNormalForm :: Formula -> Formula
prenexNormalForm = prenex . nnf . simplify

freshFunctionSymbol :: Int -> Signature -> (String, Signature)
freshFunctionSymbol arity signature =
    (symbol, newSignature)
    where
        symbol = head [candidate |  num <- [1..]
                                    , let candidate = "f" ++ show num
                                    , Map.notMember candidate (functionArities signature)
                                    , Map.notMember candidate (relationArities signature)]
        newSignature = signature {
            functionArities = Map.insert symbol arity (functionArities signature)
        }

skolemWithUniversals
    :: Formula -> Signature -> Set String
    -> (Formula, Signature)

skolemWithUniversals (Forall var formula) signature universals =
    (Forall var transformed, newSignature)
    where
        (transformed, newSignature) = skolemWithUniversals formula signature (Set.insert var universals)
skolemWithUniversals (Exists var formula) signature universals =
    skolemWithUniversals substituted newSignature universals
    where
        (freshFunction, newSignature) = freshFunctionSymbol (Set.size universals) signature
        arguments = map Variable (Set.toList universals)
        substituted = substituteFormula formula var (Function freshFunction arguments)
skolemWithUniversals formula signature _ =
    (formula, signature)

skolem :: Formula -> Signature -> (Formula, Signature)
skolem formula signature = skolemWithUniversals formula signature Set.empty

distributeOr :: Formula -> Formula -> Formula
distributeOr (And f g) h =
    And (distributeOr f h) (distributeOr g h)
distributeOr f (And g h) =
    And (distributeOr f g) (distributeOr f h)
distributeOr f g =
    Or f g

cnf :: Formula -> Formula
cnf (Forall var f) = Forall var (cnf f)
cnf TRUE = TRUE
cnf FALSE = FALSE
cnf atom@(Atom _ _) = atom
cnf literal@(Not (Atom _ _)) = literal
cnf (And f g) = And (cnf f) (cnf g)
cnf (Or f g) = distributeOr (cnf f) (cnf g)
cnf formula = formula

type Clause = [Formula]
type CNF = [Clause]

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

main = do
    let f1 = Forall "x" (And (Atom "P" [(Variable "y")]) TRUE)
    print $ simplify f1

    let f2 = Not (Forall "x" (Imp (Atom "P" [(Variable "x")])
             (Exists "y" (Atom "Q" [(Variable "x"), (Variable "y")]))))
    print $ nnf f2

    let f3 = Forall "x" (Atom "P" [(Variable "x")]) 
    let f4 = Atom "Q" [(Variable "x")]
    print $ pullQuantifiers (And f3 f4)

    let f5 = Forall "x" (Forall "y"
                (Atom "P" [Variable "x", Variable "y"]))
    let f6 = Forall "a" (Forall "b"
                (Atom "Q" [Variable "a", Variable "b"]))
    print $ prenexNormalForm (And f5 f6)

    let f7 = Forall "x" (Exists "y" (Forall "z" (Exists "w" 
            (Atom "R" [(Variable "x"), (Variable "y"), (Variable "z"), (Variable "w")]))))
    let signature = Signature {
        functionArities = Map.empty,
        relationArities = Map.fromList [("R", 4)]
    }
    print $ fst (skolem f7 signature)

    let f8 = Forall "x" (Exists "y"
                (Or (Atom "P" [Variable "x"])
                    (And (Atom "Q" [Variable "y"])
                         (Atom "R" [Variable "x", Variable "y"]))))
    let signature8 = Signature {
        functionArities = Map.empty,
        relationArities = Map.fromList [("P", 1), ("Q", 1), ("R", 2)]
    }
    let (skolemized, extendedSignature) =
            skolem (prenexNormalForm f8) signature8
    let cnfFormula = cnf skolemized
    print cnfFormula
    print (toCNF cnfFormula)
