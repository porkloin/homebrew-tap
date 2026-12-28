class Moonshine < Formula
  desc "Game streaming server using the NVIDIA GameStream / Moonlight protocol"
  homepage "https://github.com/hgaiser/moonshine"
  url "https://github.com/hgaiser/moonshine/releases/download/v0.24.0/moonshine-v0.24.0-linux-amd64.tar.zst"
  sha256 "655a42149909ce7966546eeac024a49f2f6bea81f5b8a0e68bdbfd26ceabc188"
  license "BSD-2-Clause"

  # Bumped automatically by .github/workflows/bump.yml (scripts/bump.sh).
  livecheck do
    url :stable
    strategy :github_latest
  end

  depends_on "patchelf" => :build
  depends_on arch: :x86_64

  # No mesa/libdrm: libgbm and the DRI/KMS drivers have to match the
  # running kernel GPU driver, so they must come from the host, not brew.
  # Same for pipewire: moonshine runs the host's pipewire and wireplumber
  # (and bwrap) from the systemd unit's PATH, which has no brew in it.
  depends_on "libxkbcommon"
  depends_on :linux
  depends_on "opus"

  def install
    bin.install "bin/moonshine", "bin/moonshine-gamescope"
    (lib/"ferriscope").install "lib/ferriscope/libferriscope_wsi.so"

    # Prebuilt binary, so it has no RPATH into the Cellar. --add-rpath
    # (not --set-rpath) so we don't clobber one upstream adds later.
    moonshine_rpath = %w[opus libxkbcommon].map { |f| formula_opt_lib(f) }.join(":")
    system "patchelf", "--add-rpath", moonshine_rpath, bin/"moonshine"

    inreplace "share/moonshine/moonshine@.service", "/usr/bin/start-moonshine.sh", opt_bin/"start-moonshine.sh"
    inreplace "share/vulkan/implicit_layer.d/VkLayer_FERRISCOPE_wsi.x86_64.json",
              "/usr/lib/ferriscope/libferriscope_wsi.so",
              opt_lib/"ferriscope/libferriscope_wsi.so"

    inreplace "share/moonshine/start-moonshine.sh", "/usr/bin/moonshine", opt_bin/"moonshine"
    bin.install "share/moonshine/start-moonshine.sh"

    # moonshine@.service runs with SupplementaryGroups=moonshine, so the group from
    # moonshine-sysusers.conf must exist or systemd refuses to start the unit. The polkit
    # rules let that group hold the sleep inhibitor (`inhibit_sleep`, on by default) and
    # suspend or power off the host when a paired client asks.
    pkgshare.install "share/moonshine/60-moonshine.rules",
                     "share/moonshine/72-moonshine-isolation.rules",
                     "share/moonshine/moonshine-modules.conf",
                     "share/moonshine/moonshine.apparmor",
                     "share/moonshine/moonshine@.service",
                     "share/vulkan/implicit_layer.d/VkLayer_FERRISCOPE_wsi.x86_64.json",
                     "share/moonshine/moonshine-sysusers.conf",
                     "share/moonshine/50-moonshine-inhibit-sleep.rules",
                     "share/moonshine/51-moonshine-power.rules"

    # Root-level host setup (udev rules, systemd unit, Vulkan layer)
    # see scripts/moonshine-setup-system.sh for why it's a separate file.
    # Copy it out of the tap first: install renames its source, and the tap
    # checkout isn't writable from the build.
    cp "#{__dir__}/../scripts/moonshine-setup-system.sh", buildpath/"moonshine-setup-system"
    bin.install "moonshine-setup-system"
    (bin/"moonshine-setup-system").chmod 0755
  end

  def caveats
    <<~EOS
      moonshine needs bubblewrap, pipewire, wireplumber and Xwayland from
      your distro, and glibc 2.39 or newer.

      It also needs one-time, root-level host setup: udev rules for gamepad
      emulation, the kernel modules those need, the moonshine@.service
      systemd unit, the `moonshine` group and its polkit rules (sleep
      inhibitor, and suspend/power off from a paired client), an AppArmor
      profile where AppArmor is used, and the ferriscope Vulkan WSI layer
      manifest (games won't route frames to moonshine without it).

          sudo #{opt_bin}/moonshine-setup-system

      This also enables and starts moonshine@$SUDO_USER.service and turns on
      user lingering, so it survives reboots without a graphical login. Pass
      --no-enable to only install everything above without starting it.
      Re-run after `brew upgrade moonshine` if the bundled unit/rules/layer
      change, and after every upgrade on SELinux hosts (it relabels the new
      version's bin/ so systemd can execute it). To undo everything:
      `sudo #{opt_bin}/moonshine-setup-system uninstall`.

      If virtual input devices don't appear, your user may also need the
      `input` group (most desktops already grant it via the udev rule above):

          sudo usermod -aG input $USER   # re-login afterwards

      `moonshine-gamescope` (runs a game in gamescope at the client's
      resolution) needs gamescope from your distro.
    EOS
  end

  test do
    assert_match "moonshine #{version}", shell_output("#{bin}/moonshine --version")
  end
end
