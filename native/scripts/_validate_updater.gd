extends SceneTree
# Use the same methods as the real settings button, with a known official APK fixture.
func _initialize() -> void:
	var n := int(OS.get_environment("FIXTURE_CODE"))
	var path := OS.get_environment("FIXTURE_APK")
	var sha := OS.get_environment("FIXTURE_SHA")
	var bytes := int(OS.get_environment("FIXTURE_BYTES"))
	var asset := {"name": Updater.ASSET_NAME, "browser_download_url": Updater.DOWNLOAD_URL,
		"digest": "sha256:" + sha, "size": bytes, "state": "uploaded"}
	var rel := {"tag_name": Updater.RELEASE_TAG, "body": "versionCode=%d" % n, "assets": [asset]}
	var selected := Updater.pick_release([rel], n - 1)
	if selected.is_empty() or not Updater.pick_release([rel], n).is_empty():
		quit(1)
		return
	var wrong := rel.duplicate(true)
	wrong.assets[0].browser_download_url = "https://example.invalid/wrong.apk"
	if not Updater.pick_release([wrong], n - 1).is_empty():
		quit(2)
		return
	wrong = rel.duplicate(true)
	wrong.assets[0].name = "other.apk"
	if not Updater.pick_release([wrong], n - 1).is_empty():
		quit(3)
		return
	wrong = rel.duplicate(true)
	wrong.assets[0].erase("digest")
	if not Updater.pick_release([wrong], n - 1).is_empty():
		quit(4)
		return
	if not Updater.verify_apk(path, selected):
		print("Official APK rejected: ", Updater.apk_manifest_matches(path, Updater.EXPECT_PACKAGE, n), " signer: ", Updater.apk_signer_matches(path, Updater.EXPECT_CERT))
		quit(5)
		return
	if Updater.apk_manifest_matches(path, "invalid.package", n) or Updater.apk_manifest_matches(path, Updater.EXPECT_PACKAGE, n + 1):
		quit(6)
		return
	if Updater.apk_signer_matches(path, "00".repeat(32)):
		quit(7)
		return
	var tampered := selected.duplicate()
	tampered.sha = "00".repeat(32)
	if Updater.verify_apk(path, tampered):
		quit(8)
		return
	print("UPDATER VALIDATION OK: exact channel, newer version, real official APK SHA/package/version/cert, negative cases")
	quit(0)
