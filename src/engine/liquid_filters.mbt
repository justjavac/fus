// Liquid 0.2.0 has no hook for custom filters. Site filters are therefore
// rewritten into context placeholders before compilation and evaluated just
// before rendering. Only `{{ ... }}` and `{% ... %}` pipelines are touched;
// raw blocks are copied verbatim.

///|
pub struct LiquidFilterPlan {
  key : String
  name : String
  prefix : String
  args : Array[Json]
}

///|
/// Rewrite registered site filters in a Liquid source and return the plans
/// needed to publish their values on the render context.
pub fn rewrite_liquid_filters(
  source : StringView,
  filters : Map[String, FilterFn],
) -> (String, Array[LiquidFilterPlan]) {
  let text = source.to_owned()
  let plans : Array[LiquidFilterPlan] = []
  let out = StringBuilder(capacity=text.length())
  let mut i = 0
  let mut skip = false
  while i < text.length() {
    let open = find_tag_open(text, i)
    match open {
      None => {
        out.write_string(@core.slice(text, i, text.length()))
        break
      }
      Some((start, kind)) => {
        let close = find_tag_close(text, start + 2, kind)
        match close {
          None => {
            out.write_string(@core.slice(text, i, text.length()))
            break
          }
          Some(end) => {
            out.write_string(@core.slice(text, i, start))
            let token = if kind == 0 { "{{" } else { "{%" }
            let closer = if kind == 0 { "}}" } else { "%}" }
            let inside = @core.slice(text, start + 2, end)
            if kind == 1 {
              let head = @core.trim(inside)
              if head == "raw" || head.has_prefix("raw ") {
                skip = true
              } else if head == "endraw" {
                skip = false
              }
            }
            if skip {
              out.write_string(token)
              out.write_string(inside)
              out.write_string(closer)
            } else {
              out.write_string(token)
              out.write_string(rewrite_expression(inside, filters, plans))
              out.write_string(closer)
            }
            i = end + 2
          }
        }
      }
    }
  }
  (out.to_string(), plans)
}

// 0 for `{{`, 1 for `{%`.

///|
fn find_tag_open(text : String, start : Int32) -> (Int32, Int32)? {
  let mut i = start
  while i + 1 < text.length() {
    let c = @core.char_at(text, i)
    if c == Int32::unsafe_to_char(123) {
      let next = @core.char_at(text, i + 1)
      if next == Int32::unsafe_to_char(123) {
        return Some((i, 0))
      } else if next == Int32::unsafe_to_char(37) {
        return Some((i, 1))
      }
    }
    i += 1
  }
  None
}

///|
fn find_tag_close(text : String, start : Int32, kind : Int32) -> Int32? {
  let mut i = start
  while i + 1 < text.length() {
    if @core.char_at(text, i) == Int32::unsafe_to_char(125) &&
      @core.char_at(text, i + 1) == Int32::unsafe_to_char(125) {
      return Some(i)
    }
    if kind == 1 &&
      @core.char_at(text, i) == Int32::unsafe_to_char(37) &&
      @core.char_at(text, i + 1) == Int32::unsafe_to_char(125) {
      return Some(i)
    }
    i += 1
  }
  None
}

// Rewrite one tag body. A filter is looked up left to right; each hit becomes
// a placeholder and any following filters stay in the pipeline.

///|
fn rewrite_expression(
  expr : StringView,
  filters : Map[String, FilterFn],
  plans : Array[LiquidFilterPlan],
) -> String {
  let mut parts = split_pipeline(expr)
  while true {
    let mut found = -1
    let mut name = ""
    let mut args : Array[Json] = []
    let mut idx = 1
    while idx < parts.length() {
      let (candidate, candidate_args) = parse_filter_part(parts[idx])
      if filters.get(candidate) is Some(_) {
        found = idx
        name = candidate
        args = candidate_args
        break
      }
      idx += 1
    }
    if found < 0 {
      break
    }
    let key = "__fus_filter_\{plans.length()}"
    let prefix = @core.trim(join_parts(parts, 0, found))
    plans.push(LiquidFilterPlan::{ key, name, prefix, args, })
    let next : Array[String] = [key]
    let mut rest = found + 1
    while rest < parts.length() {
      next.push(parts[rest])
      rest += 1
    }
    parts = next
  }
  join_parts(parts, 0, parts.length())
}

///|
fn split_pipeline(expr : StringView) -> Array[String] {
  let text = expr.to_owned()
  let parts : Array[String] = []
  let mut start = 0
  let mut quote = Int32::unsafe_to_char(0)
  let mut i = 0
  while i < text.length() {
    let c = @core.char_at(text, i)
    if quote != Int32::unsafe_to_char(0) {
      if c == Int32::unsafe_to_char(92) {
        i += 1
      } else if c == quote {
        quote = Int32::unsafe_to_char(0)
      }
    } else if c == Int32::unsafe_to_char(39) || c == Int32::unsafe_to_char(34) {
      quote = c
    } else if c == '|' {
      parts.push(@core.trim(@core.slice(text, start, i)))
      start = i + 1
    }
    i += 1
  }
  parts.push(@core.trim(@core.slice(text, start, text.length())))
  parts
}

///|
fn join_parts(parts : Array[String], from : Int32, to : Int32) -> String {
  let out = StringBuilder()
  let mut first = true
  let mut i = from
  while i < to {
    if !first {
      out.write_string("|")
    }
    out.write_string(parts[i])
    first = false
    i += 1
  }
  out.to_string()
}

///|
fn parse_filter_part(part : String) -> (String, Array[Json]) {
  let text = @core.trim(part)
  match text.find(":") {
    Some(i) => {
      let name = @core.trim(@core.slice(text, 0, i))
      let rest = @core.trim(@core.slice(text, i + 1, text.length()))
      (name, parse_args(rest))
    }
    None => (@core.trim(text), [])
  }
}

///|
fn parse_args(text : StringView) -> Array[Json] {
  let source = text.to_owned()
  let args : Array[Json] = []
  let mut start = 0
  let mut quote = Int32::unsafe_to_char(0)
  let mut i = 0
  while i < source.length() {
    let c = @core.char_at(source, i)
    if quote != Int32::unsafe_to_char(0) {
      if c == Int32::unsafe_to_char(92) {
        i += 1
      } else if c == quote {
        quote = Int32::unsafe_to_char(0)
      }
    } else if c == Int32::unsafe_to_char(39) || c == Int32::unsafe_to_char(34) {
      quote = c
    } else if c == ',' {
      args.push(parse_scalar(@core.slice(source, start, i)))
      start = i + 1
    }
    i += 1
  }
  if @core.trim(@core.slice(source, start, source.length())) != "" {
    args.push(parse_scalar(@core.slice(source, start, source.length())))
  }
  args
}

///|
fn parse_scalar(text : StringView) -> Json {
  let value = @core.trim(text)
  let quoted = (value.has_prefix("\"") && value.has_suffix("\"")) ||
    (value.has_prefix("'") && value.has_suffix("'"))
  if quoted {
    @core.jstr(@core.trim_quotes(value))
  } else if value == "true" {
    @json.Json::boolean(true)
  } else if value == "false" {
    @json.Json::boolean(false)
  } else if value == "null" {
    @json.Json::null()
  } else {
    match @core.parse_double(value) {
      Some(number) => @core.jnum(number)
      None => @core.jstr(value)
    }
  }
}
