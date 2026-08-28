with cte_data as
(
select regexp_extract(split_part(value, ':', 1), r'\d+$', 0)::int as rule
     , split_part(value, ' ', 3)                                  as equation
     , split_part(value, ' ', 5)::int                             as divide
     , split_part(value, ' ', 8)::int                             as remainder
     , regexp_extract(equation, r'([+|-]?\d+)x', 1)::int          as coef_x
     , regexp_extract(equation, r'([+|-]?\d+)y', 1)::int          as coef_y
     , regexp_extract(equation, r'([+|-]?\d+)z', 1)::int          as coef_z
     , regexp_extract(equation, r'([+|-]?\d+)a', 1)::int          as coef_a
     , regexp_extract(split_part(split_part(value, '|', 2), ',', 1), r'([+|-]?\d+)$', 1)::int as vx
     , split_part(split_part(value, '|', 2), ',', 2)::int         as vy
     , split_part(split_part(value, '|', 2), ',', 3)::int         as vz
     , regexp_extract(value, r',\s([+|-]?\d+)\)$', 1)::int        as va
     , case count(*) over W when 4 then 3 else 10 end             as max_x
     , case count(*) over W when 4 then 3 else 15 end             as max_y
     , case count(*) over W when 4 then 5 else 60 end             as max_z
  from read_files(format_string('/Volumes/%s/%s/codyssi2025/codyssi2025_18_input.txt', :catalog, :schema), format => 'text')
/*from values ('RULE 1: 8x+2y+3z+5a DIVIDE 9 HAS REMAINDER 4 | DEBRIS VELOCITY (0, -1, 0, 1)')
            , ('RULE 2: 4x+7y+10z+9a DIVIDE 5 HAS REMAINDER 4 | DEBRIS VELOCITY (0, 1, 0, 1)')
            , ('RULE 3: 6x+3y+7z+3a DIVIDE 4 HAS REMAINDER 1 | DEBRIS VELOCITY (-1, 0, 1, -1)')
            , ('RULE 4: 3x+11y+11z+3a DIVIDE 2 HAS REMAINDER 1 | DEBRIS VELOCITY (-1, 1, 0, -1)') as t (value) */
/*from values ('RULE 1: 8x+10y+3z+5a DIVIDE 9 HAS REMAINDER 4 | DEBRIS VELOCITY (0, -1, 0, 1)')
            , ('RULE 2: 3x+7y+10z+9a DIVIDE 9 HAS REMAINDER 4 | DEBRIS VELOCITY (0, 1, 0, 1)')
            , ('RULE 3: 10x+3y+7z+3a DIVIDE 11 HAS REMAINDER 9 | DEBRIS VELOCITY (-1, 0, 1, -1)')
            , ('RULE 4: 5x+4y+9z+3a DIVIDE 7 HAS REMAINDER 2 | DEBRIS VELOCITY (0, -1, -1, -1)')
            , ('RULE 5: 3x+11y+11z+3a DIVIDE 3 HAS REMAINDER 1 | DEBRIS VELOCITY (-1, 1, 0, -1)')
            , ('RULE 6: 4x+6y+7z+3a DIVIDE 8 HAS REMAINDER 6 | DEBRIS VELOCITY (0, -1, 0, -1)')
            , ('RULE 7: 7x+4y+3z+7a DIVIDE 11 HAS REMAINDER 5 | DEBRIS VELOCITY (0, 1, 0, -1)')
            , ('RULE 8: 3x+6y+9z+9a DIVIDE 5 HAS REMAINDER 3 | DEBRIS VELOCITY (1, 1, -1, -1)') as t (value)*/
window W as ()
)
  ,  cte_init_debris as
(
select array_agg(distinct struct(rule, px, py, pz, pa)) as di
     , map_from_entries(array_agg(distinct struct(rule, struct(vx, vy, vz, va)))) as vi
     , any_value(max_x) as max_x
     , any_value(max_y) as max_y
     , any_value(max_z) as max_z
  from cte_data
  join lateral explode(sequence(0, max_x - 1)) as d1 (px)
  join lateral explode(sequence(0, max_y - 1)) as d2 (py)
  join lateral explode(sequence(0, max_z - 1)) as d3 (pz)
  join lateral explode(sequence(-1, 1))        as d4 (pa)
 where pmod((coef_x * px + coef_y * py + coef_z * pz + coef_a * pa), divide) = remainder
)
,  cte_all_deb0 as
(
select m
     , explode(array_sort(transform( filter( transform(di, d -> named_struct( 'px', pmod(d.px + m * vi[d.rule].vx, max_x)
                                                                            , 'py', pmod(d.py + m * vi[d.rule].vy, max_y)
                                                                            , 'pz', pmod(d.pz + m * vi[d.rule].vz, max_z)
                                                                            , 'pa', pmod(d.pa + m * vi[d.rule].va + 1, 3) - 1))
                                           , f -> f.pa = 0), t -> (t.px * max_y * max_z + t.py * max_z + t.pz)::int)))
  from cte_init_debris
  join lateral explode(sequence(1,250)) as t (m)
)
  ,  cte_all_deb1 as
