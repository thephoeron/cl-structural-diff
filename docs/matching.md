# Matching

Package `cl-structural-diff/matching`. The top-level package
`cl-structural-diff` exports the same symbols.

Matching finds which node of one tree, the base, stands for which node of
another, the target. [`diff`](edits.md#diff) works out its edit script
from the pairs that matching finds. The matcher itself is internal: this
package exports the hook for semantic levels, the equality of trees at a
level, and the similarity of two trees.

```lisp
(similarity (node-from-object '(f a b))
            (node-from-object '(f a c)))          ; => 1/2
(equivalent-p (node-from-object '(a "b"))
              (node-from-object '(a "b")))        ; => T
```

## How two trees are matched

Two nodes can be paired only when they have the same kind and the same
label. Labels are compared as [`node-equal`](nodes.md) compares them:
`string=` for two strings, `eql` otherwise. The matcher pairs nodes in
four steps.

1. **The roots.** The two roots are paired. When they can't be, nothing is
   paired, and the edit script replaces the whole tree. When `diff` is
   given a `key`, the children of the two roots with the same key are
   paired next, the first of the base with the first of the target when a
   key comes more than once, and only when the two may be paired. Each of
   these pairs goes through steps 3 and 4 once step 2 is done. Keys count
   only for the children of the roots.
2. **Identical subtrees.** Each subtree of the target with at least
   `min-size` nodes, the largest first, is paired with an equal subtree of
   the base wherever it sits, and so is everything under the two. When
   several subtrees of the base would do, the child of the partner of the
   target's parent at the target's own index is taken, then another child
   of that partner, then the one at the same path, then the first a reader
   meets. A subtree paired this way that is not where it was becomes a
   move.
3. **Aligning children.** For each pair, from the roots down, the children
   of the two nodes are lined up as two sequences, by their longest common
   subsequence of children that are partners already or equal. Equal
   children left over are paired too; they become moves.
4. **The gaps.** Between two aligned children is a gap: the children of
   each side left over there.
   - A wrap is looked for first: a new node in the target whose children
     are a run of nodes of the base. Then an unwrap: a node of the base
     whose children are a run of nodes of the target. The children of a
     wrap or an unwrap must land in order and side by side.
   - When the gap holds at most `budget` nodes, the exact tree edit
     distance of Zhang and Shasha (1989) pairs what is left.
   - When it holds more, nodes are paired by `similarity`, the most
     similar first, and each pair goes through steps 3 and 4 in turn.
     Nodes less similar than `threshold` are not paired. What is left over
     facing each other in such a gap is replaced, and the replace says that
     it is a fallback (see [`diff`](edits.md#diff)).

Hash values are never used to choose between candidates, so the same two
trees give the same script on every implementation.

The defaults are `min-size` 2, `threshold` 1/2 and `budget` 64. The first
two follow the defaults of GumTree (Falleri and others, 2014) as far as I
know, but I have not checked them against GumTree's source, and GumTree
counts the height of a subtree where `min-size` counts its nodes. None of
the three has been tuned: treat them as a first guess.

## level-equal-p

Generic function. `(level-equal-p level a b)`

True if the trees whose roots are the nodes `a` and `b` are the same at
the semantic level `level`. This is the hook for semantic levels: a level
is a method on it.

Level 1, layout, is the only level in this version. It compares trees by
`node-equal`, so source ranges and trivia do not count. Any other level
signals an error of type `structural-diff-type-error` until a method is
defined for it. `diff` checks the level before it starts.

The matcher uses this function wherever it compares two subtrees, so a
method changes what `diff` treats as equal:

```lisp
(defmethod level-equal-p ((level (eql :same-kind)) a b)
  (eq (node-kind a) (node-kind b)))

(equivalent-p (node-from-object '(a b))
              (node-from-object '(c))
              :level :same-kind)                  ; => T
```

## equivalent-p

Function. `(equivalent-p a b &key (level 1))`

True if the trees whose roots are the nodes `a` and `b` are the same at
the semantic level `level`. It calls `level-equal-p`.

## similarity

Function. `(similarity a b)`

How alike the trees whose roots are the nodes `a` and `b` are, as a
rational from 0 to 1. It is the Dice coefficient of the bags of the hashes
of their subtrees: twice the number of subtrees the two have in common,
counted with repeats, over the number of subtrees of both. Equal trees
give 1, and trees with no subtree in common give 0. It is the same both
ways.

Subtrees are compared by hash only, so on the rare collision of two hashes
the answer is a little too high.

## Limits

- Over the budget, the pairing by similarity is greedy, so the script may
  be longer than it needs to be.
- When the roots can't be paired, for example when a list becomes a
  vector, the whole tree is replaced, however much is the same inside.
  On random trees this is where scripts come out furthest from the
  shortest (see [Testing](testing.md#scripts-against-the-tree-edit-distance)).
- Only level 1 exists. The other levels are on the roadmap in
  [notes/BUILD-PLAN.md](https://github.com/thephoeron/cl-structural-diff/blob/main/notes/BUILD-PLAN.md).
