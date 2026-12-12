// Compiled Liquid templates are cached by source, including failures. The cache
// is what turns "compile per page" into "compile per build" for layouts,
// includes and generator templates.

///|
test "liquid: a compiled template is cached by source" {
  let cache = LiquidCache::new()
  let source = "{{ page.title }}"
  let first = cache.compile(source)
  assert_true(first is Ok(_))
  assert_true(cache.compiled.get(source) is Some(_))
  // The second call returns the stored template instead of parsing again.
  let second = cache.compile(source)
  assert_true(second is Ok(_))
}

///|
test "liquid: a failed compile is cached with its diagnostics" {
  let cache = LiquidCache::new()
  let source = "{% if page.draft %}"
  let first = cache.compile(source)
  let first_message = match first {
    Ok(_) => ""
    Err(message) => message
  }
  assert_true(first_message != "")
  assert_true(cache.failed.get(source) is Some(_))
  // The cached failure produces the same message a fresh parse would.
  let second = cache.compile(source)
  let second_message = match second {
    Ok(_) => ""
    Err(message) => message
  }
  assert_eq(second_message, first_message)
}
