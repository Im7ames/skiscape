extends Node

const REPO := "https://github.com/Im7ames/skiscape"
const LATEST := "https://api.github.com/repos/Im7ames/skiscape/releases/latest"
var request := HTTPRequest.new()
var button := Button.new()
var status := ""
var stage := ""
var tag := ""
var digest := ""
var incoming := ""
var asset_size := 0
var installing := false

func _ready() -> void:
	add_child(request)
	request.use_threads = true
	request.request_completed.connect(completed)
	button.pressed.connect(activate)
	incoming = OS.get_executable_path()+".update-"+str(OS.get_process_id())

	check()
	if available():
		var timer := Timer.new()
		timer.wait_time = 6*60*60
		add_child(timer)
		timer.timeout.connect(func():
			if stage.is_empty():
				check()
		)
		timer.start()

func available() -> bool:
	return OS.get_name() == "Windows" and not OS.has_feature("editor") and version_number(str(ProjectSettings.get_setting("application/config/version",""))) >= 0

func version_number(value: String) -> int:
	var parts := value.split(".")
	if parts.size() != 3:
		return -1
	for part in parts:
		if not part.is_valid_int() or str(int(part)) != part or int(part) < 0:
			return -1
	if int(parts[0]) > 2000 or int(parts[1]) > 999 or int(parts[2]) > 999:
		return -1
	return int(parts[0])*1000000 + int(parts[1])*1000 + int(parts[2])

func message(value: String, busy: bool = false) -> void:
	status = value
	button.text = value
	button.disabled = busy

func check() -> void:
	if not available():
		message("View releases")
		return
	message("Checking for updates…",true)
	get_url("metadata",LATEST)

func get_url(kind: String, url: String) -> void:
	stage = kind
	request.timeout = 240 if kind == "binary" else 20
	request.download_file = incoming if kind == "binary" else ""
	request.body_size_limit = asset_size if kind == "binary" else 524288
	if request.request(url,["User-Agent: SkiScape-Updater"]) != OK:
		failed()

func failed() -> void:
	if stage == "binary":
		DirAccess.remove_absolute(incoming)
	stage = ""
	message("Update unavailable · Retry")

func completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		failed()
		return
	if stage == "metadata":
		var release = JSON.parse_string(body.get_string_from_utf8())
		if not release is Dictionary or release.get("draft",true) or release.get("prerelease",true):
			failed()
			return
		tag = str(release.get("tag_name",""))
		var number := version_number(tag.trim_prefix("v"))
		if not tag.begins_with("v") or number < 0:
			failed()
			return
		if number <= version_number(str(ProjectSettings.get_setting("application/config/version"))):
			stage = ""
			message("Up to date · Check again")
			return
		var base := REPO+"/releases/download/"+tag+"/"
		for asset in release.get("assets",[]):
			if asset.get("name") == "SkiScape.exe" and asset.get("browser_download_url") == base+"SkiScape.exe":
				asset_size = int(asset.get("size",0))
				digest = str(asset.get("digest","")).trim_prefix("sha256:").to_lower()
				if asset_size > 0 and asset_size < 512*1024*1024 and digest.length() == 64 and digest.is_valid_hex_number(false):
					message("Downloading "+tag+"…",true)
					get_url("binary",base+"SkiScape.exe")
					return
		failed()
	elif stage == "binary":
		if FileAccess.get_sha256(incoming) != digest:
			failed()
			return
		stage = "ready"
		message("Restart to update · "+tag)

func activate() -> void:
	if not available():
		OS.shell_open(REPO+"/releases/latest")
	elif stage == "ready":
		install()
	elif stage.is_empty():
		check()

func install() -> void:
	# Put path data in quoted literals; the fixed helper never interprets it as code.
	var exe := OS.get_executable_path().replace("/","\\").replace("'","''")
	var source := incoming.replace("/","\\").replace("'","''")
	var script := """
$ErrorActionPreference='Stop'
$exe='%s'
$source='%s'
$backup=$source+'.previous'
Wait-Process -Id %d -ErrorAction SilentlyContinue
if ((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne '%s') { exit 1 }
try {
    [IO.File]::Replace($source,$exe,$backup)
    Start-Process -FilePath $exe
} catch {
    if ([IO.File]::Exists($backup)) { [IO.File]::Replace($backup,$exe,$null) }
    throw
}
[IO.File]::Delete($backup)
""" % [exe,source,OS.get_process_id(),digest]
	var powershell := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	var args := PackedStringArray(["-NoProfile","-NonInteractive","-WindowStyle","Hidden","-EncodedCommand",Marshalls.raw_to_base64(script.to_utf16_buffer())])
	if OS.create_process(powershell,args) > 0:
		installing = true
		get_tree().quit()
	else:
		message("Restart failed · Retry")

func _exit_tree() -> void:
	if stage in ["binary","ready"] and not installing:
		request.cancel_request()
		DirAccess.remove_absolute(incoming)
