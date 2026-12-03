// Translated strings for multi-language sites.
//
// A site keeps its translations in `_data/i18n/<lang>.yaml`. The `_data` loader
// already nests those files under `data.i18n.<lang>`, so this package only has
// to pick the right catalogue and fall back to the default language for keys a
// translation has not covered yet.

///|
/// The translation catalogue a page in `lang` should see.
///
/// `data` is the whole `_data` tree, so `i18n.<default>` and `i18n.<lang>` are
/// merged, with the current language winning. Missing keys fall back to the
/// default language, then to nothing (the template prints an empty string).
pub fn catalog(
  data : Json,
  lang : StringView,
  default_lang : StringView,
) -> Json {
  let all = @core.get(data, "i18n")
  let base = @core.get(all, default_lang)
  let base = match base {
    Json::Object(_) => base
    _ => Json::object(Map([]))
  }
  if lang == "" || lang == default_lang {
    return base
  }
  let current = match @core.get(all, lang) {
    Json::Object(_) as value => value
    _ => Json::object(Map([]))
  }
  @core.merge(base, current)
}

///|
/// The URL prefix of a language: empty for the default one.
///
/// `prefix_for("zh", "en")` is `/zh`, while `prefix_for("en", "en")` is empty, so
/// callers can concatenate without special cases.
pub fn prefix_for(lang : StringView, default_lang : StringView) -> String {
  if lang == "" || lang == default_lang {
    ""
  } else {
    "/\{lang}"
  }
}

///|
/// The heading of a language in its own words, used by switchers.
///
/// Unknown codes are returned uppercased so a new language still renders.
pub fn display_name(lang : StringView) -> String {
  match lang.to_lower() {
    "en" => "English"
    "zh" => "中文"
    "zh-hans" => "简体中文"
    "zh-hant" => "繁體中文"
    "ja" => "日本語"
    "ko" => "한국어"
    "fr" => "Français"
    "de" => "Deutsch"
    "es" => "Español"
    _ => lang.to_upper().to_owned()
  }
}
