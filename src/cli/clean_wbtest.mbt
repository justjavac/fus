// `clean` compares canonical paths, and the default `--root .` canonicalises
// to the empty string. Treating "empty" as "no root" made `fus clean` with the
// default root refuse its own `_site`, so the comparison is pinned directly.

///|
test "clean: the default root canonicalises to the current directory" {
  let root = canonical_path(".").unwrap_or("<none>")
  inspect(root, content="")
  // The output sits inside the current directory, not above an absent root.
  inspect(covers("_site", root), content="false")
  // `dest: .` is the current directory itself and is still refused.
  inspect(covers("", root), content="true")
  // A source directory and its descendants are covered, but not a sibling
  // whose name merely starts with the same letters.
  inspect(covers("content", "content"), content="true")
  inspect(covers("content", "content/posts/a.md"), content="true")
  inspect(covers("content", "contents"), content="false")
  inspect(covers("_site", "site/_site"), content="false")
}
