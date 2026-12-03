# Homebrew cask for SuperDock. scripts/release.sh fills in version and sha256; copy this file into the
# apurvamukherjee/homebrew-tap repo (Casks/superdock.rb) after each release. See docs/releasing.md.
cask "superdock" do
  version "1.2.2"
  sha256 "844bfb257ef58e8e07f6957fe3426fda6c04609a30b565a4160a66ffacfef5cc"

  url "https://github.com/apurvamukherjee/SuperDoc/releases/download/v#{version}/SuperDock-#{version}.dmg"
  name "SuperDock"
  desc "Companion bar and desktop widgets with AI usage limits and a coding-agents board"
  homepage "https://github.com/apurvamukherjee/SuperDoc"

  # No auto_updates: unsigned builds carry no Sparkle key, so only `brew upgrade` can update them.
  depends_on macos: :sonoma

  app "SuperDock.app"

  # Ad-hoc builds aren't notarized, so Gatekeeper refuses a quarantined copy.
  postflight_steps do
    run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{appdir}}/SuperDock.app"]
  end

  # Quitting first lets SuperDock put the system Dock back if Dock replacement mode was on. After a crash the Dock
  # stays hidden and only the restore file remembers the user's settings, so the script restores them from it before
  # zap can trash it. A script, not uninstall steps: their sandbox can't read the home folder.
  uninstall quit:   "dev.superdock.SuperDock",
            script: {
              executable: "/bin/sh",
              args:       ["-c", <<~SH],
                f="$HOME/Library/Application Support/SuperDock/dock-replaced.json"
                [ -f "$f" ] || exit 0
                if v=$(/usr/bin/plutil -extract autohide raw -o - "$f" 2>/dev/null); then
                  /usr/bin/defaults write com.apple.dock autohide -bool "$v"
                else
                  /usr/bin/defaults delete com.apple.dock autohide 2>/dev/null
                fi
                if v=$(/usr/bin/plutil -extract autohideDelay raw -o - "$f" 2>/dev/null); then
                  /usr/bin/defaults write com.apple.dock autohide-delay -float "$v"
                else
                  /usr/bin/defaults delete com.apple.dock autohide-delay 2>/dev/null
                fi
                /usr/bin/killall Dock
                /bin/rm -f "$f"
              SH
            }

  zap trash: [
    "~/Library/Application Support/SuperDock",
    "~/Library/Preferences/dev.superdock.SuperDock.plist",
  ]
end
