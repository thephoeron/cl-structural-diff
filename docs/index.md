# cl-structural-diff documentation

The library is at version 0.0.1: the skeleton and the test harness
(milestone 1 of [BUILD-PLAN.md](../BUILD-PLAN.md)). There is nothing to
diff with yet. These pages grow with each milestone.

The library is in layers, one package each. The top-level package
`cl-structural-diff` exports every symbol the others export, so code that
uses the library needs only that one.

| Page | Package | State |
| --- | --- | --- |
| [Conditions](conditions.md) | `cl-structural-diff/conditions` | The hierarchy is in place. |
| [Nodes](nodes.md) | `cl-structural-diff/nodes` | Stub: the package exports nothing yet. |
| [Matching](matching.md) | `cl-structural-diff/matching` | Stub: the package exports nothing yet. |
| [Edits](edits.md) | `cl-structural-diff/edits` | Stub: the package exports nothing yet. |
| [Testing](testing.md) | `cl-structural-diff/tests`, `cl-structural-diff/harness` | The harness, the runner, the coverage script and the deliberate-break script. |

## Loading

The library has no dependencies. With the checkout where ASDF can find it:

```lisp
(asdf:load-system "cl-structural-diff")
(asdf:test-system "cl-structural-diff")
```
