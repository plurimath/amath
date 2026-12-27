# frozen_string_literal: true

require "bundler"
require "fileutils"
require "json"
require "open3"
require "rubygems/package"
require "rubygems/installer"
require "tmpdir"

# Packaging regression guard. A clean install of the published 0.2.4 gem
# already includes the grammar. Build and install here to catch omissions
# from future packages that parsing directly from the checkout would miss.
RSpec.describe Amath do
  let(:root) { File.expand_path("..", __dir__) }
  let(:directory) { File.realpath(Dir.mktmpdir("amath-package")) }
  let(:gemspec) { Gem::Specification.load(File.join(root, "amath.gemspec")) }
  let(:expected_fraction) do
    {
      "artifact" => File.join(directory, "gems", gemspec.full_name,
                              "artifacts/asciimath.json"),
      "numerator" => "1", "denominator" => "r"
    }
  end
  let(:program) do
    <<~RUBY
      gem "amath", "#{gemspec.version}"
      gem "plurimath", "#{Gem.loaded_specs['plurimath'].version}"
      require "amath"
      require "json"
      require "plurimath"
      fraction = Amath.parse("1/r").fetch(:expr).fetch(:frac)
      formula = Plurimath::Math.parse("1/r", :asciimath)
      puts JSON.generate(
        artifact: Amath.artifact_path,
        numerator: fraction.fetch(:numerator).fetch(:number).to_s,
        denominator: fraction.fetch(:denominator).fetch(:sequence).fetch(:symbol).to_s,
        mathml: formula.to_mathml.lines.map(&:strip).join
      )
    RUBY
  end

  before do
    archive = File.join(directory, "amath.gem")
    Gem::DefaultUserInteraction.use_ui(Gem::SilentUI.new) do
      Dir.chdir(root) { Gem::Package.build(gemspec, false, false, archive) }
      Gem::Installer.at(archive, install_dir: directory,
                                 ignore_dependencies: true,
                                 document: []).install
    end
  end

  after { FileUtils.remove_entry(directory) }

  def run_installed_gem
    env = { "GEM_HOME" => directory,
            "GEM_PATH" => ([directory] + Gem.path).join(File::PATH_SEPARATOR) }
    # Load-time warnings (a native layer missing on a development Ruby) go to
    # stderr; the JSON contract is stdout only.
    output, diagnostics, status = Bundler.with_unbundled_env do
      Open3.capture3(env, Gem.ruby, "-e", program, chdir: directory)
    end
    raise [output, diagnostics].join unless status.success?

    JSON.parse(output)
  end

  it "parses a fraction with the packaged artifact outside the checkout" do
    expect(run_installed_gem.slice(*expected_fraction.keys))
      .to eq(expected_fraction)
  end

  it "serializes the installed gem's fraction to MathML through Plurimath" do
    expect(run_installed_gem.fetch("mathml"))
      .to include("<mfrac><mn>1</mn><mi>r</mi></mfrac>")
  end

  context "with a single variable" do
    let(:program) do
      <<~RUBY
        gem "amath", "#{gemspec.version}"
        require "amath"
        require "json"
        symbol = Amath.parse("x").fetch(:expr).fetch(:sequence).fetch(:symbol)
        puts JSON.generate(artifact: Amath.artifact_path, symbol: symbol.to_s)
      RUBY
    end

    it "uses the installed gem's default artifact outside the checkout" do
      expect(run_installed_gem).to eq(
        "artifact" => expected_fraction.fetch("artifact"), "symbol" => "x",
      )
    end
  end
end
