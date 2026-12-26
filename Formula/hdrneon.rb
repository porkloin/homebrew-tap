class Hdrneon < Formula
  desc "HDR test scene: neon tubes above reference patches, in SDR, HDR10 or scRGB"
  homepage "https://github.com/porkloin/hdrneon"
  license "GPL-3.0-or-later"

  stable do
    on_arm do
      url "https://github.com/porkloin/hdrneon/releases/download/v0.2.0/hdrneon-linux-aarch64.tar.gz"
      sha256 "966d894eeaa32fd1768500cd450778a373a0561b86015b3a6edb7a1469f7671b"
    end

    on_intel do
      url "https://github.com/porkloin/hdrneon/releases/download/v0.2.0/hdrneon-linux-x86_64.tar.gz"
      sha256 "1d0f507c7e99b49c35f6cfdd8a9da8745286900f60274f9210d6460e2a0ac1c6"
    end
  end

  head do
    url "https://github.com/porkloin/hdrneon.git", branch: "main"
    depends_on "rust" => :build
  end

  depends_on :linux

  def install
    if build.head?
      system "cargo", "install", *std_cargo_args
    else
      bin.install "hdrneon"
    end
  end

  test do
    assert_match "usage: hdrneon", shell_output("#{bin}/hdrneon --help")
  end
end
