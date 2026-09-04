This is my take on the [Codyssi 2025 "Atlantis" challenge](https://www.codyssi.com/challenge_set_2?).<br>

Every day is solved in Databricks SQL as a single query that parses the input and computes all three parts at once (Codyssi puzzles have **three** parts each, not two).<br>
Usually with Databricks we prefer to tackle massive amounts of data with not too complex algorithms.<br>
Here it's the opposite, few data but complex algorithms!<br>

These are solved on [Lakehouse//RT (Reyden)](https://docs.databricks.com/aws/compute/sql-warehouse/real-time), Databricks' real-time SQL engine.<br>
Reyden doesn't support `read_files`, so each puzzle input is pre-loaded into a small one-column table `tbl_codyssi2025_NN` and the queries read from there.<br>
16 of the 18 days run on a Reyden "Small" warehouse. Two fall back to a classic Small DBSQL warehouse — **day 16** (Leviathan Mindscape), which trips a Reyden optimizer/Photon internal error on its map-of-structs shape, and **day 18** (Cataclysmic Escape), which is simply too heavy for Reyden. Both are documented in the query files.<br>

Beware, git display of the databricks ipynb extension is not perfect, but it's only the display.<br>
If you have a doubt with what you're seeing check the raw code.<br>

Most of the solutions rely on the databricks specific [Aggregate](https://docs.databricks.com/aws/en/sql/language-manual/functions/aggregate) / [Reduce](https://docs.databricks.com/aws/en/sql/language-manual/functions/reduce) function.<br>
This function walks an array and does more or less whatever you want while at it, using an accumulator of any type to hold intermediate results.<br>
It's extremely powerful, but it also has some flaws: no break logic, and it can get super complex to read.<br>
All my solutions are set based, but leaning on that function makes them look less SQLy than DuckDB solutions.<br>

From a performance PoV they aren't competitive with C, C++, Rust… solutions that run in μs, but the code should scale.<br>
The times below are the **Tasks total time** (the actual compute) from the query profile, taking the fastest of a few warm runs with the result cache disabled.<br>
As all queries run in a single task I think it's fair enough. Below ~100 ms the wall clock is basically fixed engine overhead, so I report compute.<br>

Breakdown per day (task time, all three parts in one query)

**Day 1** - Compass Calibration - 0 ms<br>
A signed running total. Part 1 sums the magnitudes with the given +/- signs, part 2 with the signs reversed, and part 3 pairs the digits into two-digit numbers first — all three fall out of one `aggregate`.<br>

**Day 2** - Absurd Arithmetic - 0 ms<br>
Parse a list of ADD / MULTIPLY / POWER functions and a list of qualities, then fold the functions over the values.<br>

**Day 3** - Supplies in Surplus - 1 ms<br>
Boxes given as coordinate ranges; compute the per-box sizes for parts 1 and 2, and the largest pairwise combination for part 3.<br>

**Day 4** - Aeolian Transmissions - 4 ms<br>
A little cipher over the string: sum the character codes, then the edge-trimmed variant, then a further re-encoding for part 3.<br>

**Day 5** - Patron Islands - 3 ms<br>
Points and their Manhattan distances: part 1 is the spread (max − min), the later parts sort and pair the coordinates by distance.<br>

**Day 6** - Lotus Scramble - 3 ms<br>
Unscramble a messy string. I kept two takes in the file (an "array edition" and a "string edition") — character reshuffling and counting.<br>

**Day 7** - Siren Disruption - 7 ms<br>
Apply a sequence of swap operations to a frequency list and read a test position, tracking the swaps in one aggregate.<br>

**Day 8** - Risky Shortcut - 4 ms<br>
String reductions: count the lowercase letters, a digit-vs-length balance, then a nested per-character reduction for part 3. (This one used to need a classic warehouse — it now runs on Reyden.)<br>

**Day 9** - Windy Bargain - 0 ms<br>
The tough one to express in SQL. It's a transaction settlement that has to keep track of the intermediary balances and the transactions that can't yet be processed, which leads to a 4-level nested aggregate. Not elegant, but that's the best I could do.<br>

**Day 10** - Cyclops Chaos - 7 ms<br>
A grid of numbers: part 1 is the smallest row-sum / column-sum, part 2 iterates a reduction over the grid for a number of rounds.<br>

**Day 11** - Games in a Storm - 0 ms<br>
Arbitrary-base arithmetic: convert each number from its own base to base 10 (part 1 is the max), then convert a sum into base 68 for the later parts.<br>

**Day 12** - Challenging the Whirlpool - 21 ms<br>
Matrix operations: apply ADD / SUBTRACT / MULTIPLY BY to a chosen ROW, COL or ALL of a grid, in sequence.<br>

**Day 13** - Laestrygonian Guards - 8 ms<br>
A weighted graph (`STT -> MFP | 5`); an aggregate traversal that follows the highest-frequency path each round.<br>

**Day 14** - Crucial Crafting - 5 ms<br>
Items with quality / cost / materials: part 1 takes the best five, the later parts are a knapsack-style selection under a budget.<br>

**Day 15** - Artifacts at Atlantis - 18 ms<br>
A tree of nodes referenced by parent index; traverse the hierarchy level by level.<br>

**Day 16** - Leviathan Mindscape - ~5 s *(Small DBSQL)*<br>
A folding / face-rotation puzzle where each move is applied to the faces of a structure. Parts 2 and 3 build a struct per face inside a higher-order function over a map, a shape Reyden's optimizer can't lower (it fails at plan time — the file has a minimal repro and the array-based workaround), so it runs on a classic warehouse and it's heavy.<br>

**Day 17** - Spiralling Stairs - 204 ms<br>
Path counting on a staircase graph (S1 / S2 nodes with moves and edges); the state grows each level, which makes it the most expensive Reyden day.<br>

**Day 18** - Cataclysmic Escape - ~10 s *(Small DBSQL)*<br>
The finale and the heavyweight. Parse `Nx+Ny+Nz+Na DIVIDE d HAS REMAINDER r | DEBRIS VELOCITY (…)` rules and search the integer grid that satisfies them under the moving debris. I rewrote the lookups from maps to dense arrays (O(n) → O(1)) to keep it tractable, but it's still far too big for Reyden, so it runs on a classic warehouse.<br>

Every day's three parts were verified identical across repeated runs.<br>
