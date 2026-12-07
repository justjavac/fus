// Image dimensions from file headers. This deliberately reads no pixels:
// PNG, GIF, JPEG, WebP and BMP all expose enough metadata near the start (or
// in a short JPEG segment scan) to reserve the right box in a browser.

///|
priv struct ImageSize {
  width : Int32
  height : Int32
}

///|
fn byte_at(bytes : Bytes, index : Int32) -> Int32 {
  if index < 0 || index >= bytes.length() {
    0
  } else {
    bytes[index].to_int()
  }
}

///|
fn be16(bytes : Bytes, index : Int32) -> Int32 {
  (byte_at(bytes, index) << 8) | byte_at(bytes, index + 1)
}

///|
fn le16(bytes : Bytes, index : Int32) -> Int32 {
  byte_at(bytes, index) | (byte_at(bytes, index + 1) << 8)
}

///|
fn be32(bytes : Bytes, index : Int32) -> Int32 {
  (byte_at(bytes, index) << 24) |
  (byte_at(bytes, index + 1) << 16) |
  (byte_at(bytes, index + 2) << 8) |
  byte_at(bytes, index + 3)
}

///|
fn le24(bytes : Bytes, index : Int32) -> Int32 {
  byte_at(bytes, index) |
  (byte_at(bytes, index + 1) << 8) |
  (byte_at(bytes, index + 2) << 16)
}

///|
fn le32(bytes : Bytes, index : Int32) -> Int32 {
  byte_at(bytes, index) |
  (byte_at(bytes, index + 1) << 8) |
  (byte_at(bytes, index + 2) << 16) |
  (byte_at(bytes, index + 3) << 24)
}

///|
fn png_size(bytes : Bytes) -> (Int32, Int32)? {
  if bytes.length() >= 24 &&
    byte_at(bytes, 0) == 137 &&
    byte_at(bytes, 1) == 80 &&
    byte_at(bytes, 2) == 78 &&
    byte_at(bytes, 3) == 71 {
    Some((be32(bytes, 16), be32(bytes, 20)))
  } else {
    None
  }
}

///|
fn gif_size(bytes : Bytes) -> (Int32, Int32)? {
  if bytes.length() >= 10 &&
    byte_at(bytes, 0) == 71 &&
    byte_at(bytes, 1) == 73 &&
    byte_at(bytes, 2) == 70 &&
    byte_at(bytes, 3) == 56 {
    Some((le16(bytes, 6), le16(bytes, 8)))
  } else {
    None
  }
}

///|
fn jpeg_size(bytes : Bytes) -> (Int32, Int32)? {
  if bytes.length() < 4 || byte_at(bytes, 0) != 255 || byte_at(bytes, 1) != 216 {
    return None
  }
  let mut i = 2
  while i + 9 < bytes.length() {
    if byte_at(bytes, i) != 255 {
      i += 1
      continue
    }
    let marker = byte_at(bytes, i + 1)
    // Standalone markers have no length field.
    if marker == 216 || marker == 217 || (marker >= 208 && marker <= 215) {
      i += 2
      continue
    }
    let length = be16(bytes, i + 2)
    if length < 2 {
      return None
    }
    // SOF0..SOF15 except DHT, JPG and DAC carry the frame dimensions.
    if marker >= 192 &&
      marker <= 207 &&
      marker != 196 &&
      marker != 200 &&
      marker != 204 {
      return Some((be16(bytes, i + 7), be16(bytes, i + 5)))
    }
    i += 2 + length
  }
  None
}

