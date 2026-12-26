class Clickflash < Formula
  desc "Black window that flashes white on every click, for click-to-photon latency"
  homepage "https://github.com/porkloin/clickflash"
  license "GPL-3.0-or-later"

  stable do
    on_arm do
      url "https://github.com/porkloin/clickflash/releases/download/v0.3.0/clickflash-linux-aarch64.tar.gz"
      sha256 "f14095eb5dc68eb989251d06566e798443fe458cf468e98c259a0c18511f2b38"
    end

    on_intel do
      url "https://github.com/porkloin/clickflash/releases/download/v0.3.0/clickflash-linux-x86_64.tar.gz"
      sha256 "e76cf6ef714f0e37d6360b2616b47c2b2231883defe3352604a370abe06084da"
    end
  end

  head do
    url "https://github.com/porkloin/clickflash.git", branch: "main"
    depends_on "rust" => :build
  end

  depends_on :linux

  def install
    if build.head?
      system "cargo", "install", *std_cargo_args
    else
      bin.install "clickflash"
    end
  end

  test do
    assert_match "usage: clickflash", shell_output("#{bin}/clickflash --help")
  end
end
