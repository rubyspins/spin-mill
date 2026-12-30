require_relative "lib/spin_mill/version"

Gem::Specification.new do |spec|
  spec.name = "spin-mill"
  spec.version = SpinMill::VERSION
  spec.authors = ["Ruby Spins contributors"]
  spec.summary = "Explicit test factories, sequences, traits, and associations on CRuby and Spinel"
  spec.description = "A CRuby and Spinel replacement for factory_bot with zero runtime dependencies: " \
                     "explicit class references, traits, sequences, belongs_to associations, transients, and hooks."
  spec.license = "MIT"
  spec.homepage = "https://github.com/rubyspins/spin-mill"
  spec.metadata = {
    "changelog_uri" => "https://github.com/rubyspins/spin-mill/blob/main/CHANGELOG.md",
    "source_code_uri" => "https://github.com/rubyspins/spin-mill",
    "rubygems_mfa_required" => "true"
  }
  spec.required_ruby_version = ">= 3.4"

  # Explicit file list works before the first git commit and ships both require spellings.
  spec.files = [
    "CHANGELOG.md",
    "LICENSE",
    "README.md",
    "spin.toml",
    "spin-mill.rb",
    "spin_mill.rb",
    *Dir.glob("lib/**/*.rb", base: __dir__).sort,
    *Dir.glob("sig/**/*.rbs", base: __dir__).sort
  ].uniq
  spec.require_paths = ["lib"]
  # rbs -I sig validate checks the signatures in sig/ (bin/verify runs it).
  spec.add_development_dependency "rbs", ">= 3.4", "< 5"
end
