import qualified Data.Map as Map
import qualified Data.Set as Set
import Data.Maybe (fromMaybe)


type Valuation = Map.Map Int Bool
type AtomSet = Set.Set Int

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

instance Show Formula where
    show TRUE = "T"
    show FALSE = "F"
    show (Var n) = "p" ++ show n
    show (Not f) = "~" ++ show f
    show (And f g) = "(" ++ show f ++ " & " ++ show g ++ ")"
    show (Or f g) = "(" ++ show f ++ " | " ++ show g ++ ")"
    show (Imp f g) = "(" ++ show f ++ " -> " ++ show g ++ ")"
    show (Iff f g) = "(" ++ show f ++ " <-> " ++ show g ++ ")"

complexity :: Formula -> Int

complexity TRUE = 0
complexity FALSE = 0
complexity (Var _) = 0
complexity (Not f) = 1 + complexity f
complexity (And f g) = 1 + complexity f + complexity g
complexity (Or f g) = 1 + complexity f + complexity g
complexity (Imp f g) = 1 + complexity f + complexity g
complexity (Iff f g) = 1 + complexity f + complexity g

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

atoms :: Formula -> AtomSet
atoms TRUE = Set.empty
atoms FALSE = Set.empty
atoms (Var n) = Set.singleton n
atoms (Not f) = atoms f
atoms (And f g) = Set.union (atoms f) (atoms g)
atoms (Or f g) = Set.union (atoms f) (atoms g)
atoms (Imp f g) = Set.union (atoms f) (atoms g)
atoms (Iff f g) = Set.union (atoms f) (atoms g)

initialValuation :: Formula -> Valuation
initialValuation f = Map.fromList [(a, False) | a <- Set.toAscList (atoms f)]

next :: Valuation -> Maybe Valuation
next v = helper (Map.keys v) v
    where
        helper [] v = Nothing
        helper (x:xs) v
            | v Map.! x = helper xs (Map.insert x False v)
            | otherwise = Just (Map.insert x True v) 

allValuations :: Formula -> [Valuation]
allValuations f = generate f (initialValuation f)
    where
        generate f v = v : case (next v) of
                        Nothing -> []
                        Just v' -> generate f v'

isSatisfiable :: Formula -> Maybe Valuation
isSatisfiable f = checkSat f (allValuations f)
    where
        checkSat f [] = Nothing
        checkSat f (v:vs) = if (evaluate f v) then (Just v) else (checkSat f vs) 

table :: Formula -> String
table f = unlines (header : map printRow (allValuations f))
    where
        as = Set.toAscList (atoms f)

        header = unwords ["p" ++ show a | a <- as] ++ " | " ++ show f

        printRow v = unwords [if value then "1 " else "0 " | (_, value) <- Map.toAscList v]
                     ++ " | " ++ (if evaluate f v then "1" else "0")

-- Cas 7

simplify :: Formula -> Formula
simplify TRUE = TRUE
simplify FALSE = FALSE
simplify (Var n) = Var n 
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

nnf :: Formula -> Formula
nnf TRUE = TRUE
nnf FALSE = FALSE
nnf (Var n) = Var n
nnf (Not f) = nnfNot f
nnf (And f g) = And (nnf f) (nnf g)
nnf (Or f g) = Or (nnf f) (nnf g)
nnf (Imp f g) = Or (nnfNot f) (nnf g)
nnf (Iff f g) = 
    And
        (Or (nnfNot f) (nnf g))
        (Or (nnf f) (nnfNot g))

nnfNot :: Formula -> Formula
nnfNot TRUE = FALSE
nnfNot FALSE = TRUE
nnfNot (Var n) = Not (Var n)
nnfNot (Not f) = nnf f
nnfNot (And f g) = Or (nnfNot f) (nnfNot g)
nnfNot (Or f g) = And (nnfNot f) (nnfNot g)
nnfNot (Imp f g) = And (nnf f) (nnfNot g)
nnfNot (Iff f g) = 
    And
        (Or (nnf f) (nnf g))
        (Or (nnfNot f) (nnfNot g))

data Literal = Literal Bool String

instance Show Literal where 
    show (Literal pol name) = if pol then name else "~" ++ name

