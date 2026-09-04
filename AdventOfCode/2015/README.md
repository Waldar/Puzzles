This is my take on [Advent of Code 2015](https://adventofcode.com/2015).<br>

I've 100% completed this challenge using Databricks SQL — every day is a single query that parses the input and computes both parts at once.<br>
Usually with Databricks we prefer to tackle massive amounts of data with not too complex algorithms.<br>
Here it's the opposite, few data but complex algorithms!<br>

Unlike my other years, this set is solved on [Lakehouse//RT (Reyden)](https://docs.databricks.com/aws/compute/sql-warehouse/real-time), Databricks' real-time SQL engine.<br>
Reyden doesn't support `read_files`, so each puzzle input is pre-loaded into a tiny one-column table `tbl_aoc2015_NN` and the queries read from there instead of the volume.<br>
23 of the 25 days run on a Reyden "Small" warehouse. Two fall back to a classic Small DBSQL warehouse: **day 9** (Reyden raises an internal Photon error on the Held-Karp nested aggregate) and **day 10** (the Conway cosmological-decay method is fastest there).<br>

Beware, git display of the databricks ipynb extension is not perfect, but it's only the display.<br>
If you have a doubt with what you're seeing check the raw code.<br>

Most of the solutions rely on the databricks specific [Aggregate](https://docs.databricks.com/aws/en/sql/language-manual/functions/aggregate) / [Reduce](https://docs.databricks.com/aws/en/sql/language-manual/functions/reduce) function.<br>
This function walks an array and does more or less whatever you want while at it, using an accumulator of any type to hold intermediate results.<br>
It's extremely powerful, but it also has some flaws: no break logic, and it can get super complex to read (especially when you don't comment the code... dummy me).<br>
All my solutions are set based, but leaning on that function makes them look less SQLy than DuckDB solutions.<br>

One nice thing about running on Reyden: its vectorized array / higher-order-function kernels crush classic row-based Photon on the "rebuild a big array inside a loop" puzzles.<br>
Day 6's million-cell light grid, for instance, runs in ~46 ms on Reyden versus ~2.4 s on a classic warehouse.<br>

From a performance PoV they aren't competitive with C, C++, Rust… solutions that run in μs, but the code should scale to millions of rows :-)<br>
The times below are the **Tasks total time** (the actual compute) from the query profile, taking the fastest of several warm runs with the result cache disabled.<br>
As all queries run in a single task I think it's fair enough. Below ~100 ms the wall clock is basically fixed engine overhead, so I report compute.<br>

I later ran an optimization pass on the heavier days — days 3, 11, 17, 20, 22 and 23 got real compute cuts, noted below.<br>

Breakdown per day (task time)

**Day 1** - Not Quite Lisp - 2 ms<br>
Map `(` / `)` to +1 / -1 and take a running sum; part 2 is the first position where that sum first hits -1.<br>

**Day 2** - I Was Told There Would Be No Math - 0 ms<br>
Parse each `LxWxH`, sum the wrapping paper + slack (part 1) and the ribbon + bow (part 2). Pure per-row arithmetic.<br>

**Day 3** - Perfectly Spherical Houses in a Vacuum - 3 ms<br>
Turn each move into a ±1 / ±100 step, get the cumulative position with a window `SUM`, and count distinct positions (part 2 splits the moves by parity for Santa and Robo-Santa).<br>
*Optimized*: the first version accumulated every position in a growing array (O(N²)); the window rewrite cut the compute ~12×.<br>

**Day 4** - The Ideal Stocking Stuffer - 1 436 ms<br>
The heavy one. Brute-force MD5 over a big range looking for hashes starting with five then six zeros. Both parts share one `md5` per row — it's genuinely ~8M hashes, so nothing to shave.<br>

**Day 5** - Doesn't He Have Intern-Elves For This? - 1 ms<br>
The two "nice string" rulesets expressed with regex and `exists` over each line.<br>

**Day 6** - Probably a Fire Hazard - 753 ms<br>
A 1000×1000 light grid folded through the ~300 instructions inside a single `aggregate`, touching only each instruction's rectangle with `slice || transform || slice`. On/off/toggle (part 1) and brightness (part 2) are done together in one smallint-encoded pass. This is where Reyden's vectorized arrays pay off big.<br>

**Day 7** - Some Assembly Required - 104 ms<br>
The little logic-gate circuit solved as a topological fixpoint: an `aggregate` repeatedly resolves every wire whose inputs are already known, carrying the values in a map. Part 2 feeds part 1's value back into wire `b`.<br>

**Day 8** - Matchsticks - 0 ms<br>
String-length accounting for the escapes and re-encoding, pure per-row arithmetic with a couple of regex replaces.<br>

**Day 9** - All in a Single Night - 141 ms *(Small DBSQL)*<br>
Shortest / longest route over all the cities, Held-Karp style in an aggregate. Reyden trips an internal Photon error here — the partial-path arrays blow past its vectorized array-child limit — so this one runs on a classic warehouse.<br>

**Day 10** - Elves Look, Elves Say - 56 ms *(Small DBSQL)*<br>
Look-and-say via [Conway's cosmological decay](https://en.wikipedia.org/wiki/Look-and-say_sequence#Cosmological_decay): decompose the string into the 92 audioactive "elements" and just decay a small multiset each generation, so 40/50 iterations are almost free. A regexp version that churns the actual growing string is in the file too (~2.3 s).<br>

**Day 11** - Corporate Policy - 221 ms<br>
Passwords as base-26 numbers: increment, then validate the rules.<br>
*Optimized*: hoist the constant base conversion out of the 1.25M-candidate scan and check the rules arithmetically on the digits, only building strings for the survivors (~3× faster).<br>

**Day 12** - JSAbacusFramework.io - 268 ms<br>
Sum every number in the JSON; part 2 ignores any object that contains "red". Solved by exploding the JSON with `variant_explode` down 7 nesting levels — the input really does nest that deep.<br>

**Day 13** - Knights of the Dinner Table - 1 ms<br>
Optimal seating happiness via a small permutation / beam search over the guests (part 2 just adds me with zero happiness).<br>

**Day 14** - Reindeer Olympics - 12 ms<br>
Reindeer fly/rest cycles: distance at each second plus the lead-points scoring. I manually pivoted the reindeer — fast, but it wouldn't survive Santa buying more of them.<br>

**Day 15** - Science for Hungry People - 83 ms<br>
Score every cookie recipe: all 176k ways to split 100 teaspoons across 4 ingredients, exploded and scored, with the 500-calorie constraint for part 2.<br>

**Day 16** - Aunt Sue - 2 ms<br>
Match the ~500 Aunt Sues against the MFCSAM readings; part 2 applies the greater-than / fewer-than ranges.<br>

**Day 17** - No Such Thing as Too Much - 1 ms<br>
Count the container combinations that hold the eggnog.<br>
*Optimized*: promoted a 1-D dynamic-programming variant (ways / min-count / min-ways) that's ~26× cheaper than enumerating all the combinations (credits to Maneatingape for the DP idea).<br>

**Day 18** - Like a GIF For Your Yard - 107 ms<br>
Conway's Game of Life on a 100×100 grid for 100 steps (part 2 pins the four corners on). Neighbour counts via array lookups, stepped in one aggregate.<br>

**Day 19** - Medicine for Rudolph - 92 ms<br>
Molecule replacements: part 1 counts the distinct one-step molecules; part 2 greedily reduces the molecule back down to `e` (~300 steps).<br>

**Day 20** - Infinite Elves and Infinite Houses - 270 ms<br>
A divisor-sum sieve: each elf delivers to its multiples, then find the first house above the target.<br>
*Optimized*: a divisor-pairing "half sieve" — walk only divisors `d ≤ √N` and credit both `d` and `N/d` to each house — halves the exploded rows (14M → 7.5M) for ~2.4× overall.<br>

**Day 21** - RPG Simulator 20XX - 1 ms<br>
Try every weapon / armor / rings loadout as a small combination join and simulate the fight; cheapest win (part 1) and priciest loss (part 2).<br>

**Day 22** - Wizard Simulator 20XX - 86 ms<br>
The mana-optimal spell fight, searched as a growing frontier in an aggregate; part 1 keeps a beam of the lowest-boss-HP states, part 2 prunes on mana spent.<br>
*Optimized*: trimming the part-1 beam from 1000 to 300 made it ~2.3× faster.<br>

**Day 23** - Opening the Turing Lock - 73 ms<br>
A tiny register-machine interpreter run for ~1900 steps inside one aggregate; the registers live in a `struct<c,i,a,b>`. Sequential by nature, so it's near its floor.<br>

**Day 24** - It Hangs in the Balance - 4 ms<br>
Balance the packages into equal-weight groups; smallest first group, then lowest quantum entanglement, via a 1-D DP over the ~28 packages.<br>

**Day 25** - Let It Snow - 0 ms<br>
Closed form: the code at (row, col) is a modular exponentiation — practically free.<br>
