// CSV and TSV data files: one header row, one object per record.
//
// A data file of this kind is a table, not a document: `_data/people.csv`
// becomes `data.people`, an array of objects keyed by the header row. Every
// value stays a string — CSV carries no types, and guessing turns a zip code
// or an ID into a number the template then formats differently.

///|
/// Split a delimited document into rows of fields.
///
/// RFC 4180 quoting: a field may be wrapped in `"`, may contain the delimiter,
/// a newline or a doubled `""` escape. `\r\n` and a trailing newline are
/// accepted; a quote inside an unquoted field is kept as text.
fn parse_delimited(text : StringView, delimiter : Char) -> Array[Array[String]] {
  let rows : Array[Array[String]] = []
  let mut row : Array[String] = []
  let mut field = StringBuilder()
  let mut quoted = false
  // Whether the current field has started, so `"` is only special at its
  // beginning and a trailing newline does not add a phantom row.
  let mut started = false
  let size = text.length()
  let mut i = 0
  // A byte-order mark is an encoding artefact, not part of the first header.
  if size > 0 && @core.char_at(text, 0) == '\u{FEFF}' {
    i = 1
  }
  while i < size {
    let ch = @core.char_at(text, i)
    if quoted {
      if ch == '"' {
        if i + 1 < size && @core.char_at(text, i + 1) == '"' {
          field.write_char('"')
          i = i + 2
        } else {
          quoted = false
          i = i + 1
        }
      } else {
        field.write_char(ch)
        i = i + 1
      }
      continue
    }
    if ch == '"' && !started {
      quoted = true
      started = true
      i = i + 1
    } else if ch == delimiter {
      row.push(field.to_string())
      field = StringBuilder()
      started = false
      i = i + 1
    } else if ch == '\n' {
      row.push(field.to_string())
      rows.push(row)
      row = []
      field = StringBuilder()
      started = false
      i = i + 1
    } else if ch == '\r' {
      i = i + 1
    } else {
      field.write_char(ch)
      started = true
      i = i + 1
    }
  }
  if started || row.length() > 0 {
    row.push(field.to_string())
    rows.push(row)
  }
  rows
}

///|
/// Turn rows into the array-of-objects shape templates expect.
///
/// The first row names the columns. A blank header cell is named `column1`,
/// `column2`, … by position; a record with extra cells gets the same names, and
/// a missing cell reads as `""`.
fn table_to_json(rows : Array[Array[String]]) -> Json {
  if rows.length() == 0 {
    return Json::array([])
  }
  let header = rows[0]
  let keys : Array[String] = []
  for i, name in header {
    let key = @core.trim(name)
    keys.push(if key == "" { "column\{i + 1}" } else { key })
  }
  let records : Array[Json] = []
  for r = 1; r < rows.length(); r = r + 1 {
    let cells = rows[r]
    // A blank line between records is a formatting choice, not an empty row.
    if cells.length() == 1 && @core.trim(cells[0]) == "" {
      continue
    }
    let record : Map[String, Json] = Map([])
    let width = if cells.length() > keys.length() {
      cells.length()
    } else {
      keys.length()
    }
    for c = 0; c < width; c = c + 1 {
      let key = if c < keys.length() { keys[c] } else { "column\{c + 1}" }
      let value = if c < cells.length() { cells[c] } else { "" }
      record.set(key, Json::string(value))
    }
    records.push(Json::object(record))
  }
  Json::array(records)
}

///|
/// Parse a CSV document: the first row is the header, each later row is one
/// object. Values are strings.
pub fn parse_csv(text : StringView) -> Json {
  table_to_json(parse_delimited(text, ','))
}

///|
/// Parse a tab-separated document with the same shape as `parse_csv`.
pub fn parse_tsv(text : StringView) -> Json {
  table_to_json(parse_delimited(text, '\t'))
}
