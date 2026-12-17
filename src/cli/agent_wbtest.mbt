// The `pages` classification is split from printing so a test can assert the
// flag and the reason come from the same decision.

///|
test "pages: an ignored or non-page file is skipped with its reason" {
  let ignore = fn(rel : StringView) -> String? {
    if rel.has_prefix("skip/") || rel == "skip" {
      Some("skip")
    } else {
      None
    }
  }
  let reasons = page_reasons(
    "skip/a.md",
    true,
    "/skip/a/",
    false,
    ignore,
    [],
    false,
  )
  inspect(reasons.length(), content="1")
  inspect(
    reasons[0].contains("matches ignore pattern \"skip\""),
    content="true",
  )
  // A non-page file is skipped even though a URL could be computed for it.
  let not_page = page_reasons("a.txt", false, "/a/", false, ignore, [], false)
  inspect(not_page.length(), content="1")
  inspect(not_page[0], content="not a configured page extension")
  // An excluded directory adds its own reason.
  let excluded = page_reasons(
    "drafts/a.md",
    true,
    "/drafts/a/",
    false,
    ignore,
    ["drafts"],
    false,
  )
  inspect(excluded.length(), content="1")
  inspect(
    excluded[0].contains("inside excluded directory drafts"),
    content="true",
  )
  // A draft is skipped only when --drafts was not passed.
  let draft = page_reasons("a.md", true, "/a/", true, ignore, [], false)
  inspect(draft.length(), content="1")
  let with_drafts = page_reasons("a.md", true, "/a/", true, ignore, [], true)
  inspect(with_drafts.length(), content="0")
}
