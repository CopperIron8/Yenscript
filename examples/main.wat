(module
  (import "\65\6e\76" "\63\6f\6e\73\6f\6c\65\5f\70\72\69\6e\74" (func $host43 (param i32) (param i32)))
  (import "\65\6e\76" "\63\6f\6e\73\6f\6c\65\5f\77\61\72\6e\69\6e\67" (func $host44 (param i32) (param i32)))
  (import "\65\6e\76" "\63\6f\6e\73\6f\6c\65\5f\65\72\72\6f\72" (func $host45 (param i32) (param i32)))
  (memory (export "memory") 1)
  (func $nonnull (param $p i32) (result i32) local.get $p i32.eqz if unreachable end local.get $p)

  (global $heap (mut i32) (i32.const 1056))
  (global $free_head (mut i32) (i32.const 0))
  (func $alloc (export "alloc") (param $size i32) (result i32)
    (local $capacity i32) (local $node i32) (local $prev i32)
    (local $end i32) (local $pages i32)
    (if (i32.lt_s (local.get $size) (i32.const 0)) (then unreachable))
    (if (i32.gt_u (local.get $size) (i32.const 2147483600)) (then unreachable))
    (local.set $capacity (i32.and (i32.add (local.get $size) (i32.const 7)) (i32.const -8)))
    (if (i32.eqz (local.get $capacity)) (then (local.set $capacity (i32.const 8))))
    (local.set $node (global.get $free_head))
    (block $found
      (loop $search
        (br_if $found (i32.eqz (local.get $node)))
        (if (i32.ge_u (i32.load (local.get $node)) (local.get $capacity))
          (then
            (if (i32.eqz (local.get $prev))
              (then (global.set $free_head (i32.load offset=4 (local.get $node))))
              (else (i32.store offset=4 (local.get $prev) (i32.load offset=4 (local.get $node)))))
            (i32.store offset=8 (local.get $node) (local.get $size))
            (i32.store offset=12 (local.get $node) (i32.const 1))
            (return (i32.add (local.get $node) (i32.const 16)))))
        (local.set $prev (local.get $node))
        (local.set $node (i32.load offset=4 (local.get $node)))
        (br $search)))
    (local.set $node (global.get $heap))
    (local.set $end (i32.add (local.get $node) (i32.add (local.get $capacity) (i32.const 16))))
    (if (i32.lt_u (local.get $end) (local.get $node)) (then unreachable))
    (local.set $pages (i32.add (i32.shr_u (i32.sub (local.get $end) (i32.const 1)) (i32.const 16)) (i32.const 1)))
    (if (i32.gt_u (local.get $pages) (memory.size))
      (then
        (if (i32.eq (memory.grow (i32.sub (local.get $pages) (memory.size))) (i32.const -1)) (then unreachable))))
    (i32.store (local.get $node) (local.get $capacity))
    (i32.store offset=4 (local.get $node) (i32.const 0))
    (i32.store offset=8 (local.get $node) (local.get $size))
    (i32.store offset=12 (local.get $node) (i32.const 1))
    (global.set $heap (local.get $end))
    (i32.add (local.get $node) (i32.const 16))
  )
  (func (export "free") (param $ptr i32) (param $size i32) (local $node i32)
    (if (i32.lt_s (local.get $size) (i32.const 0)) (then unreachable))
    (if (i32.and (local.get $ptr) (i32.const 7)) (then unreachable))
    (if (i32.lt_u (local.get $ptr) (i32.const 1072)) (then unreachable))
    (if (i32.gt_u (local.get $ptr) (global.get $heap)) (then unreachable))
    (local.set $node (i32.sub (local.get $ptr) (i32.const 16)))
    (if (i32.ne (i32.load offset=12 (local.get $node)) (i32.const 1)) (then unreachable))
    (if (i32.ne (i32.load offset=8 (local.get $node)) (local.get $size)) (then unreachable))
    (i32.store offset=12 (local.get $node) (i32.const 0))
    (i32.store offset=4 (local.get $node) (global.get $free_head))
    (global.set $free_head (local.get $node))
  )

  (func $table_address (param $p i32) (param $index i32) (result i32)
    (if (i32.ge_u (local.get $index) (i32.load (call $nonnull (local.get $p)))) (then unreachable))
    (i32.add (i32.add (local.get $p) (i32.const 8)) (i32.mul (local.get $index) (i32.const 4))))
  (func $table_get (param $p i32) (param $index i32) (result i32)
    (i32.load (call $table_address (local.get $p) (local.get $index))))
  (func $table_set (param $p i32) (param $index i32) (param $value i32)
    (i32.store (call $table_address (local.get $p) (local.get $index)) (local.get $value)))
  (func $builtin_abs (param $x i32) (result i32)
    (if (i32.eq (local.get $x) (i32.const -2147483648)) (then unreachable))
    (if (result i32) (i32.lt_s (local.get $x) (i32.const 0))
      (then (i32.sub (i32.const 0) (local.get $x))) (else (local.get $x))))
  (func $builtin_min (param $a i32) (param $b i32) (result i32)
    (if (result i32) (i32.lt_s (local.get $a) (local.get $b)) (then (local.get $a)) (else (local.get $b))))
  (func $builtin_max (param $a i32) (param $b i32) (result i32)
    (if (result i32) (i32.gt_s (local.get $a) (local.get $b)) (then (local.get $a)) (else (local.get $b))))
  (func $builtin_clamp (param $x i32) (param $lo i32) (param $hi i32) (result i32)
    (if (i32.gt_s (local.get $lo) (local.get $hi)) (then unreachable))
    (call $builtin_min (call $builtin_max (local.get $x) (local.get $lo)) (local.get $hi)))
  (func $builtin_pow (param $x i32) (param $n i32) (result i32) (local $result i32)
    (if (i32.lt_s (local.get $n) (i32.const 0)) (then unreachable))
    (local.set $result (i32.const 1))
    (block $done (loop $repeat
      (br_if $done (i32.eqz (local.get $n)))
      (if (i32.and (local.get $n) (i32.const 1))
        (then (local.set $result (i32.mul (local.get $result) (local.get $x)))))
      (local.set $x (i32.mul (local.get $x) (local.get $x)))
      (local.set $n (i32.shr_u (local.get $n) (i32.const 1)))
      (br $repeat)))
    (local.get $result))
  (func $builtin_byte_length (param $s i32) (result i32)
    (i32.load offset=4 (call $nonnull (local.get $s))))
  (func $builtin_string_equal (param $a i32) (param $b i32) (result i32)
    (local $length i32) (local $index i32)
    (local.set $length (i32.load offset=4 (call $nonnull (local.get $a))))
    (if (i32.ne (local.get $length) (i32.load offset=4 (call $nonnull (local.get $b))))
      (then (return (i32.const 0))))
    (block $done (loop $next
      (br_if $done (i32.ge_u (local.get $index) (local.get $length)))
      (if (i32.ne
            (i32.load8_u (i32.add (i32.load (local.get $a)) (local.get $index)))
            (i32.load8_u (i32.add (i32.load (local.get $b)) (local.get $index))))
        (then (return (i32.const 0))))
      (local.set $index (i32.add (local.get $index) (i32.const 1)))
      (br $next)))
    (i32.const 1))
  (func $builtin_concat (param $a i32) (param $b i32) (result i32)
    (local $al i32) (local $bl i32) (local $n i32) (local $s i32)
    (local.set $al (call $builtin_byte_length (local.get $a)))
    (local.set $bl (call $builtin_byte_length (local.get $b)))
    (local.set $n (i32.add (local.get $al) (local.get $bl)))
    (if (i32.lt_u (local.get $n) (local.get $al)) (then unreachable))
    (if (i32.gt_u (local.get $n) (i32.const 2147483500)) (then unreachable))
    (local.set $s (call $alloc (i32.add (local.get $n) (i32.const 8))))
    (i32.store (local.get $s) (i32.add (local.get $s) (i32.const 8)))
    (i32.store offset=4 (local.get $s) (local.get $n))
    (memory.copy (i32.load (local.get $s)) (i32.load (local.get $a)) (local.get $al))
    (memory.copy (i32.add (i32.load (local.get $s)) (local.get $al)) (i32.load (local.get $b)) (local.get $bl))
    (local.get $s))
  (func $builtin_int_to_string (param $value i32) (result i32)
    (local $s i32) (local $end i32) (local $cursor i32) (local $magnitude i32)
    (local.set $s (call $alloc (i32.const 20)))
    (local.set $end (i32.add (local.get $s) (i32.const 20)))
    (local.set $cursor (local.get $end))
    (local.set $magnitude (if (result i32) (i32.lt_s (local.get $value) (i32.const 0))
      (then (i32.sub (i32.const 0) (local.get $value))) (else (local.get $value))))
    (loop $digits
      (local.set $cursor (i32.sub (local.get $cursor) (i32.const 1)))
      (i32.store8 (local.get $cursor) (i32.add (i32.rem_u (local.get $magnitude) (i32.const 10)) (i32.const 48)))
      (local.set $magnitude (i32.div_u (local.get $magnitude) (i32.const 10)))
      (br_if $digits (local.get $magnitude)))
    (if (i32.lt_s (local.get $value) (i32.const 0)) (then
      (local.set $cursor (i32.sub (local.get $cursor) (i32.const 1)))
      (i32.store8 (local.get $cursor) (i32.const 45))))
    (i32.store (local.get $s) (local.get $cursor))
    (i32.store offset=4 (local.get $s) (i32.sub (local.get $end) (local.get $cursor)))
    (local.get $s))
  (func $builtin_bool_to_string (param $value i32) (result i32) (local $s i32)
    (local.set $s (call $alloc (i32.const 13)))
    (i32.store (local.get $s) (i32.add (local.get $s) (i32.const 8)))
    (if (local.get $value) (then
      (i32.store offset=8 (local.get $s) (i32.const 1702195828))
      (i32.store offset=4 (local.get $s) (i32.const 4)))
    (else
      (i32.store offset=8 (local.get $s) (i32.const 1936482662))
      (i32.store8 offset=12 (local.get $s) (i32.const 101))
      (i32.store offset=4 (local.get $s) (i32.const 5))))
    (local.get $s))
  (func $builtin_int_to_float (param $value i32) (result f32)
    (f32.convert_i32_s (local.get $value)))
  (func $builtin_float_to_int (param $value f32) (result i32)
    (i32.trunc_f32_s (local.get $value)))
  (func $builtin_sqrt (param $value f32) (result f32)
    (f32.sqrt (local.get $value)))
  (func $builtin_floor (param $value f32) (result f32)
    (f32.floor (local.get $value)))
  (func $builtin_ceil (param $value f32) (result f32)
    (f32.ceil (local.get $value)))
  (func $builtin_trunc (param $value f32) (result f32)
    (f32.trunc (local.get $value)))
  (func $builtin_round (param $value f32) (result f32)
    (f32.nearest (local.get $value)))
  (func $builtin_fabs (param $value f32) (result f32)
    (f32.abs (local.get $value)))
  (func $builtin_fmin (param $a f32) (param $b f32) (result f32)
    (f32.min (local.get $a) (local.get $b)))
  (func $builtin_fmax (param $a f32) (param $b f32) (result f32)
    (f32.max (local.get $a) (local.get $b)))
  (func $builtin_fclamp (param $value f32) (param $low f32) (param $high f32) (result f32)
    (if (f32.gt (local.get $low) (local.get $high)) (then unreachable))
    (f32.min (f32.max (local.get $value) (local.get $low)) (local.get $high)))
  (func $builtin_copysign (param $magnitude f32) (param $sign f32) (result f32)
    (f32.copysign (local.get $magnitude) (local.get $sign)))
  (func $builtin_pi (result f32)
    (f32.const 3.1415927))
  (func $builtin_e (result f32)
    (f32.const 2.7182817))

  ;; ---- json runtime ----
  ;; Node (16 bytes): +0 tag (0 null,1 bool,2 number,3 string,4 array,5 object),
  ;; +4 payload (bool, string/number descriptor, slot buffer), +8 count, +12 capacity.
  ;; Array slot (8 bytes): value, 0. Object slot: key descriptor, value.
  (func $json_node (param $tag i32) (param $payload i32) (result i32)
    (local $node i32)
    (local.set $node (call $alloc (i32.const 16)))
    (i32.store (local.get $node) (local.get $tag))
    (i32.store offset=4 (local.get $node) (local.get $payload))
    (i32.store offset=8 (local.get $node) (i32.const 0))
    (i32.store offset=12 (local.get $node) (i32.const 0))
    (local.get $node))

  (func $json_string_from_bytes (param $source i32) (param $length i32) (result i32)
    (local $desc i32) (local $payload i32)
    (local.set $desc (call $alloc (i32.add (local.get $length) (i32.const 8))))
    (local.set $payload (i32.add (local.get $desc) (i32.const 8)))
    (i32.store (local.get $desc) (local.get $payload))
    (i32.store offset=4 (local.get $desc) (local.get $length))
    (if (i32.gt_u (local.get $length) (i32.const 0))
      (then (memory.copy (local.get $payload) (local.get $source) (local.get $length))))
    (local.get $desc))

  (func $json_empty_string (result i32)
    (call $json_string_from_bytes (i32.const 0) (i32.const 0)))

  (func $json_fail (param $st i32) (result i32)
    (i32.store offset=12 (local.get $st) (i32.const 1))
    (i32.const 0))

  (func $json_skip_ws (param $st i32)
    (local $p i32) (local $end i32) (local $c i32)
    (local.set $end (i32.load offset=4 (local.get $st)))
    (local.set $p (i32.load offset=8 (local.get $st)))
    (block $done
      (loop $next
        (br_if $done (i32.ge_u (local.get $p) (local.get $end)))
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.or (i32.eq (local.get $c) (i32.const 32))
              (i32.or (i32.eq (local.get $c) (i32.const 9))
                (i32.or (i32.eq (local.get $c) (i32.const 10)) (i32.eq (local.get $c) (i32.const 13)))))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (br $next))
          (else (br $done)))))
    (i32.store offset=8 (local.get $st) (local.get $p)))

  (func $json_hex_digit (param $byte i32) (result i32)
    (if (i32.and (i32.ge_u (local.get $byte) (i32.const 48)) (i32.le_u (local.get $byte) (i32.const 57)))
      (then (return (i32.sub (local.get $byte) (i32.const 48)))))
    (if (i32.and (i32.ge_u (local.get $byte) (i32.const 65)) (i32.le_u (local.get $byte) (i32.const 70)))
      (then (return (i32.add (i32.sub (local.get $byte) (i32.const 65)) (i32.const 10)))))
    (if (i32.and (i32.ge_u (local.get $byte) (i32.const 97)) (i32.le_u (local.get $byte) (i32.const 102)))
      (then (return (i32.add (i32.sub (local.get $byte) (i32.const 97)) (i32.const 10)))))
    (i32.const -1))

  (func $json_hex4 (param $p i32) (param $end i32) (result i32 i32)
    (local $cp i32) (local $i i32) (local $d i32)
    (block $done
      (loop $next
        (br_if $done (i32.ge_u (local.get $i) (i32.const 4)))
        (if (i32.ge_u (local.get $p) (local.get $end))
          (then
            (i32.const -1)
            (local.get $p)
            (return)))
        (local.set $d (call $json_hex_digit (i32.load8_u (local.get $p))))
        (if (i32.lt_s (local.get $d) (i32.const 0))
          (then
            (i32.const -1)
            (local.get $p)
            (return)))
        (local.set $cp (i32.or (i32.shl (local.get $cp) (i32.const 4)) (local.get $d)))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $next)))
    (local.get $cp)
    (local.get $p))

  (func $json_simple_escape (param $escape i32) (result i32)
    (if (i32.eq (local.get $escape) (i32.const 34)) (then (return (i32.const 34))))
    (if (i32.eq (local.get $escape) (i32.const 92)) (then (return (i32.const 92))))
    (if (i32.eq (local.get $escape) (i32.const 47)) (then (return (i32.const 47))))
    (if (i32.eq (local.get $escape) (i32.const 98)) (then (return (i32.const 8))))
    (if (i32.eq (local.get $escape) (i32.const 102)) (then (return (i32.const 12))))
    (if (i32.eq (local.get $escape) (i32.const 110)) (then (return (i32.const 10))))
    (if (i32.eq (local.get $escape) (i32.const 114)) (then (return (i32.const 13))))
    (if (i32.eq (local.get $escape) (i32.const 116)) (then (return (i32.const 9))))
    (i32.const -1))

  (func $json_append_utf8 (param $out i32) (param $length i32) (param $cp i32) (result i32)
    (if (i32.lt_u (local.get $cp) (i32.const 128))
      (then
        (i32.store8 (i32.add (local.get $out) (local.get $length)) (local.get $cp))
        (return (i32.add (local.get $length) (i32.const 1)))))
    (if (i32.lt_u (local.get $cp) (i32.const 2048))
      (then
        (i32.store8 (i32.add (local.get $out) (local.get $length))
          (i32.or (i32.const 192) (i32.shr_u (local.get $cp) (i32.const 6))))
        (i32.store8 (i32.add (i32.add (local.get $out) (local.get $length)) (i32.const 1))
          (i32.or (i32.const 128) (i32.and (local.get $cp) (i32.const 63))))
        (return (i32.add (local.get $length) (i32.const 2)))))
    (if (i32.lt_u (local.get $cp) (i32.const 65536))
      (then
        (i32.store8 (i32.add (local.get $out) (local.get $length))
          (i32.or (i32.const 224) (i32.shr_u (local.get $cp) (i32.const 12))))
        (i32.store8 (i32.add (i32.add (local.get $out) (local.get $length)) (i32.const 1))
          (i32.or (i32.const 128) (i32.and (i32.shr_u (local.get $cp) (i32.const 6)) (i32.const 63))))
        (i32.store8 (i32.add (i32.add (local.get $out) (local.get $length)) (i32.const 2))
          (i32.or (i32.const 128) (i32.and (local.get $cp) (i32.const 63))))
        (return (i32.add (local.get $length) (i32.const 3)))))
    (i32.store8 (i32.add (local.get $out) (local.get $length))
      (i32.or (i32.const 240) (i32.shr_u (local.get $cp) (i32.const 18))))
    (i32.store8 (i32.add (i32.add (local.get $out) (local.get $length)) (i32.const 1))
      (i32.or (i32.const 128) (i32.and (i32.shr_u (local.get $cp) (i32.const 12)) (i32.const 63))))
    (i32.store8 (i32.add (i32.add (local.get $out) (local.get $length)) (i32.const 2))
      (i32.or (i32.const 128) (i32.and (i32.shr_u (local.get $cp) (i32.const 6)) (i32.const 63))))
    (i32.store8 (i32.add (i32.add (local.get $out) (local.get $length)) (i32.const 3))
      (i32.or (i32.const 128) (i32.and (local.get $cp) (i32.const 63))))
    (i32.add (local.get $length) (i32.const 4)))

  (func $json_parse_string (param $st i32) (result i32)
    (local $p i32) (local $end i32) (local $out i32) (local $length i32)
    (local $byte i32) (local $escape i32) (local $cp i32) (local $low i32)
    (local.set $p (i32.load offset=8 (local.get $st)))
    (local.set $end (i32.load offset=4 (local.get $st)))
    (if (i32.ge_u (local.get $p) (local.get $end))
      (then (return (call $json_fail (local.get $st)))))
    (if (i32.ne (i32.load8_u (local.get $p)) (i32.const 34))
      (then (return (call $json_fail (local.get $st)))))
    (local.set $p (i32.add (local.get $p) (i32.const 1)))
    (local.set $out (call $alloc (i32.sub (local.get $end) (local.get $p))))
    (local.set $length (i32.const 0))
    (block $done
      (loop $next
        (if (i32.ge_u (local.get $p) (local.get $end))
          (then (return (call $json_fail (local.get $st)))))
        (local.set $byte (i32.load8_u (local.get $p)))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (if (i32.eq (local.get $byte) (i32.const 34))
          (then (br $done)))
        (if (i32.eq (local.get $byte) (i32.const 92))
          (then
            (if (i32.ge_u (local.get $p) (local.get $end))
              (then (return (call $json_fail (local.get $st)))))
            (local.set $escape (i32.load8_u (local.get $p)))
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (if (i32.eq (local.get $escape) (i32.const 117))
              (then
                (local.get $p)
                (local.get $end)
                (call $json_hex4)
                (local.set $p)
                (local.set $cp)
                (if (i32.lt_s (local.get $cp) (i32.const 0))
                  (then (return (call $json_fail (local.get $st)))))
                (if (i32.and (i32.ge_u (local.get $cp) (i32.const 55296))
                      (i32.le_u (local.get $cp) (i32.const 56319)))
                  (then
                    (if (i32.ge_u (i32.add (local.get $p) (i32.const 2)) (local.get $end))
                      (then (return (call $json_fail (local.get $st)))))
                    (if (i32.ne (i32.load8_u (local.get $p)) (i32.const 92))
                      (then (return (call $json_fail (local.get $st)))))
                    (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 1))) (i32.const 117))
                      (then (return (call $json_fail (local.get $st)))))
                    (local.set $p (i32.add (local.get $p) (i32.const 2)))
                    (local.get $p)
                    (local.get $end)
                    (call $json_hex4)
                    (local.set $p)
                    (local.set $low)
                    (if (i32.lt_s (local.get $low) (i32.const 0))
                      (then (return (call $json_fail (local.get $st)))))
                    (if (i32.or (i32.lt_u (local.get $low) (i32.const 56320))
                          (i32.gt_u (local.get $low) (i32.const 57343)))
                      (then (return (call $json_fail (local.get $st)))))
                    (local.set $cp
                      (i32.add (i32.const 65536)
                        (i32.add (i32.shl (i32.sub (local.get $cp) (i32.const 55296)) (i32.const 10))
                          (i32.sub (local.get $low) (i32.const 56320)))))))
                (if (i32.and (i32.ge_u (local.get $cp) (i32.const 56320))
                      (i32.le_u (local.get $cp) (i32.const 57343)))
                  (then (return (call $json_fail (local.get $st)))))
                (local.set $length (call $json_append_utf8 (local.get $out) (local.get $length) (local.get $cp))))
              (else
                (local.set $byte (call $json_simple_escape (local.get $escape)))
                (if (i32.lt_s (local.get $byte) (i32.const 0))
                  (then (return (call $json_fail (local.get $st)))))
                (i32.store8 (i32.add (local.get $out) (local.get $length)) (local.get $byte))
                (local.set $length (i32.add (local.get $length) (i32.const 1)))))
              (br $next)))
        (if (i32.lt_u (local.get $byte) (i32.const 32))
          (then (return (call $json_fail (local.get $st)))))
        (i32.store8 (i32.add (local.get $out) (local.get $length)) (local.get $byte))
        (local.set $length (i32.add (local.get $length) (i32.const 1)))
        (br $next)))
    (i32.store offset=8 (local.get $st) (local.get $p))
    (call $json_string_from_bytes (local.get $out) (local.get $length)))

  (func $json_parse_number (param $st i32) (result i32)
    (local $p i32) (local $end i32) (local $start i32) (local $c i32) (local $digits i32)
    (local.set $p (i32.load offset=8 (local.get $st)))
    (local.set $end (i32.load offset=4 (local.get $st)))
    (local.set $start (local.get $p))
    (if (i32.lt_u (local.get $p) (local.get $end))
      (then
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.eq (local.get $c) (i32.const 45))
          (then (local.set $p (i32.add (local.get $p) (i32.const 1)))))))
    (if (i32.ge_u (local.get $p) (local.get $end))
      (then (return (call $json_fail (local.get $st)))))
    (local.set $c (i32.load8_u (local.get $p)))
    (if (i32.eq (local.get $c) (i32.const 48))
      (then
        (local.set $p (i32.add (local.get $p) (i32.const 1))))
      (else
        (if (i32.and (i32.ge_u (local.get $c) (i32.const 49)) (i32.le_u (local.get $c) (i32.const 57)))
          (then
            (block $done1
              (loop $next1
                (br_if $done1 (i32.ge_u (local.get $p) (local.get $end)))
                (local.set $c (i32.load8_u (local.get $p)))
                (br_if $done1 (i32.or (i32.lt_u (local.get $c) (i32.const 48)) (i32.gt_u (local.get $c) (i32.const 57))))
                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                (br $next1))))
          (else (return (call $json_fail (local.get $st)))))))
    (if (i32.lt_u (local.get $p) (local.get $end))
      (then
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.eq (local.get $c) (i32.const 46))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (local.set $digits (i32.const 0))
            (block $done2
              (loop $next2
                (br_if $done2 (i32.ge_u (local.get $p) (local.get $end)))
                (local.set $c (i32.load8_u (local.get $p)))
                (br_if $done2 (i32.or (i32.lt_u (local.get $c) (i32.const 48)) (i32.gt_u (local.get $c) (i32.const 57))))
                (local.set $digits (i32.add (local.get $digits) (i32.const 1)))
                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                (br $next2)))
            (if (i32.eqz (local.get $digits))
              (then (return (call $json_fail (local.get $st)))))))))
    (if (i32.lt_u (local.get $p) (local.get $end))
      (then
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.or (i32.eq (local.get $c) (i32.const 101)) (i32.eq (local.get $c) (i32.const 69)))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (if (i32.lt_u (local.get $p) (local.get $end))
              (then
                (local.set $c (i32.load8_u (local.get $p)))
                (if (i32.or (i32.eq (local.get $c) (i32.const 43)) (i32.eq (local.get $c) (i32.const 45)))
                  (then (local.set $p (i32.add (local.get $p) (i32.const 1)))))))
            (local.set $digits (i32.const 0))
            (block $done3
              (loop $next3
                (br_if $done3 (i32.ge_u (local.get $p) (local.get $end)))
                (local.set $c (i32.load8_u (local.get $p)))
                (br_if $done3 (i32.or (i32.lt_u (local.get $c) (i32.const 48)) (i32.gt_u (local.get $c) (i32.const 57))))
                (local.set $digits (i32.add (local.get $digits) (i32.const 1)))
                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                (br $next3)))
            (if (i32.eqz (local.get $digits))
              (then (return (call $json_fail (local.get $st)))))))))
    (i32.store offset=8 (local.get $st) (local.get $p))
    (call $json_string_from_bytes (local.get $start) (i32.sub (local.get $p) (local.get $start))))

  (func $json_parse_value (param $st i32) (param $depth i32) (result i32)
    (local $p i32) (local $end i32) (local $c i32) (local $r i32)
    (if (i32.gt_u (local.get $depth) (i32.const 128))
      (then (return (call $json_fail (local.get $st)))))
    (call $json_skip_ws (local.get $st))
    (local.set $p (i32.load offset=8 (local.get $st)))
    (local.set $end (i32.load offset=4 (local.get $st)))
    (if (i32.ge_u (local.get $p) (local.get $end))
      (then (return (call $json_fail (local.get $st)))))
    (local.set $c (i32.load8_u (local.get $p)))
    (if (i32.eq (local.get $c) (i32.const 123))
      (then
        (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 1)))
        (return (call $json_parse_object (local.get $st) (i32.add (local.get $depth) (i32.const 1))))))
    (if (i32.eq (local.get $c) (i32.const 91))
      (then
        (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 1)))
        (return (call $json_parse_array (local.get $st) (i32.add (local.get $depth) (i32.const 1))))))
    (if (i32.eq (local.get $c) (i32.const 34))
      (then
        (local.set $r (call $json_parse_string (local.get $st)))
        (if (i32.eqz (local.get $r)) (then (return (i32.const 0))))
        (return (call $json_node (i32.const 3) (local.get $r)))))
    (if (i32.eq (local.get $c) (i32.const 116))
      (then
        (if (i32.gt_u (i32.add (local.get $p) (i32.const 4)) (local.get $end))
          (then (return (call $json_fail (local.get $st)))))
        (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 1))) (i32.const 114))
          (then (return (call $json_fail (local.get $st)))))
        (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 2))) (i32.const 117))
          (then (return (call $json_fail (local.get $st)))))
        (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 3))) (i32.const 101))
          (then (return (call $json_fail (local.get $st)))))
        (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 4)))
        (return (call $json_node (i32.const 1) (i32.const 1)))))
    (if (i32.eq (local.get $c) (i32.const 102))
      (then
        (if (i32.gt_u (i32.add (local.get $p) (i32.const 5)) (local.get $end))
          (then (return (call $json_fail (local.get $st)))))
        (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 1))) (i32.const 97))
          (then (return (call $json_fail (local.get $st)))))
        (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 2))) (i32.const 108))
          (then (return (call $json_fail (local.get $st)))))
        (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 3))) (i32.const 115))
          (then (return (call $json_fail (local.get $st)))))
        (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 4))) (i32.const 101))
          (then (return (call $json_fail (local.get $st)))))
        (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 5)))
        (return (call $json_node (i32.const 1) (i32.const 0)))))
    (if (i32.eq (local.get $c) (i32.const 110))
      (then
        (if (i32.gt_u (i32.add (local.get $p) (i32.const 4)) (local.get $end))
          (then (return (call $json_fail (local.get $st)))))
        (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 1))) (i32.const 117))
          (then (return (call $json_fail (local.get $st)))))
        (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 2))) (i32.const 108))
          (then (return (call $json_fail (local.get $st)))))
        (if (i32.ne (i32.load8_u (i32.add (local.get $p) (i32.const 3))) (i32.const 108))
          (then (return (call $json_fail (local.get $st)))))
        (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 4)))
        (return (call $json_node (i32.const 0) (i32.const 0)))))
    (if (i32.or (i32.eq (local.get $c) (i32.const 45))
          (i32.and (i32.ge_u (local.get $c) (i32.const 48)) (i32.le_u (local.get $c) (i32.const 57))))
      (then
        (local.set $r (call $json_parse_number (local.get $st)))
        (if (i32.eqz (local.get $r)) (then (return (i32.const 0))))
        (return (call $json_node (i32.const 2) (local.get $r)))))
    (call $json_fail (local.get $st)))

  (func $json_array_put (param $array i32) (param $value i32)
    (local $count i32) (local $capacity i32) (local $data i32) (local $newData i32) (local $newCapacity i32)
    (local.set $count (i32.load offset=8 (local.get $array)))
    (local.set $capacity (i32.load offset=12 (local.get $array)))
    (if (i32.ge_u (local.get $count) (local.get $capacity))
      (then
        (local.set $newCapacity (i32.mul (local.get $capacity) (i32.const 2)))
        (if (i32.lt_u (local.get $newCapacity) (i32.const 4))
          (then (local.set $newCapacity (i32.const 4))))
        (local.set $newData (call $alloc (i32.mul (local.get $newCapacity) (i32.const 8))))
        (if (i32.gt_u (local.get $count) (i32.const 0))
          (then
            (memory.copy (local.get $newData) (i32.load offset=4 (local.get $array)) (i32.mul (local.get $count) (i32.const 8)))))
        (i32.store offset=4 (local.get $array) (local.get $newData))
        (i32.store offset=12 (local.get $array) (local.get $newCapacity))))
    (local.set $data (i32.load offset=4 (local.get $array)))
    (i32.store (i32.add (local.get $data) (i32.mul (local.get $count) (i32.const 8))) (local.get $value))
    (i32.store offset=4 (i32.add (local.get $data) (i32.mul (local.get $count) (i32.const 8))) (i32.const 0))
    (i32.store offset=8 (local.get $array) (i32.add (local.get $count) (i32.const 1))))

  (func $json_object_put (param $object i32) (param $key i32) (param $value i32)
    (local $count i32) (local $capacity i32) (local $data i32) (local $newData i32) (local $newCapacity i32)
    (local $i i32) (local $slot i32)
    (local.set $count (i32.load offset=8 (local.get $object)))
    (local.set $data (i32.load offset=4 (local.get $object)))
    (block $found
      (loop $search
        (br_if $found (i32.ge_u (local.get $i) (local.get $count)))
        (local.set $slot (i32.add (local.get $data) (i32.mul (local.get $i) (i32.const 8))))
        (if (call $builtin_string_equal (i32.load (local.get $slot)) (local.get $key))
          (then
            (i32.store offset=4 (local.get $slot) (local.get $value))
            (return)))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $search)))
    (local.set $capacity (i32.load offset=12 (local.get $object)))
    (if (i32.ge_u (local.get $count) (local.get $capacity))
      (then
        (local.set $newCapacity (i32.mul (local.get $capacity) (i32.const 2)))
        (if (i32.lt_u (local.get $newCapacity) (i32.const 4))
          (then (local.set $newCapacity (i32.const 4))))
        (local.set $newData (call $alloc (i32.mul (local.get $newCapacity) (i32.const 8))))
        (if (i32.gt_u (local.get $count) (i32.const 0))
          (then
            (memory.copy (local.get $newData) (local.get $data) (i32.mul (local.get $count) (i32.const 8)))))
        (i32.store offset=4 (local.get $object) (local.get $newData))
        (i32.store offset=12 (local.get $object) (local.get $newCapacity))
        (local.set $data (local.get $newData))))
    (local.set $slot (i32.add (local.get $data) (i32.mul (local.get $count) (i32.const 8))))
    (i32.store (local.get $slot) (local.get $key))
    (i32.store offset=4 (local.get $slot) (local.get $value))
    (i32.store offset=8 (local.get $object) (i32.add (local.get $count) (i32.const 1))))

  (func $json_parse_array (param $st i32) (param $depth i32) (result i32)
    (local $p i32) (local $end i32) (local $c i32) (local $node i32) (local $value i32)
    (local.set $node (call $json_node (i32.const 4) (i32.const 0)))
    (call $json_skip_ws (local.get $st))
    (local.set $p (i32.load offset=8 (local.get $st)))
    (local.set $end (i32.load offset=4 (local.get $st)))
    (if (i32.ge_u (local.get $p) (local.get $end))
      (then (return (call $json_fail (local.get $st)))))
    (local.set $c (i32.load8_u (local.get $p)))
    (if (i32.eq (local.get $c) (i32.const 93))
      (then
        (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 1)))
        (return (local.get $node))))
    (block $done
      (loop $next
        (local.set $value (call $json_parse_value (local.get $st) (local.get $depth)))
        (if (i32.eqz (local.get $value)) (then (return (i32.const 0))))
        (call $json_array_put (local.get $node) (local.get $value))
        (call $json_skip_ws (local.get $st))
        (local.set $p (i32.load offset=8 (local.get $st)))
        (local.set $end (i32.load offset=4 (local.get $st)))
        (if (i32.ge_u (local.get $p) (local.get $end))
          (then (return (call $json_fail (local.get $st)))))
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.eq (local.get $c) (i32.const 44))
          (then
            (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 1)))
            (br $next)))
        (if (i32.eq (local.get $c) (i32.const 93))
          (then
            (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 1)))
            (br $done)))
        (return (call $json_fail (local.get $st)))))
    (local.get $node))

  (func $json_parse_object (param $st i32) (param $depth i32) (result i32)
    (local $p i32) (local $end i32) (local $c i32) (local $node i32) (local $key i32) (local $value i32)
    (local.set $node (call $json_node (i32.const 5) (i32.const 0)))
    (call $json_skip_ws (local.get $st))
    (local.set $p (i32.load offset=8 (local.get $st)))
    (local.set $end (i32.load offset=4 (local.get $st)))
    (if (i32.ge_u (local.get $p) (local.get $end))
      (then (return (call $json_fail (local.get $st)))))
    (local.set $c (i32.load8_u (local.get $p)))
    (if (i32.eq (local.get $c) (i32.const 125))
      (then
        (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 1)))
        (return (local.get $node))))
    (block $done
      (loop $next
        (call $json_skip_ws (local.get $st))
        (local.set $p (i32.load offset=8 (local.get $st)))
        (local.set $end (i32.load offset=4 (local.get $st)))
        (if (i32.ge_u (local.get $p) (local.get $end))
          (then (return (call $json_fail (local.get $st)))))
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.ne (local.get $c) (i32.const 34))
          (then (return (call $json_fail (local.get $st)))))
        (local.set $key (call $json_parse_string (local.get $st)))
        (if (i32.eqz (local.get $key)) (then (return (i32.const 0))))
        (call $json_skip_ws (local.get $st))
        (local.set $p (i32.load offset=8 (local.get $st)))
        (local.set $end (i32.load offset=4 (local.get $st)))
        (if (i32.ge_u (local.get $p) (local.get $end))
          (then (return (call $json_fail (local.get $st)))))
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.ne (local.get $c) (i32.const 58))
          (then (return (call $json_fail (local.get $st)))))
        (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 1)))
        (local.set $value (call $json_parse_value (local.get $st) (local.get $depth)))
        (if (i32.eqz (local.get $value)) (then (return (i32.const 0))))
        (call $json_object_put (local.get $node) (local.get $key) (local.get $value))
        (call $json_skip_ws (local.get $st))
        (local.set $p (i32.load offset=8 (local.get $st)))
        (local.set $end (i32.load offset=4 (local.get $st)))
        (if (i32.ge_u (local.get $p) (local.get $end))
          (then (return (call $json_fail (local.get $st)))))
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.eq (local.get $c) (i32.const 44))
          (then
            (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 1)))
            (br $next)))
        (if (i32.eq (local.get $c) (i32.const 125))
          (then
            (i32.store offset=8 (local.get $st) (i32.add (local.get $p) (i32.const 1)))
            (br $done)))
        (return (call $json_fail (local.get $st)))))
    (local.get $node))

  (func $builtin_json_parse (param $text i32) (result i32)
    (local $desc i32) (local $payload i32) (local $len i32) (local $st i32) (local $result i32)
    (local.set $desc (call $nonnull (local.get $text)))
    (local.set $payload (i32.load (local.get $desc)))
    (local.set $len (i32.load offset=4 (local.get $desc)))
    (local.set $st (call $alloc (i32.const 16)))
    (i32.store (local.get $st) (local.get $payload))
    (i32.store offset=4 (local.get $st) (i32.add (local.get $payload) (local.get $len)))
    (i32.store offset=8 (local.get $st) (local.get $payload))
    (i32.store offset=12 (local.get $st) (i32.const 0))
    (local.set $result (call $json_parse_value (local.get $st) (i32.const 0)))
    (if (i32.eqz (local.get $result)) (then (return (i32.const 0))))
    (call $json_skip_ws (local.get $st))
    (if (i32.ne (i32.load offset=8 (local.get $st)) (i32.add (local.get $payload) (local.get $len)))
      (then (return (i32.const 0))))
    (local.get $result))

  ;; ---- string builder and stringify ----
  (func $json_sb_new (result i32)
    (local $sb i32)
    (local.set $sb (call $alloc (i32.const 12)))
    (i32.store (local.get $sb) (i32.const 0))
    (i32.store offset=4 (local.get $sb) (i32.const 0))
    (i32.store offset=8 (local.get $sb) (i32.const 0))
    (local.get $sb))

  (func $json_sb_reserve (param $sb i32) (param $extra i32)
    (local $length i32) (local $needed i32) (local $capacity i32) (local $newCapacity i32)
    (local $data i32) (local $newData i32)
    (local.set $length (i32.load offset=4 (local.get $sb)))
    (local.set $needed (i32.add (local.get $length) (local.get $extra)))
    (local.set $capacity (i32.load offset=8 (local.get $sb)))
    (if (i32.le_u (local.get $needed) (local.get $capacity)) (then (return)))
    (local.set $newCapacity (i32.mul (local.get $needed) (i32.const 2)))
    (if (i32.lt_u (local.get $newCapacity) (i32.const 16)) (then (local.set $newCapacity (i32.const 16))))
    (local.set $newData (call $alloc (local.get $newCapacity)))
    (local.set $data (i32.load (local.get $sb)))
    (if (i32.gt_u (local.get $length) (i32.const 0))
      (then (memory.copy (local.get $newData) (local.get $data) (local.get $length))))
    (i32.store (local.get $sb) (local.get $newData))
    (i32.store offset=8 (local.get $sb) (local.get $newCapacity)))

  (func $json_sb_append_byte (param $sb i32) (param $byte i32)
    (local $length i32)
    (call $json_sb_reserve (local.get $sb) (i32.const 1))
    (local.set $length (i32.load offset=4 (local.get $sb)))
    (i32.store8 (i32.add (i32.load (local.get $sb)) (local.get $length)) (local.get $byte))
    (i32.store offset=4 (local.get $sb) (i32.add (local.get $length) (i32.const 1))))

  (func $json_sb_append_bytes (param $sb i32) (param $source i32) (param $length i32)
    (if (i32.eqz (local.get $length)) (then (return)))
    (call $json_sb_reserve (local.get $sb) (local.get $length))
    (memory.copy
      (i32.add (i32.load (local.get $sb)) (i32.load offset=4 (local.get $sb)))
      (local.get $source)
      (local.get $length))
    (i32.store offset=4 (local.get $sb) (i32.add (i32.load offset=4 (local.get $sb)) (local.get $length))))

  (func $json_sb_append_string (param $sb i32) (param $string i32)
    (if (i32.eqz (local.get $string)) (then (return)))
    (call $json_sb_append_bytes (local.get $sb) (i32.load (local.get $string)) (i32.load offset=4 (local.get $string))))

  (func $json_sb_result (param $sb i32) (result i32)
    (call $json_string_from_bytes (i32.load (local.get $sb)) (i32.load offset=4 (local.get $sb))))

  (func $json_hex_char (param $n i32) (result i32)
    (if (result i32) (i32.lt_u (local.get $n) (i32.const 10))
      (then (i32.add (local.get $n) (i32.const 48)))
      (else (i32.add (local.get $n) (i32.const 87)))))

  (func $json_sb_literal (param $sb i32) (param $which i32)
    (if (i32.eqz (local.get $which))
      (then
        (call $json_sb_append_byte (local.get $sb) (i32.const 110))
        (call $json_sb_append_byte (local.get $sb) (i32.const 117))
        (call $json_sb_append_byte (local.get $sb) (i32.const 108))
        (call $json_sb_append_byte (local.get $sb) (i32.const 108))
        (return)))
    (if (i32.eq (local.get $which) (i32.const 1))
      (then
        (call $json_sb_append_byte (local.get $sb) (i32.const 116))
        (call $json_sb_append_byte (local.get $sb) (i32.const 114))
        (call $json_sb_append_byte (local.get $sb) (i32.const 117))
        (call $json_sb_append_byte (local.get $sb) (i32.const 101))
        (return)))
    (call $json_sb_append_byte (local.get $sb) (i32.const 102))
    (call $json_sb_append_byte (local.get $sb) (i32.const 97))
    (call $json_sb_append_byte (local.get $sb) (i32.const 108))
    (call $json_sb_append_byte (local.get $sb) (i32.const 115))
    (call $json_sb_append_byte (local.get $sb) (i32.const 101)))

  (func $json_sb_string (param $sb i32) (param $string i32)
    (local $p i32) (local $end i32) (local $c i32)
    (call $json_sb_append_byte (local.get $sb) (i32.const 34))
    (if (i32.eqz (local.get $string))
      (then
        (call $json_sb_append_byte (local.get $sb) (i32.const 34))
        (return)))
    (local.set $p (i32.load (local.get $string)))
    (local.set $end (i32.add (local.get $p) (i32.load offset=4 (local.get $string))))
    (block $done
      (loop $next
        (br_if $done (i32.ge_u (local.get $p) (local.get $end)))
        (local.set $c (i32.load8_u (local.get $p)))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (if (i32.or (i32.eq (local.get $c) (i32.const 34)) (i32.eq (local.get $c) (i32.const 92)))
          (then
            (call $json_sb_append_byte (local.get $sb) (i32.const 92))
            (call $json_sb_append_byte (local.get $sb) (local.get $c)))
          (else
            (if (i32.lt_u (local.get $c) (i32.const 32))
              (then
                (call $json_sb_append_byte (local.get $sb) (i32.const 92))
                (call $json_sb_append_byte (local.get $sb) (i32.const 117))
                (call $json_sb_append_byte (local.get $sb) (i32.const 48))
                (call $json_sb_append_byte (local.get $sb) (i32.const 48))
                (call $json_sb_append_byte (local.get $sb) (call $json_hex_char (i32.shr_u (local.get $c) (i32.const 4))))
                (call $json_sb_append_byte (local.get $sb) (call $json_hex_char (i32.and (local.get $c) (i32.const 15)))))
              (else (call $json_sb_append_byte (local.get $sb) (local.get $c))))))
        (br $next)))
    (call $json_sb_append_byte (local.get $sb) (i32.const 34)))

  (func $json_sb_node (param $sb i32) (param $node i32)
    (local $tag i32) (local $count i32) (local $i i32) (local $data i32) (local $slot i32)
    (if (i32.eqz (local.get $node))
      (then
        (call $json_sb_literal (local.get $sb) (i32.const 0))
        (return)))
    (local.set $tag (i32.load (local.get $node)))
    (if (i32.eq (local.get $tag) (i32.const 0))
      (then
        (call $json_sb_literal (local.get $sb) (i32.const 0))
        (return)))
    (if (i32.eq (local.get $tag) (i32.const 1))
      (then
        (if (i32.load offset=4 (local.get $node))
          (then (call $json_sb_literal (local.get $sb) (i32.const 1)))
          (else (call $json_sb_literal (local.get $sb) (i32.const 2))))
        (return)))
    (if (i32.eq (local.get $tag) (i32.const 2))
      (then
        (call $json_sb_append_string (local.get $sb) (i32.load offset=4 (local.get $node)))
        (return)))
    (if (i32.eq (local.get $tag) (i32.const 3))
      (then
        (call $json_sb_string (local.get $sb) (i32.load offset=4 (local.get $node)))
        (return)))
    (local.set $count (i32.load offset=8 (local.get $node)))
    (local.set $data (i32.load offset=4 (local.get $node)))
    (if (i32.eq (local.get $tag) (i32.const 4))
      (then
        (call $json_sb_append_byte (local.get $sb) (i32.const 91))
        (block $arrayDone
          (loop $arrayNext
            (br_if $arrayDone (i32.ge_u (local.get $i) (local.get $count)))
            (if (i32.gt_u (local.get $i) (i32.const 0))
              (then (call $json_sb_append_byte (local.get $sb) (i32.const 44))))
            (call $json_sb_node (local.get $sb)
              (i32.load (i32.add (local.get $data) (i32.mul (local.get $i) (i32.const 8)))))
            (local.set $i (i32.add (local.get $i) (i32.const 1)))
            (br $arrayNext)))
        (call $json_sb_append_byte (local.get $sb) (i32.const 93))
        (return)))
    (call $json_sb_append_byte (local.get $sb) (i32.const 123))
    (block $objectDone
      (loop $objectNext
        (br_if $objectDone (i32.ge_u (local.get $i) (local.get $count)))
        (if (i32.gt_u (local.get $i) (i32.const 0))
          (then (call $json_sb_append_byte (local.get $sb) (i32.const 44))))
        (local.set $slot (i32.add (local.get $data) (i32.mul (local.get $i) (i32.const 8))))
        (call $json_sb_string (local.get $sb) (i32.load (local.get $slot)))
        (call $json_sb_append_byte (local.get $sb) (i32.const 58))
        (call $json_sb_node (local.get $sb) (i32.load offset=4 (local.get $slot)))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $objectNext)))
    (call $json_sb_append_byte (local.get $sb) (i32.const 125)))

  (func $builtin_json_stringify (param $node i32) (result i32)
    (local $sb i32)
    (local.set $sb (call $json_sb_new))
    (call $json_sb_node (local.get $sb) (local.get $node))
    (call $json_sb_result (local.get $sb)))

  ;; ---- accessors and builders ----
  (func $builtin_json_kind (param $handle i32) (result i32)
    (if (i32.eqz (local.get $handle)) (then (return (i32.const -1))))
    (i32.load (local.get $handle)))

  (func $builtin_json_length (param $handle i32) (result i32)
    (if (i32.eqz (local.get $handle)) (then (return (i32.const 0))))
    (if (i32.eq (i32.load (local.get $handle)) (i32.const 4))
      (then (return (i32.load offset=8 (local.get $handle)))))
    (if (i32.eq (i32.load (local.get $handle)) (i32.const 5))
      (then (return (i32.load offset=8 (local.get $handle)))))
    (i32.const 0))

  (func $builtin_json_get (param $object i32) (param $key i32) (result i32)
    (local $count i32) (local $data i32) (local $i i32) (local $slot i32)
    (if (i32.eqz (local.get $object)) (then (return (i32.const 0))))
    (if (i32.ne (i32.load (local.get $object)) (i32.const 5)) (then (return (i32.const 0))))
    (if (i32.eqz (local.get $key)) (then (return (i32.const 0))))
    (local.set $count (i32.load offset=8 (local.get $object)))
    (local.set $data (i32.load offset=4 (local.get $object)))
    (block $done
      (loop $next
        (br_if $done (i32.ge_u (local.get $i) (local.get $count)))
        (local.set $slot (i32.add (local.get $data) (i32.mul (local.get $i) (i32.const 8))))
        (if (call $builtin_string_equal (i32.load (local.get $slot)) (local.get $key))
          (then (return (i32.load offset=4 (local.get $slot)))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $next)))
    (i32.const 0))

  (func $builtin_json_at (param $array i32) (param $index i32) (result i32)
    (local $count i32) (local $data i32)
    (if (i32.eqz (local.get $array)) (then (return (i32.const 0))))
    (if (i32.ne (i32.load (local.get $array)) (i32.const 4)) (then (return (i32.const 0))))
    (if (i32.lt_s (local.get $index) (i32.const 0)) (then (return (i32.const 0))))
    (local.set $count (i32.load offset=8 (local.get $array)))
    (if (i32.ge_u (local.get $index) (local.get $count)) (then (return (i32.const 0))))
    (local.set $data (i32.load offset=4 (local.get $array)))
    (i32.load (i32.add (local.get $data) (i32.mul (local.get $index) (i32.const 8)))))

  (func $builtin_json_key (param $object i32) (param $index i32) (result i32)
    (local $count i32) (local $data i32)
    (if (i32.eqz (local.get $object)) (then (return (call $json_empty_string))))
    (if (i32.ne (i32.load (local.get $object)) (i32.const 5)) (then (return (call $json_empty_string))))
    (if (i32.lt_s (local.get $index) (i32.const 0)) (then (return (call $json_empty_string))))
    (local.set $count (i32.load offset=8 (local.get $object)))
    (if (i32.ge_u (local.get $index) (local.get $count)) (then (return (call $json_empty_string))))
    (local.set $data (i32.load offset=4 (local.get $object)))
    (i32.load (i32.add (local.get $data) (i32.mul (local.get $index) (i32.const 8)))))

  (func $builtin_json_as_string (param $handle i32) (result i32)
    (if (i32.eqz (local.get $handle)) (then (return (call $json_empty_string))))
    (if (i32.ne (i32.load (local.get $handle)) (i32.const 3)) (then (return (call $json_empty_string))))
    (i32.load offset=4 (local.get $handle)))

  (func $builtin_json_as_bool (param $handle i32) (result i32)
    (if (i32.eqz (local.get $handle)) (then (return (i32.const 0))))
    (if (i32.ne (i32.load (local.get $handle)) (i32.const 1)) (then (return (i32.const 0))))
    (i32.load offset=4 (local.get $handle)))

  (func $json_token_to_int (param $token i32) (result i32)
    (local $p i32) (local $end i32) (local $c i32) (local $sign i32) (local $value i32)
    (if (i32.eqz (local.get $token)) (then (return (i32.const 0))))
    (local.set $p (i32.load (local.get $token)))
    (local.set $end (i32.add (local.get $p) (i32.load offset=4 (local.get $token))))
    (local.set $sign (i32.const 1))
    (if (i32.lt_u (local.get $p) (local.get $end))
      (then
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.eq (local.get $c) (i32.const 45))
          (then
            (local.set $sign (i32.const -1))
            (local.set $p (i32.add (local.get $p) (i32.const 1)))))))
    (block $done
      (loop $next
        (br_if $done (i32.ge_u (local.get $p) (local.get $end)))
        (local.set $c (i32.load8_u (local.get $p)))
        (br_if $done (i32.or (i32.lt_u (local.get $c) (i32.const 48)) (i32.gt_u (local.get $c) (i32.const 57))))
        (local.set $value (i32.add (i32.mul (local.get $value) (i32.const 10)) (i32.sub (local.get $c) (i32.const 48))))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (br $next)))
    (if (i32.lt_s (local.get $sign) (i32.const 0))
      (then (local.set $value (i32.sub (i32.const 0) (local.get $value)))))
    (local.get $value))

  (func $json_token_to_float (param $token i32) (result f32)
    (local $p i32) (local $end i32) (local $c i32) (local $sign i32)
    (local $value f32) (local $scale f32) (local $exp i32) (local $expSign i32) (local $n i32) (local $k i32)
    (if (i32.eqz (local.get $token)) (then (return (f32.const 0))))
    (local.set $p (i32.load (local.get $token)))
    (local.set $end (i32.add (local.get $p) (i32.load offset=4 (local.get $token))))
    (local.set $sign (i32.const 1))
    (if (i32.lt_u (local.get $p) (local.get $end))
      (then
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.eq (local.get $c) (i32.const 45))
          (then
            (local.set $sign (i32.const -1))
            (local.set $p (i32.add (local.get $p) (i32.const 1)))))))
    (block $intDone
      (loop $intNext
        (br_if $intDone (i32.ge_u (local.get $p) (local.get $end)))
        (local.set $c (i32.load8_u (local.get $p)))
        (br_if $intDone (i32.or (i32.lt_u (local.get $c) (i32.const 48)) (i32.gt_u (local.get $c) (i32.const 57))))
        (local.set $value (f32.add (f32.mul (local.get $value) (f32.const 10)) (f32.convert_i32_s (i32.sub (local.get $c) (i32.const 48)))))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (br $intNext)))
    (if (i32.lt_u (local.get $p) (local.get $end))
      (then
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.eq (local.get $c) (i32.const 46))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (local.set $scale (f32.const 0.1))
            (block $fracDone
              (loop $fracNext
                (br_if $fracDone (i32.ge_u (local.get $p) (local.get $end)))
                (local.set $c (i32.load8_u (local.get $p)))
                (br_if $fracDone (i32.or (i32.lt_u (local.get $c) (i32.const 48)) (i32.gt_u (local.get $c) (i32.const 57))))
                (local.set $value (f32.add (local.get $value) (f32.mul (f32.convert_i32_s (i32.sub (local.get $c) (i32.const 48))) (local.get $scale))))
                (local.set $scale (f32.mul (local.get $scale) (f32.const 0.1)))
                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                (br $fracNext)))))))
    (if (i32.lt_u (local.get $p) (local.get $end))
      (then
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.or (i32.eq (local.get $c) (i32.const 101)) (i32.eq (local.get $c) (i32.const 69)))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (local.set $expSign (i32.const 1))
            (if (i32.lt_u (local.get $p) (local.get $end))
              (then
                (local.set $c (i32.load8_u (local.get $p)))
                (if (i32.eq (local.get $c) (i32.const 43))
                  (then (local.set $p (i32.add (local.get $p) (i32.const 1))))
                  (else (if (i32.eq (local.get $c) (i32.const 45))
                    (then
                      (local.set $expSign (i32.const -1))
                      (local.set $p (i32.add (local.get $p) (i32.const 1)))))))))
            (block $expDone
              (loop $expNext
                (br_if $expDone (i32.ge_u (local.get $p) (local.get $end)))
                (local.set $c (i32.load8_u (local.get $p)))
                (br_if $expDone (i32.or (i32.lt_u (local.get $c) (i32.const 48)) (i32.gt_u (local.get $c) (i32.const 57))))
                (if (i32.lt_u (local.get $exp) (i32.const 400))
                  (then (local.set $exp (i32.add (i32.mul (local.get $exp) (i32.const 10)) (i32.sub (local.get $c) (i32.const 48))))))
                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                (br $expNext)))
            (if (i32.gt_u (local.get $exp) (i32.const 400)) (then (local.set $exp (i32.const 400))))
            (block $scaleDone
              (loop $scaleNext
                (br_if $scaleDone (i32.ge_u (local.get $k) (local.get $exp)))
                (if (i32.gt_s (local.get $expSign) (i32.const 0))
                  (then (local.set $value (f32.mul (local.get $value) (f32.const 10))))
                  (else (local.set $value (f32.div (local.get $value) (f32.const 10)))))
                (local.set $k (i32.add (local.get $k) (i32.const 1)))
                (br $scaleNext)))))))
    (if (i32.lt_s (local.get $sign) (i32.const 0))
      (then (local.set $value (f32.neg (local.get $value)))))
    (local.get $value))

  (func $builtin_json_as_int (param $handle i32) (result i32)
    (if (i32.eqz (local.get $handle)) (then (return (i32.const 0))))
    (if (i32.ne (i32.load (local.get $handle)) (i32.const 2)) (then (return (i32.const 0))))
    (call $json_token_to_int (i32.load offset=4 (local.get $handle))))

  (func $builtin_json_as_float (param $handle i32) (result f32)
    (if (i32.eqz (local.get $handle)) (then (return (f32.const 0))))
    (if (i32.ne (i32.load (local.get $handle)) (i32.const 2)) (then (return (f32.const 0))))
    (call $json_token_to_float (i32.load offset=4 (local.get $handle))))

  (func $builtin_json_is_null (param $handle i32) (result i32)
    (if (i32.eqz (local.get $handle)) (then (return (i32.const 0))))
    (i32.eq (i32.load (local.get $handle)) (i32.const 0)))

  (func $json_is_tag (param $handle i32) (param $tag i32) (result i32)
    (if (i32.eqz (local.get $handle)) (then (return (i32.const 0))))
    (i32.eq (i32.load (local.get $handle)) (local.get $tag)))

  (func $builtin_json_is_array (param $handle i32) (result i32)
    (call $json_is_tag (local.get $handle) (i32.const 4)))

  (func $builtin_json_is_object (param $handle i32) (result i32)
    (call $json_is_tag (local.get $handle) (i32.const 5)))

  (func $builtin_json_is_string (param $handle i32) (result i32)
    (call $json_is_tag (local.get $handle) (i32.const 3)))

  (func $builtin_json_is_number (param $handle i32) (result i32)
    (call $json_is_tag (local.get $handle) (i32.const 2)))

  (func $builtin_json_is_bool (param $handle i32) (result i32)
    (call $json_is_tag (local.get $handle) (i32.const 1)))

  (func $builtin_json_new_null (result i32)
    (call $json_node (i32.const 0) (i32.const 0)))

  (func $builtin_json_new_bool (param $value i32) (result i32)
    (call $json_node (i32.const 1) (i32.ne (local.get $value) (i32.const 0))))

  (func $builtin_json_new_int (param $value i32) (result i32)
    (call $json_node (i32.const 2) (call $builtin_int_to_string (local.get $value))))

  (func $builtin_json_new_string (param $text i32) (result i32)
    (call $json_node (i32.const 3) (call $nonnull (local.get $text))))

  (func $builtin_json_new_number (param $text i32) (result i32)
    (local $desc i32) (local $payload i32) (local $len i32) (local $st i32)
    (local.set $desc (call $nonnull (local.get $text)))
    (local.set $payload (i32.load (local.get $desc)))
    (local.set $len (i32.load offset=4 (local.get $desc)))
    (if (i32.eqz (local.get $len)) (then (return (i32.const 0))))
    (local.set $st (call $alloc (i32.const 16)))
    (i32.store (local.get $st) (local.get $payload))
    (i32.store offset=4 (local.get $st) (i32.add (local.get $payload) (local.get $len)))
    (i32.store offset=8 (local.get $st) (local.get $payload))
    (i32.store offset=12 (local.get $st) (i32.const 0))
    (if (i32.eqz (call $json_parse_number (local.get $st))) (then (return (i32.const 0))))
    (if (i32.ne (i32.load offset=8 (local.get $st)) (i32.add (local.get $payload) (local.get $len)))
      (then (return (i32.const 0))))
    (call $json_node (i32.const 2) (local.get $desc)))

  (func $builtin_json_new_array (result i32)
    (call $json_node (i32.const 4) (i32.const 0)))

  (func $builtin_json_new_object (result i32)
    (call $json_node (i32.const 5) (i32.const 0)))

  (func $builtin_json_set (param $object i32) (param $key i32) (param $value i32)
    (if (i32.eqz (local.get $object)) (then (return)))
    (if (i32.ne (i32.load (local.get $object)) (i32.const 5)) (then (return)))
    (if (i32.eqz (local.get $key)) (then (return)))
    (if (i32.eqz (local.get $value)) (then (return)))
    (call $json_object_put (local.get $object) (local.get $key) (local.get $value)))

  (func $builtin_json_push (param $array i32) (param $value i32)
    (if (i32.eqz (local.get $array)) (then (return)))
    (if (i32.ne (i32.load (local.get $array)) (i32.const 4)) (then (return)))
    (if (i32.eqz (local.get $value)) (then (return)))
    (call $json_array_put (local.get $array) (local.get $value)))
  (func $h0 (param i32) (result i32)
    local.get 0
    call $builtin_json_parse)
  (func $h1 (param i32) (result i32)
    local.get 0
    call $builtin_json_stringify)
  (func $h2 (result i32)

    call $builtin_json_new_null)
  (func $h3 (param i32) (result i32)
    local.get 0
    call $builtin_json_new_bool)
  (func $h4 (param i32) (result i32)
    local.get 0
    call $builtin_json_new_int)
  (func $h5 (param i32) (result i32)
    local.get 0
    call $builtin_json_new_string)
  (func $h6 (param i32) (result i32)
    local.get 0
    call $builtin_json_new_number)
  (func $h7 (result i32)

    call $builtin_json_new_array)
  (func $h8 (result i32)

    call $builtin_json_new_object)
  (func $h9 (param i32) (param i32) (param i32)
    local.get 0
    local.get 1
    local.get 2
    call $builtin_json_set)
  (func $h10 (param i32) (param i32)
    local.get 0
    local.get 1
    call $builtin_json_push)
  (func $h11 (param i32) (result i32)
    local.get 0
    call $builtin_json_kind)
  (func $h12 (param i32) (param i32) (result i32)
    local.get 0
    local.get 1
    call $builtin_json_get)
  (func $h13 (param i32) (param i32) (result i32)
    local.get 0
    local.get 1
    call $builtin_json_at)
  (func $h14 (param i32) (param i32) (result i32)
    local.get 0
    local.get 1
    call $builtin_json_key)
  (func $h15 (param i32) (result i32)
    local.get 0
    call $builtin_json_as_string)
  (func $h16 (param i32) (result i32)
    local.get 0
    call $builtin_json_as_int)
  (func $h17 (param i32) (result f32)
    local.get 0
    call $builtin_json_as_float)
  (func $h18 (param i32) (result i32)
    local.get 0
    call $builtin_json_as_bool)
  (func $h19 (param i32) (result i32)
    local.get 0
    call $builtin_json_is_null)
  (func $h20 (param i32) (result i32)
    local.get 0
    call $builtin_json_is_array)
  (func $h21 (param i32) (result i32)
    local.get 0
    call $builtin_json_is_object)
  (func $h22 (param i32) (result i32)
    local.get 0
    call $builtin_json_is_string)
  (func $h23 (param i32) (result i32)
    local.get 0
    call $builtin_json_is_number)
  (func $h24 (param i32) (result i32)
    local.get 0
    call $builtin_json_is_bool)
  (func $h25 (param i32) (result i32)
    local.get 0
    call $builtin_json_length)
  (func $h26 (param i32) (result i32)
    local.get 0
    call $builtin_abs)
  (func $h27 (param i32) (param i32) (result i32)
    local.get 0
    local.get 1
    call $builtin_min)
  (func $h28 (param i32) (param i32) (result i32)
    local.get 0
    local.get 1
    call $builtin_max)
  (func $h29 (param i32) (param i32) (param i32) (result i32)
    local.get 0
    local.get 1
    local.get 2
    call $builtin_clamp)
  (func $h30 (param i32) (param i32) (result i32)
    local.get 0
    local.get 1
    call $builtin_pow)
  (func $h31 (param f32) (result f32)
    local.get 0
    call $builtin_sqrt)
  (func $h32 (param f32) (result f32)
    local.get 0
    call $builtin_floor)
  (func $h33 (param f32) (result f32)
    local.get 0
    call $builtin_ceil)
  (func $h34 (param f32) (result f32)
    local.get 0
    call $builtin_trunc)
  (func $h35 (param f32) (result f32)
    local.get 0
    call $builtin_round)
  (func $h36 (param f32) (result f32)
    local.get 0
    call $builtin_fabs)
  (func $h37 (param f32) (param f32) (result f32)
    local.get 0
    local.get 1
    call $builtin_fmin)
  (func $h38 (param f32) (param f32) (result f32)
    local.get 0
    local.get 1
    call $builtin_fmax)
  (func $h39 (param f32) (param f32) (param f32) (result f32)
    local.get 0
    local.get 1
    local.get 2
    call $builtin_fclamp)
  (func $h40 (param f32) (param f32) (result f32)
    local.get 0
    local.get 1
    call $builtin_copysign)
  (func $h41 (result f32)

    call $builtin_pi)
  (func $h42 (result f32)

    call $builtin_e)
  (func $h43 (param i32)
    local.get 0
    call $nonnull
    i32.load
    local.get 0
    i32.load offset=4
    call $host43)
  (func $h44 (param i32)
    local.get 0
    call $nonnull
    i32.load
    local.get 0
    i32.load offset=4
    call $host44)
  (func $h45 (param i32)
    local.get 0
    call $nonnull
    i32.load
    local.get 0
    i32.load offset=4
    call $host45)
  (func $h46 (param i32) (result i32)
    local.get 0
    call $builtin_int_to_string)
  (func $h47 (param i32) (result i32)
    local.get 0
    call $builtin_bool_to_string)
  (func $h48 (param i32) (result f32)
    local.get 0
    call $builtin_int_to_float)
  (func $h49 (param f32) (result i32)
    local.get 0
    call $builtin_float_to_int)
  (func $h50 (param i32) (result i32)
    local.get 0
    call $builtin_byte_length)
  (func $h51 (param i32) (param i32) (result i32)
    local.get 0
    local.get 1
    call $builtin_concat)
  (func $h52 (param i32) (param i32) (result i32)
    local.get 0
    local.get 1
    call $builtin_string_equal)
  (func $f0
    nop ;; ys:5:5
    i32.const 1024
    call $h43
  )
  (func (export "_start") call $f0)
  (data (i32.const 1024) "\08\04\00\00\16\00\00\00\d0\90\d0\bb\d0\b0\d1\85\20\d0\b3\d0\b8\d1\82\d0\bb\d0\b5\d1\80\21")
)