///|
fn webp_size(bytes : Bytes) -> (Int32, Int32)? {
  if bytes.length() < 30 ||
    byte_at(bytes, 0) != 82 ||
    byte_at(bytes, 1) != 73 ||
    byte_at(bytes, 2) != 70 ||
    byte_at(bytes, 3) != 70 ||
    byte_at(bytes, 8) != 87 ||
    byte_at(bytes, 9) != 69 ||
    byte_at(bytes, 10) != 66 ||
    byte_at(bytes, 11) != 80 {
    return None
  }
  let k0 = byte_at(bytes, 12)
  let k1 = byte_at(bytes, 13)
  let k2 = byte_at(bytes, 14)
  let k3 = byte_at(bytes, 15)
  if k0 == 86 && k1 == 80 && k2 == 56 && k3 == 32 {
    if bytes.length() >= 30 && byte_at(bytes, 23) == 157 {
      Some((le16(bytes, 26) & 0x3FFF, le16(bytes, 28) & 0x3FFF))
    } else {
      None
    }
  } else if k0 == 86 && k1 == 80 && k2 == 56 && k3 == 76 {
    if bytes.length() >= 25 && byte_at(bytes, 20) == 47 {
      let bits = le32(bytes, 21)
      Some(((bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1))
    } else {
      None
    }
  } else if k0 == 86 && k1 == 80 && k2 == 56 && k3 == 88 {
    if bytes.length() >= 30 {
      Some((le24(bytes, 24) + 1, le24(bytes, 27) + 1))
    } else {
      None
    }
  } else {
    None
  }
}

///|
fn bmp_size(bytes : Bytes) -> (Int32, Int32)? {
  if bytes.length() >= 26 && byte_at(bytes, 0) == 66 && byte_at(bytes, 1) == 77 {
    Some((le32(bytes, 18), le32(bytes, 22)))
  } else {
    None
  }
}

///|
fn image_size(bytes : Bytes) -> (Int32, Int32)? {
  match png_size(bytes) {
    Some(size) => Some(size)
    None =>
      match gif_size(bytes) {
        Some(size) => Some(size)
        None =>
          match jpeg_size(bytes) {
            Some(size) => Some(size)
            None =>
              match webp_size(bytes) {
                Some(size) => Some(size)
                None => bmp_size(bytes)
              }
          }
      }
  }
}

///|
fn is_image_name(rel : StringView) -> Bool {
  match @core.extname(rel).to_lower() {
    ".png" | ".jpg" | ".jpeg" | ".gif" | ".webp" | ".bmp" => true
    _ => false
  }
}

///|
fn image_path_key(src : StringView, base : StringView) -> String {
  let mut path = src.to_owned()
  path = match path.find("?") {
    Some(at) => @core.slice(path, 0, at)
    None => path
  }
  path = match path.find("#") {
    Some(at) => @core.slice(path, 0, at)
    None => path
  }
  if path.has_prefix("//") || path.contains("://") {
    return ""
  }
  if path.has_prefix("/") {
    path = @core.slice(path, 1, path.length())
  }
  if base != "" && path.has_prefix("\{base}/") {
    path = @core.slice(path, base.length() + 1, path.length())
  }
  path
}

///|
fn img_src(tag : StringView) -> String? {
  let text = tag.to_owned()
  let lower = text.to_lower()
  for quote in ["\"", "'"] {
    let needle = "src=\{quote}"
    match lower.find(needle) {
      Some(at) => {
        let start = at + needle.length()
        match text[start:text.length()].find(quote) {
          Some(end) => return Some(@core.slice(text, start, start + end))
          None => ()
        }
      }
      None => ()
    }
  }
  None
}

///|
fn has_attr(tag : StringView, name : StringView) -> Bool {
  let lower = tag.to_lower()
  lower.contains(" \{name}=") ||
  lower.contains("\t\{name}=") ||
  lower.contains("\n\{name}=")
}

///|
fn add_size_attrs(tag : String, size : ImageSize) -> String {
  let close = match @core.rfind(tag, ">") {
    Some(at) => at
    None => return tag
  }
  let before = if close > 0 && @core.char_at(tag, close - 1) == '/' {
    close - 1
  } else {
    close
  }
  "\{@core.slice(tag, 0, before)} width=\"\{size.width}\" height=\"\{size.height}\"\{@core.slice(tag, before, tag.length())}"
}

///|
/// Add width/height to local images in a rendered page. Images that already
/// declare either attribute are left alone, as are remote and data URLs.
fn rewrite_image_dimensions(
  text : String,
  images : Map[String, ImageSize],
  base : StringView,
) -> String {
  if images.is_empty() {
    return text
  }
  let result = StringBuilder(capacity=text.length() + 32)
  let mut i = 0
  let n = text.length()
  while i < n {
    let at = match @core.slice(text, i, n).find("<img") {
      Some(found) => i + found
      None => {
        result.write_string(@core.slice(text, i, n))
        break
      }
    }
    result.write_string(@core.slice(text, i, at))
    let end = match @core.slice(text, at, n).find(">") {
      Some(found) => at + found + 1
      None => {
        result.write_string(@core.slice(text, at, n))
        break
      }
    }
    let tag = @core.slice(text, at, end)
    let replacement = match img_src(tag) {
      Some(src) => {
        let key = image_path_key(src, base)
        match images.get(key) {
          Some(size) =>
            if has_attr(tag, "width") || has_attr(tag, "height") {
              tag
            } else {
              add_size_attrs(tag, size)
            }
          None => tag
        }
      }
      None => tag
    }
    result.write_string(replacement)
    i = end
  }
  result.to_string()
}
