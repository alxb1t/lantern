# A release

The steps, in order. **The tag and the release are made on the operator's MacBook alone**, and on the operator's word:
no cloud session makes them (plan 13, D7). `make check-screen` and the try of the download need that Mac too.

1. `main` is green on GitHub:

   ```
   git switch main && git pull --ff-only && git status
   gh run list --commit "$(git rev-parse HEAD)"
   ```

2. It is green on the MacBook. Windows open in front and take the keyboard in the second command.

   ```
   make check
   make check-screen
   ```

3. Write the day in place of `not released yet` in `CHANGELOG.md`, commit and push. This commit is the release: wait
   until its run is green, and change nothing after it.

4. Build the image. It prints its size and its SHA-256: keep the SHA-256. Then try it as a download, from a draft of
   the release, which makes no tag yet: fetch it with a browser, open it, move `Lantern` to Applications and start it.
   macOS refuses the first start of a download: allow it with `Open Anyway` in System Settings, Privacy & Security.

   ```
   make dmg
   v="$(make -s version)"
   gh release create "v$v" --draft --target "$(git rev-parse HEAD)" --title "Lantern $v" \
     --notes "SHA-256 of Lantern-$v.dmg: <as make dmg printed it>" ".build/Lantern-$v.dmg"
   ```

5. Tag that commit and push the tag. Steps 5 to 7 set the version again, for each may be typed in another terminal.

   ```
   v="$(make -s version)"
   git tag -a "v$v" -m "Lantern $v"
   git push origin "v$v"
   ```

6. Wait for the run on the tag. A run that GitHub cancelled for want of a runner says nothing: start it again.

   ```
   v="$(make -s version)"
   gh run list --branch "v$v"
   gh run watch <id>
   gh run rerun <id>
   ```

7. Publish the release, with the image that was tried and its SHA-256 in its text:

   ```
   v="$(make -s version)"
   gh release edit "v$v" --draft=false
   ```

**For the next release**, first raise the version: both keys of `Sources/app/Info.plist`, a new entry at the top of
`CHANGELOG.md`, and the number that `Tests/LanternLookTests/AppBundleTests.swift` holds them to.