(
  select m, struct(col, count(*)::int as d) as c
    from cte_all_deb0
   where col > 0
group by m, col
)
  ,  cte_all_deb2 as
(
  select struct(m, map_from_entries(array_agg(c))) as c
    from cte_all_deb1
group by m
)
  ,  cte_all_debris (all_debris) as
(
select map_from_entries(array_agg(c))
  from cte_all_deb2
)
select size(di) as part1
     , transform(sequence(0, max_x * max_y * max_z - 1), c ->
    array_compact(array(
        case when c div (max_y * max_z) > 0 then c - max_y * max_z end,
        case when c div (max_y * max_z) < max_x-1 then c + max_y * max_z end,
        case when (c % (max_y * max_z)) div max_z > 0 then c - max_z end,
        case when (c % (max_y * max_z)) div max_z < max_y-1 then c + max_z end,
        case when c % max_z > 0 then c - 1 end,
        case when c % max_z < max_z-1 then c + 1 end, c
       ))) as nbrs
      , transform( sequence(0, max_x * max_y * max_z - 1)
                 , c -> c div (max_y * max_z)
                      + (c % (max_y * max_z)) div max_z
                      + c % max_z ) as manh
     , aggregate( sequence(1,250)
                , map(0, 0)
                , (mov, m) -> case 
                                when mov[max_x * max_y * max_z - 1] is null
                                then map_from_entries(transform(filter(array_distinct(flatten(
                                          transform( map_keys(mov)
                                                   , t -> filter( array( case when t div (max_y * max_z)           > 0         then t - max_y * max_z end
                                                                       , case when t div (max_y * max_z)           < max_x - 1 then t + max_y * max_z end
                                                                       , case when (t % (max_y * max_z)) div max_z > 0         then t - max_z         end
                                                                       , case when (t % (max_y * max_z)) div max_z < max_y - 1 then t + max_z         end
                                                                       , case when (t % (max_y * max_z)) % max_z   > 0         then t - 1             end
                                                                       , case when (t % (max_y * max_z)) % max_z   < max_z - 1 then t + 1             end
                                                                       , t
                                                                       )
                                                                , f -> f div (max_y * max_z) + (f % (max_y * max_z)) div max_z + (f % (max_y * max_z)) % max_z >= ceil((m - 10) / 3.5)::int
                                                                )))), f -> all_debris[m][f] is null)
                                                                             , u -> struct(u, m)))
                                else map_filter(mov, (k,v) -> k = max_x * max_y * max_z - 1)
                              end
                , mov -> mov[max_x * max_y * max_z - 1]
                ) as part2
     , aggregate( sequence(1,200)
                , map(0, struct(0 as m, 0 as h))
                , (mov, m) -> case
                                when mov[max_x * max_y * max_z - 1] is null
                                then aggregate( array_sort(flatten(
                                                  transform( map_entries(mov)
                                                       --    , t -> transform( filter(nbrs[t.key] --, f -> f div (max_y * max_z) + (f % (max_y * max_z)) div max_z + (f % (max_y * max_z)) % max_z >= ceil((m - 10) / 3.5)::int and t.value.h + coalesce(all_debris[m][f], 0) < 4)
                                                             , t -> transform( filter( array( case when t.key div (max_y * max_z)           > 0         then t.key - max_y * max_z end
                                                                                          , case when t.key div (max_y * max_z)           < max_x - 1 then t.key + max_y * max_z end
                                                                                          , case when (t.key % (max_y * max_z)) div max_z > 0         then t.key - max_z         end
                                                                                          , case when (t.key % (max_y * max_z)) div max_z < max_y - 1 then t.key + max_z         end
                                                                                          , case when (t.key % (max_y * max_z)) % max_z   > 0         then t.key - 1             end
                                                                                          , case when (t.key % (max_y * max_z)) % max_z   < max_z - 1 then t.key + 1             end
                                                                                          , t.key
                                                                                          )
                                                                                   , f -> manh[f] >= ceil(m / 2.3)::int -- f div (max_y * max_z) + (f % (max_y * max_z)) div max_z + (f % (max_y * max_z)) % max_z >= ceil(m / 2.3)::int
                                                                                      and t.value.h + coalesce(all_debris[m][f], 0) < 4)
                                                                            , u -> array(u, t.value.h + coalesce(all_debris[m][u], 0))
                                                                            ))))
                                              , map()::map<int,int>
                                              , (xxx, x) -> case
                                                              when xxx[x[0]] is null
                                                              then map_concat(xxx, map(x[0], x[1]))
                                                              else xxx
                                                            end
                                              , xxx -> transform_values(xxx, (k,h) -> struct(m, h))
                                              )
                                else map_filter(mov, (k,v) -> k = max_x * max_y * max_z - 1)
                              end
                , mov -> mov[max_x * max_y * max_z - 1].m
                ) as part3
  from cte_init_debris
  join cte_all_debris  on true
;
