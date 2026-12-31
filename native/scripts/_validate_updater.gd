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
	# Actual public Test92 immutable release shape, alongside stale stable Test89.
	var immutable := rel.duplicate(true)
	immutable.tag_name = "derbi-test-3.42.0-v92"
	immutable.assets[0].name = "DERBI-3.42.0-Test.apk"
	immutable.assets[0].browser_download_url = Updater.DOWNLOAD_BASE + immutable.tag_name + "/" + immutable.assets[0].name
	var stale := rel.duplicate(true)
	stale.body = "versionCode=89"
	var chosen := Updater.pick_release([stale, immutable], n - 1)
	if chosen.is_empty() or int(chosen.code) != n or str(chosen.url) != immutable.assets[0].browser_download_url or not Updater.verify_apk(path, chosen):
		quit(9)
		return
	if Updater.latest_test_code([immutable, stale]) != n or not Updater.pick_release([immutable, stale], n).is_empty():
		quit(10)
		return
	wrong = immutable.duplicate(true)
	wrong.tag_name = "derbi-test-3.42.0-v93"
	if not Updater.pick_release([wrong], n - 1).is_empty():
		quit(11)
		return
	wrong = immutable.duplicate(true)
	wrong.tag_name = "controller-diagnostics-v92"
	if not Updater.pick_release([wrong], n - 1).is_empty():
		quit(12)
		return
	wrong = immutable.duplicate(true)
	wrong.draft = true
	if Updater.latest_test_code([wrong, stale]) != 89 or not Updater.pick_release([wrong], n - 1).is_empty():
		quit(13)
		return
	wrong = immutable.duplicate(true)
	wrong.assets[0].browser_download_url = Updater.DOWNLOAD_BASE + "derbi-test-3.42.0-v92/DERBI-Android.apk"
	if not Updater.pick_release([wrong], n - 1).is_empty():
		quit(14)
		return
	wrong = immutable.duplicate(true)
	wrong.assets[0].name = "DERBI-3.42.0-Play.apk"
	if not Updater.pick_release([wrong], n - 1).is_empty():
		quit(15)
		return
	if Updater.update_route(true) != "https://play.google.com/store/apps/details?id=com.derbi.mobile" or Updater.update_route(false) != Updater.RELEASES_URL:
		quit(16)
		return
	print("UPDATER VALIDATION OK: exact channel, newer version, real official APK SHA/package/version/cert, negative cases")
	quit(0)
