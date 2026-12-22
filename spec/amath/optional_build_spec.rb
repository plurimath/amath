# frozen_string_literal: true

require "spec_helper"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "../../ext/amath_native/optional_build"

RSpec.describe Amath::OptionalBuild do
  describe ".skip?" do
    before { allow(described_class).to receive(:cargo?).and_return(true) }

    it "builds by default when cargo is installed" do
      expect(described_class.skip?({})).to be(false)
    end

    it "skips when AMATH_PURE_RUBY=1" do
      expect(described_class.skip?("AMATH_PURE_RUBY" => "1")).to be(true)
    end

    it "skips when AMATH_NATIVE=0" do
      expect(described_class.skip?("AMATH_NATIVE" => "0")).to be(true)
    end

    it "still honours the earlier LATEXMATH_PURE_RUBY=1" do
      expect(described_class.skip?("LATEXMATH_PURE_RUBY" => "1")).to be(true)
    end

    it "still honours the earlier LATEXMATH_NATIVE=0" do
      expect(described_class.skip?("LATEXMATH_NATIVE" => "0")).to be(true)
    end

    it "skips when no Rust toolchain is installed" do
      allow(described_class).to receive(:cargo?).and_return(false)
      expect(described_class.skip?({})).to be(true)
    end
  end

  describe ".required?" do
    it "is false by default" do
      expect(described_class.required?({})).to be(false)
    end

    it "is true with AMATH_REQUIRE_NATIVE=1" do
      env = { "AMATH_REQUIRE_NATIVE" => "1" }
      expect(described_class.required?(env)).to be(true)
    end

    it "is true with AMATH_NATIVE=1" do
      expect(described_class.required?("AMATH_NATIVE" => "1")).to be(true)
    end
  end

  describe ".wrap_makefile" do
    let(:base) { File.expand_path("../../tmp", __dir__) }
    let(:dir) { Dir.mktmpdir("optional_build", base) }

    before do
      FileUtils.mkdir_p(base)
      make_found = system("make", "--version", out: File::NULL, err: File::NULL)
      skip "make is not installed" unless make_found
    end

    after { FileUtils.rm_rf(dir) }

    def generated_makefile(build_status)
      File.write(File.join(dir, "Makefile"), <<~MAKEFILE)
        all:
        \t@echo building
        \t@exit #{build_status}
        install:
        \t@touch installed$(sitearchdir)
        clean:
      MAKEFILE
      described_class.wrap_makefile(dir)
    end

    def make(*args)
      Open3.capture3("make", *args, chdir: dir)
    end

    it "keeps the generated Makefile as Makefile.native" do
      generated_makefile(0)
      native = File.read(File.join(dir, "Makefile.native"))
      expect(native).to include("@echo building")
    end

    context "when the native build succeeds" do
      before { generated_makefile(0) }

      it "builds" do
        expect(make.last).to be_success
      end

      it "installs with the command-line variables RubyGems passes" do
        make
        make("install", "sitearchdir=-here")
        expect(File).to exist(File.join(dir, "installed-here"))
      end
    end

    context "when the native build fails" do
      before { generated_makefile(1) }

      it "still succeeds" do
        expect(make.last).to be_success
      end

      it "warns that the pure-Ruby engine will be used" do
        expect(make[1]).to include(described_class::NOTICE)
      end

      it "installs nothing" do
        make
        expect(make("install").last).to be_success
      end

      it "leaves no installed files or build marker" do
        make
        make("install")
        marker = described_class::BUILT_MARKER
        expect(Dir.children(dir)).not_to include("installed", marker)
      end
    end
  end
end
