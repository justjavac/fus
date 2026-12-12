// CSV and TSV parsing: quoting, line endings, header handling.

///|
/// Read one field from a parsed record.
fn field_of(record : Json, key : String) -> String {
  @core.as_str(@core.get(record, key))
}

///|
test "csv: quoted commas, doubled quotes and embedded newlines" {
  let text = "name,note,age\r\n" +
    "\"Ada, A.\",\"Said \"\"hello\"\"\",36\r\n" +
    "Bob,\"two\nlines\",41\r\n"
  let rows = @core.as_array(@formats.parse_csv(text))
  assert_eq(rows.length(), 2)
  assert_eq(field_of(rows[0], "name"), "Ada, A.")
  assert_eq(field_of(rows[0], "note"), "Said \"hello\"")
  assert_eq(field_of(rows[0], "age"), "36")
  assert_eq(field_of(rows[1], "note"), "two\nlines")
}

///|
test "csv: a trailing newline adds no empty record" {
  let rows = @core.as_array(@formats.parse_csv("a,b\n1,2\n"))
  assert_eq(rows.length(), 1)
  let rows = @core.as_array(@formats.parse_csv("a,b\n1,2"))
  assert_eq(rows.length(), 1)
}

///|
test "csv: blank header cells are named by position, short rows read as empty" {
  let rows = @core.as_array(
    @formats.parse_csv("name,,tags\nAda,x\nBob,y,staff,extra"),
  )
  assert_eq(rows.length(), 2)
  assert_eq(field_of(rows[0], "column2"), "x")
  // A missing cell is an empty string, not an absent key.
  assert_eq(field_of(rows[0], "tags"), "")
  // Cells past the header still reach the template.
  assert_eq(field_of(rows[1], "column4"), "extra")
}

///|
test "csv: blank lines between records are skipped" {
  let rows = @core.as_array(@formats.parse_csv("name\n\nAda\n\nBob\n"))
  assert_eq(rows.length(), 2)
  assert_eq(field_of(rows[1], "name"), "Bob")
}

///|
test "tsv: tabs split fields and commas stay text" {
  let rows = @core.as_array(@formats.parse_tsv("name\tnote\nAda\tone, two\n"))
  assert_eq(rows.length(), 1)
  assert_eq(field_of(rows[0], "note"), "one, two")
}

///|
test "csv: an empty document is an empty array" {
  let rows = @core.as_array(@formats.parse_csv(""))
  assert_eq(rows.length(), 0)
}
