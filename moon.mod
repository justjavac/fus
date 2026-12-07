// The MoonBit static site builder.
name = "justjavac/fus"

version = "0.1.10"

readme = "README.mbt.md"

repository = "https://github.com/justjavac/fus"

license = "MIT"

keywords = [ "static-site", "generator", "ssg", "cli" ]

source = "src"

preferred_target = "native"

description = "A general-purpose high-performance static site generator for MoonBit"

import {
  "moonbit-community/yaml@0.0.10",
  "moonbit-community/cmark@0.4.17",
  "moonbit-community/toml@0.5.2",
  "moonbit-community/liquid@0.2.0",
  "bobzhang/minijinja@0.1.6",
  "justjavac/template@0.1.3",
}
