extends Control

@export_file("*.ogv") var video_path: String = ""
@export var next_scene: String = ""
@export var total_video_duration: float = 10.0 # Set this to the REAL length of your video

@onready var video_player = $VideoStreamPlayer

func _ready():
	if video_path != "":
		var video_stream = load(video_path)
		video_player.stream = video_stream
		video_player.play()
		
		# --- THE FIX: Ignore the 'finished' signal. ---
		# Create a timer that waits for the EXACT duration you set in the Inspector.
		get_tree().create_timer(total_video_duration).timeout.connect(go_to_next_scene)

func _input(event):
	if event.is_action_pressed("jump") or event.is_action_pressed("shoot"):
		go_to_next_scene()

func go_to_next_scene():
	# Clean up to prevent double-calls
	set_process_input(false) 
	get_tree().change_scene_to_file(next_scene)
