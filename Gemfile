# frozen_string_literal: true

source "https://rubygems.org"

gemspec

# The artifact job in CI recompiles the grammar with the Parsanol version
# recorded in artifacts/asciimath.checksums.txt, so a newer Parsanol release
# cannot change the bytes it compares.
gem "parsanol", ENV.fetch("PARSANOL_VERSION") if ENV["PARSANOL_VERSION"]

# The pma registry composes with the asciiunits artifact bytes the
# data/vocabulary.json units record pins (the 0.1.10 bytes; 0.1.11 changed
# its artifact). The gemspec floor already admits 0.1.11; until the registry
# recomposes for it, CI resolves the recorded composition so the pma units
# checks stay meaningful.
gem "asciiunits", "0.1.10"

gem "rake", "~> 13.0"
gem "rake-compiler", "~> 1.2"
gem "rspec", "~> 3.0"
# unitsdb unit symbols and names for scripts/check_reserved_words.rb.
# Pinned: data/quantities.json (scripts/quantities.rb) is generated from it.
gem "unitsdb", "2.2.13"

group :development do
  gem "plurimath", "0.12.13"
  gem "rubocop"
  gem "rubocop-performance"
  gem "rubocop-rake"
  gem "rubocop-rspec"
end
