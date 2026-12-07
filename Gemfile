# frozen_string_literal: true

source "https://rubygems.org"

gemspec

# parsanol 1.7 wave: the released asciiunits 0.1.8 still requires parsanol
# ~> 1.5.0; ride the wave branch (same version, new constraint) until the
# wave releases, then drop the git source.
gem "asciiunits", "0.1.8", github: "unitsml/asciiunits", branch: "chore/parsanol-1-7"

# The artifact job in CI recompiles the grammar with the Parsanol version
# recorded in artifacts/asciimath.checksums.txt, so a newer Parsanol release
# cannot change the bytes it compares.
gem "parsanol", ENV.fetch("PARSANOL_VERSION") if ENV["PARSANOL_VERSION"]

# parsanol 1.7 wave: the released lutaml-model still requires parsanol
# ~> 1.5.0; the pin carries the gemspec range so the wave branch satisfies
# it. Drop after the wave releases.
gem "lutaml-model", "~> 0.8", ">= 0.8.162", github: "lutaml/lutaml-model", branch: "chore/parsanol-1-7"
gem "rake", "~> 13.0"
gem "rspec", "~> 3.0"
# unitsdb unit symbols and names for scripts/check_reserved_words.rb.
# Pinned: data/quantities.json (scripts/quantities.rb) is generated from it.
gem "unitsdb", "2.2.13"

group :development do
  gem "rubocop"
  gem "rubocop-performance"
  gem "rubocop-rake"
  gem "rubocop-rspec"
end
