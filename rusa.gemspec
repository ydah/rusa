# frozen_string_literal: true

require_relative "lib/rusa/version"

Gem::Specification.new do |spec|
  spec.name = "rusa"
  spec.version = Rusa::VERSION
  spec.authors = ["Yudai Takada"]
  spec.email = ["t.yudai92@gmail.com"]

  spec.summary = "Pure Ruby LALR(1) parser generator with a Ruby DSL."
  spec.description = "Rusa generates standalone Ruby parsers from Ruby-defined grammars without external runtime dependencies."
  spec.homepage = "https://github.com/ydah/rusa"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.1.0"
  spec.add_dependency "base64"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage

  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ Gemfile .gitignore .github/])
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]
end