type Clause = [Literal]
type NormalForm = [Clause]

atomName :: Int -> String
atomName n = "p" ++ show n

cross :: NormalForm -> NormalForm -> NormalForm
cross left right = [a ++ b | a <- left, b <- right]

cnfFromNnf :: Formula -> NormalForm
cnfFromNnf TRUE = []
cnfFromNnf FALSE = [[]]
cnfFromNnf (Var n) = [[Literal True (atomName n)]]
cnfFromNnf (Not (Var n)) = [[Literal False (atomName n)]]
cnfFromNnf (And f g) = cnfFromNnf f ++ cnfFromNnf g
cnfFromNnf (Or f g) = cross (cnfFromNnf f) (cnfFromNnf g) 
cnfFromNnf f = cnfFromNnf (nnf f)

cnf :: Formula -> NormalForm
cnf = cnfFromNnf . nnf . simplify 

negateLiteral :: Literal -> Literal
negateLiteral (Literal pol name) = Literal (not pol) name

freshSubstitution :: Int -> (Literal, Int)
freshSubstitution n = (Literal True ("s" ++ show n), n + 1)

tseitinBinary
    :: Formula
    -> Formula
    -> Int
    -> (Literal -> Literal -> Literal -> NormalForm)
    -> (Literal, Int, NormalForm)

tseitinBinary f g count makeClauses =
    let (left, countAfterLeft, clausesLeft) = tseitinRec f count 
        (right, countAfterRight, clausesRight) = tseitinRec g countAfterLeft
        (substitution, nextCount) = freshSubstitution countAfterRight
        newClauses = clausesLeft ++ clausesRight ++ (makeClauses substitution left right)
    in
       (substitution, nextCount, newClauses)

tseitinRec :: Formula -> Int -> (Literal, Int, NormalForm)
tseitinRec TRUE count =
    let (substitution, nextCount) = freshSubstitution count
    in (substitution, nextCount, [[substitution]])
tseitinRec FALSE count =
    let (substitution, nextCount) = freshSubstitution count
    in (substitution, nextCount, [[negateLiteral substitution]])
tseitinRec (Var n) count = (Literal True (atomName n), count, [])
tseitinRec (Not f) count =
    let (substitution, nextCount, clauses) = tseitinRec f count
    in (negateLiteral substitution, nextCount, clauses)
tseitinRec (And f g) count =
    tseitinBinary f g count $ \substitution left right ->
        [ [negateLiteral substitution, left]
        , [negateLiteral substitution, right]
        , [substitution, negateLiteral left, negateLiteral right]
        ]
tseitinRec (Or f g) count =
    tseitinBinary f g count $ \substitution left right ->
        [ [substitution, negateLiteral left]
        , [substitution, negateLiteral right]
        , [negateLiteral substitution, left, right]
        ]
tseitinRec (Imp f g) count =
    tseitinBinary f g count $ \substitution left right ->
        [ [substitution, left]
        , [substitution, negateLiteral right]
        , [negateLiteral substitution, negateLiteral left, right]
        ]
tseitinRec (Iff f g) count =
    tseitinBinary f g count $ \substitution left right ->
        [ [substitution, left, right]
        , [substitution, negateLiteral left, negateLiteral right]
        , [negateLiteral substitution, negateLiteral left, right]
        , [negateLiteral substitution, left, negateLiteral right]
        ]

tseitin :: Formula -> NormalForm
tseitin f = clauses ++ [[substitution]]
    where (substitution, _, clauses) = tseitinRec f 1

main = do
    let f = Or (And (Var 0) TRUE) (Imp FALSE (Var 1))

    print f
    print $ simplify f    

    let g = Or (Not (Imp (Var 0) (And (Var 1) (Var 2)))) (Var 3)
    print g 
    print $ nnf g

    let left = [[Literal True "p0"], [Literal True "p1"]]
    let right = [[Literal True "p2"], [Literal True "p3"]]
    print $ cross left right

    let f = Imp (Or (Var 0) FALSE) (And (Var 1) (Var 2))
    print $ cnf f

    print $ freshSubstitution 5

    let f1 = Iff (Imp (Var 0) (Not (Var 1))) (Not (And (Var 2) (Var 3)))
    print $ tseitin f1